// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn spmd_barrier_init(participants : Int32) -> Int64 = "moonroute_spmd_init"

///|
extern "c" fn spmd_barrier_wait(storage : Int64) -> Bool = "moonroute_spmd_wait"

///|
extern "c" fn spmd_barrier_abort(storage : Int64) = "moonroute_spmd_abort"

///|
extern "c" fn spmd_barrier_free(storage : Int64) = "moonroute_spmd_free"

///|
extern "c" fn spmd_register_worker(
  storage : Int64,
  worker : Int32,
  pid : Int32,
) = "moonroute_spmd_register_worker"

///|
extern "c" fn spmd_barrier_aborted(storage : Int64) -> Bool = "moonroute_spmd_aborted"

///|
extern "c" fn spmd_kill_worker(pid : Int32) = "moonroute_spmd_kill_worker"

///|
extern "c" fn spmd_cpu_time_microseconds_native() -> Int64 = "moonroute_spmd_cpu_time_microseconds"

///|
fn spmd_cpu_time_backend() -> Int64? {
  let value = spmd_cpu_time_microseconds_native()
  if value < 0L {
    None
  } else {
    Some(value)
  }
}

///|
fn spmd_worker_count_backend(requested : Int32) -> Int32 {
  if requested > 1 && fork_join_can_fork() {
    requested
  } else {
    1
  }
}

///|
fn spmd_run_backend(
  workers : Int32,
  callback : (Int32, SpmdBarrier) -> Unit raise,
) -> Bool raise {
  if !fork_join_can_fork() {
    return false
  }
  let storage = spmd_barrier_init(workers)
  if storage == 0L {
    return false
  }
  defer spmd_barrier_free(storage)
  let barrier = SpmdBarrier::{ storage, aborted: false, }
  let pids : Array[Int32] = []
  let mut spawn_failed = false
  for worker in 1..<workers {
    let pid = fork_join_spawn()
    if pid < 0 {
      spawn_failed = true
      break
    }
    if pid == 0 {
      let success = try {
        callback(worker, barrier)
        true
      } catch {
        _ => false
      }
      if !success {
        barrier.abort()
      }
      fork_join_exit(if success { 0 } else { 1 })
    }
    pids.push(pid)
    spmd_register_worker(storage, worker, pid)
  }
  if spawn_failed {
    barrier.abort()
  }
  let parent_result = if spawn_failed {
    Ok(())
  } else {
    try {
      callback(0, barrier)
      Ok(())
    } catch {
      error => {
        barrier.abort()
        Err(error)
      }
    }
  }
  let mut success = !spmd_barrier_aborted(storage)
  if !success {
    for pid in pids {
      spmd_kill_worker(pid)
    }
  }
  for pid in pids {
    if !fork_join_wait(pid) {
      success = false
    }
  }
  // Children may abort after the parent callback returns but before exit.
  if spmd_barrier_aborted(storage) {
    success = false
  }
  match parent_result {
    Ok(_) => success
    Err(error) => raise error
  }
}
