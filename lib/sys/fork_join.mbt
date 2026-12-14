// MoonRoute infrastructure, no OSRM source.

///|
/// Zero-filled result storage with a fixed byte stride per item. Numeric
/// accesses default to byte zero of an item and use little-endian encoding.
/// Release the buffer with close when finished reading it.
pub struct ForkJoinBuffer {
  priv length : Int32
  priv stride : Int32
  priv mut storage : ForkJoinStorage?
  priv mut running : Bool
}

///|
pub fn ForkJoinBuffer::new(
  length : Int32,
  stride : Int32,
) -> ForkJoinBuffer raise {
  guard length >= 0 && stride > 0 else {
    raise @base.exception("invalid fork-join buffer dimensions")
  }
  let size = length.to_int64() * stride.to_int64()
  guard size <= 2147483647L else {
    raise @base.exception("fork-join buffer is too large")
  }
  {
    length,
    stride,
    storage: Some(fork_join_alloc(size.to_int())),
    running: false,
  }
}

///|
/// Releases the result storage. Calling close twice is harmless.
pub fn ForkJoinBuffer::close(self : ForkJoinBuffer) -> Unit raise {
  guard !self.running else {
    raise @base.exception("cannot close an active fork-join buffer")
  }
  if self.storage is Some(storage) {
    fork_join_free(storage, self.length * self.stride)
    self.storage = None
  }
}

///|
fn ForkJoinBuffer::require_storage(
  self : ForkJoinBuffer,
) -> ForkJoinStorage raise {
  guard self.storage is Some(storage) else {
    raise @base.exception("fork-join buffer is closed")
  }
  storage
}

///|
fn ForkJoinBuffer::offset(
  self : ForkJoinBuffer,
  index : Int32,
  offset : Int32,
  width : Int32,
) -> Int32 raise {
  guard index >= 0 &&
    index < self.length &&
    offset >= 0 &&
    offset <= self.stride &&
    width >= 0 &&
    width <= self.stride - offset else {
    raise @base.exception("fork-join buffer access is out of bounds")
  }
  index * self.stride + offset
}

///|
pub fn ForkJoinBuffer::set_int(
  self : ForkJoinBuffer,
  index : Int32,
  value : Int32,
  offset~ : Int32 = 0,
) -> Unit raise {
  fork_join_write_word(
    self.require_storage(),
    self.offset(index, offset, 4),
    4,
    value.reinterpret_as_uint().to_uint64(),
  )
}

///|
pub fn ForkJoinBuffer::get_int(
  self : ForkJoinBuffer,
  index : Int32,
  offset~ : Int32 = 0,
) -> Int32 raise {
  fork_join_read_word(self.require_storage(), self.offset(index, offset, 4), 4)
  .to_uint()
  .reinterpret_as_int()
}

///|
pub fn ForkJoinBuffer::set_int64(
  self : ForkJoinBuffer,
  index : Int32,
  value : Int64,
  offset~ : Int32 = 0,
) -> Unit raise {
  fork_join_write_word(
    self.require_storage(),
    self.offset(index, offset, 8),
    8,
    value.reinterpret_as_uint64(),
  )
}

///|
pub fn ForkJoinBuffer::get_int64(
  self : ForkJoinBuffer,
  index : Int32,
  offset~ : Int32 = 0,
) -> Int64 raise {
  fork_join_read_word(self.require_storage(), self.offset(index, offset, 8), 8).reinterpret_as_int64()
}

///|
pub fn ForkJoinBuffer::set_double(
  self : ForkJoinBuffer,
  index : Int32,
  value : Double,
  offset~ : Int32 = 0,
) -> Unit raise {
  fork_join_write_word(
    self.require_storage(),
    self.offset(index, offset, 8),
    8,
    value.reinterpret_as_uint64(),
  )
}

///|
pub fn ForkJoinBuffer::get_double(
  self : ForkJoinBuffer,
  index : Int32,
  offset~ : Int32 = 0,
) -> Double raise {
  fork_join_read_word(self.require_storage(), self.offset(index, offset, 8), 8).reinterpret_as_double()
}

///|
/// Copies bytes into an item at a byte offset within its stride.
pub fn ForkJoinBuffer::set_bytes(
  self : ForkJoinBuffer,
  index : Int32,
  offset : Int32,
  bytes : Bytes,
) -> Unit raise {
  fork_join_write_bytes(
    self.require_storage(),
    self.offset(index, offset, bytes.length()),
    bytes,
  )
}

///|
/// Returns a copy of a byte span within an item.
pub fn ForkJoinBuffer::get_bytes(
  self : ForkJoinBuffer,
  index : Int32,
  offset : Int32,
  length : Int32,
) -> Bytes raise {
  fork_join_read_bytes(
    self.require_storage(),
    self.offset(index, offset, length),
    length,
  )
}

///|
/// Runs work over [0, length). Zero workers selects hardware concurrency.
/// Native uses up to min(workers, length) children, with one worker or a
/// nested child call running in place. Other targets run in place.
/// Work must produce deterministic results by index, write only its own
/// result slots, and avoid effects outside its result buffer. Child heap
/// changes are private. Call from a single-threaded process with exclusive
/// ownership of the worker children. A failed fork or worker causes a
/// sequential retry after all launched children have finished.
/// Each nonempty run starts with zeroed storage. Zero length invokes no work.
pub fn fork_join(
  length : Int32,
  buffer : ForkJoinBuffer,
  workers~ : Int32 = 0,
  callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> Unit raise {
  guard length >= 0 && length <= buffer.length && workers >= 0 else {
    raise @base.exception("invalid fork-join range or worker count")
  }
  let storage = buffer.require_storage()
  guard !buffer.running else {
    raise @base.exception("fork-join buffer is already active")
  }
  if length == 0 {
    return
  }
  let requested = if workers == 0 {
    hardware_concurrency()
  } else {
    workers.reinterpret_as_uint()
  }
  let count = if requested >= length.reinterpret_as_uint() {
    length
  } else {
    requested.reinterpret_as_int().max(1)
  }
  buffer.running = true
  defer {
    buffer.running = false
  }
  let size = buffer.length * buffer.stride
  fork_join_zero(storage, size)
  if !fork_join_try_parallel(length, buffer, count, callback) {
    callback(0, length, buffer)
  }
}
