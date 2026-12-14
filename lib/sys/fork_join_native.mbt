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
#borrow(ends)
extern "c" fn fork_join_open_pipe(ends : FixedArray[Int32]) -> Bool = "moonroute_fj_open_pipe"

///|
extern "c" fn fork_join_close_pipe(fd : Int32) = "moonroute_fj_close_pipe"

///|
extern "c" fn fork_join_wait_for_pipe(reader : Int32) -> Bool = "moonroute_fj_wait_for_pipe"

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
priv struct ForkJoinWorkers {
  pids : Array[Int32]
  expected : Int32
  reader : Int32
}

///|
fn fork_join_start_workers(
  length : Int32,
  buffer : ForkJoinBuffer,
  count : Int32,
  callback : (Int32, Int32, ForkJoinBuffer) -> Unit raise,
) -> ForkJoinWorkers? {
  if count <= 1 || !fork_join_can_fork() {
    return None
  }
  let ends = FixedArray::make(2, 0)
  if !fork_join_open_pipe(ends) {
    return None
  }
  let reader = ends[0]
  let run = (worker : Int32) => {
    buffer.accessible = true
    let start = (length.to_int64() * worker.to_int64() / count.to_int64()).to_int()
    let end = (length.to_int64() * (worker + 1).to_int64() / count.to_int64()).to_int()
    callback(start, end, buffer)
  }
  let roots = 2
  let pids : Array[Int32] = []
  for root in 0..<roots {
    let first = (count.to_int64() * root.to_int64() / roots.to_int64()).to_int()
    let last = (count.to_int64() * (root + 1).to_int64() / roots.to_int64()).to_int()
    let pid = fork_join_spawn_range(first, last, run, reader~)
    if pid < 0 {
      break
    }
    pids.push(pid)
  }
  fork_join_close_pipe(ends[1])
  if pids.is_empty() {
    fork_join_close_pipe(reader)
    None
  } else {
    Some({ pids, expected: roots, reader, })
  }
}

///|
fn fork_join_spawn_range(
  first : Int32,
  last : Int32,
  run : (Int32) -> Unit raise,
  reader~ : Int32 = -1,
) -> Int32 {
  let pid = fork_join_spawn()
  if pid == 0 {
    if reader >= 0 {
      fork_join_close_pipe(reader)
    }
    let success = fork_join_run_branch(first, last, run)
    fork_join_exit(if success { 0 } else { 1 })
  }
  pid
}

///|
fn fork_join_run_branch(
  first : Int32,
  last : Int32,
  run : (Int32) -> Unit raise,
) -> Bool {
  // Launch the largest half first so its own forks overlap ours. Keep the
  // final interval for this process so each fork contributes one worker.
  if first == last - 1 {
    return fork_join_run_interval(run, first)
  }
  let pids : Array[Int32] = []
  let mut next = first
  while next < last - 1 {
    let end = next + (last - next) / 2
    let pid = fork_join_spawn_range(next, end, run)
    if pid < 0 {
      break
    }
    pids.push(pid)
    next = end
  }
  let success = next == last - 1 && fork_join_run_interval(run, next)
  fork_join_reap(pids, success)
}

///|
fn fork_join_run_interval(run : (Int32) -> Unit raise, worker : Int32) -> Bool {
  try {
    run(worker)
    true
  } catch {
    _ => false
  }
}

///|
fn fork_join_reap(pids : Array[Int32], started_all : Bool) -> Bool {
  let mut success = started_all
  for pid in pids {
    if !fork_join_wait(pid) {
      success = false
    }
  }
  success
}

///|
fn fork_join_wait_workers(workers : ForkJoinWorkers) -> Bool raise {
  defer fork_join_close_pipe(workers.reader)
  let success = fork_join_reap(
    workers.pids,
    workers.pids.length() == workers.expected,
  )
  guard fork_join_wait_for_pipe(workers.reader) else {
    raise @base.exception("could not wait for fork-join descendants")
  }
  success
}
