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
extern "c" fn spmd_groups_begin() -> Int32 = "moonroute_spmd_groups_begin"

///|
extern "c" fn spmd_groups_end(previous : Int32) = "moonroute_spmd_groups_end"

///|
extern "c" fn spmd_group_owner_enter(parent : Int32) -> Bool = "moonroute_spmd_group_owner_enter"

///|
extern "c" fn spmd_group_child_enter(parent : Int32) -> Bool = "moonroute_spmd_group_child_enter"

///|
extern "c" fn spmd_group_reap_orphans(group : Int32) -> Bool = "moonroute_spmd_group_reap_orphans"

///|
fn spmd_start_groups(
  groups : Int32,
  run : (Int32) -> Unit raise,
  spawn~ : () -> Int32 = fork_join_spawn,
) -> Bool {
  guard fork_join_can_fork() else { return false }
  let previous = spmd_groups_begin()
  guard previous >= 0 else { return false }
  defer spmd_groups_end(previous)
  let pids : Array[Int32] = []
  let parent = shm_process_id()
  for index in 0..<groups {
    let pid = spawn()
    if pid < 0 {
      break
    }
    if pid == 0 {
      let success = if !spmd_group_owner_enter(parent) {
        false
      } else {
        // Every grouped owner carries this process-local scope into all of
        // its descendants.  A callback may use its own ordinary fork_join,
        // but it cannot open another grouped owner batch and exceed the
        // top-level budget.
        grouped_launch_blocked.val += 1
        let result = fork_join_run_interval(run, index)
        grouped_launch_blocked.val -= 1
        result
      }
      fork_join_exit(if success { 0 } else { 1 })
    }
    pids.push(pid)
  }
  let mut success = pids.length() == groups
  if !success {
    for pid in pids {
      spmd_kill_worker(pid)
    }
  }
  for pid in pids {
    if !fork_join_wait(pid) {
      success = false
    }
    if !spmd_group_reap_orphans(pid) {
      success = false
    }
  }
  success
}

///|
extern "c" fn spmd_group_participant_finished(storage : Int64) = "moonroute_spmd_group_participant_finished"

///|
extern "c" fn spmd_group_reap_round(storage : Int64) -> Bool = "moonroute_spmd_group_reap_round"

///|
extern "c" fn spmd_group_signal_state_ok() -> Bool = "moonroute_spmd_group_signal_state_ok"

///|
fn spmd_run_group_round(
  workers : Int32,
  callback : (Int32, SpmdBarrier) -> Unit raise,
  spawn~ : () -> Int32 = fork_join_spawn,
) -> Bool raise {
  guard spmd_group_signal_state_ok() else { return false }
  let storage = spmd_barrier_init(workers)
  guard storage != 0L else { return false }
  defer spmd_barrier_free(storage)
  let barrier : SpmdBarrier = { storage, aborted: false, }
  let parent = shm_process_id()
  for worker in 1..<workers {
    let pid = spawn()
    if pid < 0 {
      barrier.abort()
      ignore(spmd_group_reap_round(storage))
      return false
    }
    if pid == 0 {
      let success = spmd_group_child_enter(parent) &&
        fork_join_run_interval(index => callback(index, barrier), worker)
      if !success {
        barrier.abort()
      }
      spmd_group_participant_finished(storage)
      fork_join_exit(if success { 0 } else { 1 })
    }
    spmd_register_worker(storage, worker, pid)
  }
  let result = try {
    callback(0, barrier)
    Ok(())
  } catch {
    error => {
      barrier.abort()
      Err(error)
    }
  }
  spmd_group_participant_finished(storage)
  let success = spmd_group_reap_round(storage)
  barrier.aborted = true
  match result {
    Ok(_) => success
    Err(error) => raise error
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
  defer {
    barrier.aborted = true
  }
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
