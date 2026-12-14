// MoonRoute infrastructure, no OSRM source.

///|
type ForkJoinStorage = Int64

///|
extern "c" fn fork_join_map(size : Int32) -> Int64 = "moonroute_fj_alloc"

///|
extern "c" fn fork_join_free(storage : Int64, size : Int32) = "moonroute_fj_free"

///|
extern "c" fn fork_join_zero(storage : Int64, size : Int32) = "moonroute_fj_zero"

///|
extern "c" fn fork_join_write_word(
  storage : Int64,
  offset : Int32,
  width : Int32,
  value : UInt64,
) = "moonroute_fj_write_word"

///|
extern "c" fn fork_join_read_word(
  storage : Int64,
  offset : Int32,
  width : Int32,
) -> UInt64 = "moonroute_fj_read_word"

///|
#borrow(bytes)
extern "c" fn fork_join_write_bytes(
  storage : Int64,
  offset : Int32,
  bytes : Bytes,
) = "moonroute_fj_write_bytes"

///|
#borrow(bytes)
extern "c" fn fork_join_copy_bytes(
  storage : Int64,
  offset : Int32,
  bytes : Bytes,
) = "moonroute_fj_read_bytes"

///|
extern "c" fn fork_join_can_fork() -> Bool = "moonroute_fj_can_fork"

///|
extern "c" fn fork_join_spawn() -> Int32 = "moonroute_fj_fork"

///|
extern "c" fn fork_join_wait(pid : Int32) -> Bool = "moonroute_fj_wait"

///|
extern "c" fn fork_join_exit(status : Int32) = "moonroute_fj_exit"

///|
fn fork_join_alloc(size : Int32) -> ForkJoinStorage raise {
  let storage = fork_join_map(size)
  guard size == 0 || storage != 0L else {
    raise @base.exception("could not allocate fork-join shared buffer")
  }
  storage
}

///|
fn fork_join_read_bytes(
  storage : ForkJoinStorage,
  offset : Int32,
  length : Int32,
) -> Bytes {
  let bytes = Bytes::make(length, 0)
  fork_join_copy_bytes(storage, offset, bytes)
  bytes
}

///|
fn fork_join_try_parallel(
  length : Int32,
  buffer : ForkJoinBuffer,
  count : Int32,
  callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> Bool {
  if count <= 1 || !fork_join_can_fork() {
    return false
  }
  let pids : Array[Int32] = []
  for worker in 0..<count {
    let start = (length.to_int64() * worker.to_int64() / count.to_int64()).to_int()
    let end = (length.to_int64() * (worker + 1).to_int64() / count.to_int64()).to_int()
    let pid = fork_join_spawn()
    if pid < 0 {
      break
    }
    if pid == 0 {
      let status = try {
        callback(start, end, buffer)
        0
      } catch {
        _ => 1
      }
      fork_join_exit(status)
    }
    pids.push(pid)
  }
  let mut success = pids.length() == count
  for pid in pids {
    if !fork_join_wait(pid) {
      success = false
    }
  }
  // Discard partial writes after all children have stopped writing.
  if !success && !pids.is_empty() && buffer.storage is Some(storage) {
    fork_join_zero(storage, buffer.length * buffer.stride)
  }
  success
}
