// MoonRoute infrastructure, no OSRM source.

///|
const FORK_JOIN_CLEAR_BLOCK_SIZE : Int32 = 4096

///|
priv struct ForkJoinStorage {
  bytes : FixedArray[Byte]
  dirty : FixedArray[Bool]
}

///|
fn fork_join_alloc(size : Int32) -> ForkJoinStorage {
  let blocks = if size == 0 {
    0
  } else {
    (size - 1) / FORK_JOIN_CLEAR_BLOCK_SIZE + 1
  }
  { bytes: FixedArray::make(size, 0), dirty: FixedArray::make(blocks, false), }
}

///|
fn fork_join_free(_storage : ForkJoinStorage, _size : Int32) -> Unit {
  ()
}

///|
fn fork_join_zero(storage : ForkJoinStorage, size : Int32) -> Unit {
  for block in 0..<storage.dirty.length() {
    if storage.dirty[block] {
      let start = block * FORK_JOIN_CLEAR_BLOCK_SIZE
      let length = FORK_JOIN_CLEAR_BLOCK_SIZE.min(size - start)
      for i in start..<(start + length) {
        storage.bytes[i] = 0
      }
      storage.dirty[block] = false
    }
  }
}

///|
fn ForkJoinStorage::mark_written(
  self : ForkJoinStorage,
  offset : Int32,
  width : Int32,
) -> Unit {
  if width > 0 {
    let first = offset / FORK_JOIN_CLEAR_BLOCK_SIZE
    let last = (offset + width - 1) / FORK_JOIN_CLEAR_BLOCK_SIZE
    for block in first..<=last {
      self.dirty[block] = true
    }
  }
}

///|
fn fork_join_write_word(
  storage : ForkJoinStorage,
  offset : Int32,
  width : Int32,
  value : UInt64,
) -> Unit {
  storage.mark_written(offset, width)
  for i in 0..<width {
    storage.bytes[offset + i] = (value >> (8 * i)).to_byte()
  }
}

///|
fn fork_join_read_word(
  storage : ForkJoinStorage,
  offset : Int32,
  width : Int32,
) -> UInt64 {
  let mut value = 0UL
  for i in 0..<width {
    value = value | (storage.bytes[offset + i].to_uint64() << (8 * i))
  }
  value
}

///|
fn fork_join_write_bytes(
  storage : ForkJoinStorage,
  offset : Int32,
  bytes : Bytes,
) -> Unit {
  storage.mark_written(offset, bytes.length())
  storage.bytes.blit_from_bytes(offset, bytes, 0, bytes.length())
}

///|
fn fork_join_read_bytes(
  storage : ForkJoinStorage,
  offset : Int32,
  length : Int32,
) -> Bytes {
  Bytes::makei(length, i => storage.bytes[offset + i])
}

///|
type ForkJoinWorkers = Unit

///|
fn fork_join_start_workers(
  _length : Int32,
  _buffer : ForkJoinBuffer,
  _count : Int32,
  _callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> ForkJoinWorkers? {
  None
}

///|
fn fork_join_wait_workers(_workers : ForkJoinWorkers) -> Bool {
  true
}
