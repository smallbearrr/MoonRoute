// MoonRoute infrastructure, no OSRM source.

///|
type ForkJoinStorage = FixedArray[Byte]

///|
fn fork_join_alloc(size : Int32) -> ForkJoinStorage {
  FixedArray::make(size, 0)
}

///|
fn fork_join_free(_storage : ForkJoinStorage, _size : Int32) -> Unit {
  ()
}

///|
fn fork_join_zero(storage : ForkJoinStorage, size : Int32) -> Unit {
  for i in 0..<size {
    storage[i] = 0
  }
}

///|
fn fork_join_write_word(
  storage : ForkJoinStorage,
  offset : Int32,
  width : Int32,
  value : UInt64,
) -> Unit {
  for i in 0..<width {
    storage[offset + i] = (value >> (8 * i)).to_byte()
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
    value = value | (storage[offset + i].to_uint64() << (8 * i))
  }
  value
}

///|
fn fork_join_write_bytes(
  storage : ForkJoinStorage,
  offset : Int32,
  bytes : Bytes,
) -> Unit {
  storage.blit_from_bytes(offset, bytes, 0, bytes.length())
}

///|
fn fork_join_read_bytes(
  storage : ForkJoinStorage,
  offset : Int32,
  length : Int32,
) -> Bytes {
  Bytes::makei(length, i => storage[offset + i])
}

///|
fn fork_join_try_parallel(
  _length : Int32,
  _buffer : ForkJoinBuffer,
  _count : Int32,
  _callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> Bool {
  false
}
