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
  priv mut accessible : Bool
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
    accessible: true,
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
  guard self.accessible else {
    raise @base.exception("cannot access a fork-join buffer before waiting")
  }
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
/// Runs work over [0, length) and waits for its results. Zero workers selects
/// hardware concurrency. Each nonempty run starts with zeroed storage.
/// The callback and process requirements of fork_join_start also apply here.
pub fn fork_join(
  length : Int32,
  buffer : ForkJoinBuffer,
  workers~ : Int32 = 0,
  callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> Unit raise {
  fork_join_start(length, buffer, workers~, callback).wait()
}

///|
priv enum ForkJoinState {
  Pending(
    ForkJoinBuffer,
    Int32,
    ForkJoinWorkers?,
    (Int32, Int32, ForkJoinBuffer) -> Unit raise,
  )
  Waiting
  Finished(Result[Unit, Error])
}

///|
/// A batch started by fork_join_start. The starting process must call wait
/// before reading, reusing, or closing the result buffer. Multiple batches
/// can use distinct buffers.
pub struct ForkJoinHandle {
  priv owner : Int32
  priv mut state : ForkJoinState
}

///|
/// Launches work over [0, length) and returns a handle without waiting for it.
/// Zero workers selects hardware concurrency. With one worker, a nested child
/// call, or a backend without fork support, work runs in place during wait.
///
/// Work must produce deterministic results by index, write only its own
/// result slots, and avoid effects outside its result buffer. Child heap
/// changes are private. Keep captured inputs stable until wait finishes so a
/// sequential retry sees the same inputs as the children. Call from a
/// single-threaded process with exclusive ownership of the worker children.
///
/// Zero length invokes no work. A nonempty batch normally starts with zeroed
/// storage. Set clear=false to keep existing contents at launch when the
/// callback overwrites everything the caller will read. A partial launch or
/// worker failure discards the buffer's previous contents before retrying.
pub fn fork_join_start(
  length : Int32,
  buffer : ForkJoinBuffer,
  workers~ : Int32 = 0,
  clear~ : Bool = true,
  callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> ForkJoinHandle raise {
  guard length >= 0 && length <= buffer.length && workers >= 0 else {
    raise @base.exception("invalid fork-join range or worker count")
  }
  guard !buffer.running else {
    raise @base.exception("fork-join buffer is already active")
  }
  let storage = buffer.require_storage()
  let owner = shm_process_id()
  if length == 0 {
    return { owner, state: Finished(Ok(())), }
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
  if clear {
    fork_join_zero(storage, buffer.length * buffer.stride)
  }
  buffer.running = true
  buffer.accessible = false
  let children = fork_join_start_workers(length, buffer, count, callback)
  { owner, state: Pending(buffer, length, children, callback), }
}

///|
/// Waits for the batch and makes its buffer available to the caller. A failed
/// fork or worker causes a sequential retry once all launched workers have
/// stopped. Repeated waits return the same outcome.
pub fn ForkJoinHandle::wait(self : ForkJoinHandle) -> Unit raise {
  guard self.owner == shm_process_id() else {
    raise @base.exception(
      "fork-join batch must be waited by its starting process",
    )
  }
  match self.state {
    Finished(Ok(_)) => ()
    Finished(Err(error)) => raise error
    Waiting => raise @base.exception("fork-join batch is already being waited")
    Pending(buffer, length, children, callback) => {
      self.state = Waiting
      defer {
        buffer.accessible = true
        buffer.running = false
      }
      let result = try {
        let mut retry = true
        if children is Some(workers) {
          retry = !fork_join_wait_workers(workers)
          if retry && buffer.storage is Some(storage) {
            fork_join_zero(storage, buffer.length * buffer.stride)
          }
        }
        buffer.accessible = true
        if retry {
          grouped_launch_blocked.val += 1
          defer {
            grouped_launch_blocked.val -= 1
          }
          callback(0, length, buffer)
        }
        Ok(())
      } catch {
        error => Err(error)
      }
      self.state = Finished(result)
      if result is Err(error) {
        raise error
      }
    }
  }
}
