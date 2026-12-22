// MoonRoute infrastructure, no OSRM source.

///|
/// A process-local allowance valid during a grouped owner callback.
pub struct SpmdGroup {
  priv owner : Int32
  priv workers : Int32
  priv mut active : Bool
  priv mut running : Bool
}

///|
/// The allowance includes the owner. An unavailable allowance reports zero.
pub fn SpmdGroup::worker_count(self : SpmdGroup) -> Int32 {
  if self.active && !self.running && self.owner == shm_process_id() {
    self.workers
  } else {
    0
  }
}

///|
/// Runs one round within the allowance. Worker zero is the current owner.
/// A failed round retires the allowance after its children have stopped.
pub fn SpmdGroup::run(
  self : SpmdGroup,
  callback : (Int32, SpmdBarrier) -> Unit raise,
) -> Bool raise {
  guard self.worker_count() > 0 else { return false }
  self.running = true
  defer {
    self.running = false
  }
  let success = try {
    if self.workers == 1 {
      spmd_run(1, callback)
    } else {
      spmd_run_group_round(self.workers, callback)
    }
  } catch {
    error => {
      self.active = false
      raise error
    }
  }
  if !success {
    self.active = false
  }
  success
}

///|
/// Runs one owner per result slot, distributing the worker budget evenly.
/// Earlier slots receive any remainder. The calling process only joins.
/// Call from a single-threaded process with exclusive ownership of its
/// children and the default SIGCHLD disposition. Callbacks write their own
/// result slot and may only start children through their group allowance.
/// Owners may read the previous slot contents and must overwrite any result
/// bytes the caller will consume.
/// Returns false when unavailable or after collecting a failed batch. Failed
/// results are cleared after all started processes have stopped. Callbacks
/// execute at most once and the caller handles any fallback.
pub fn spmd_run_groups(
  groups : Int32,
  budget : Int32,
  output : ForkJoinBuffer,
  callback : (Int32, SpmdGroup, ForkJoinBuffer) -> Unit raise,
) -> Bool raise {
  guard groups > 0 && budget > 0 && groups <= output.length else {
    raise @base.exception("invalid SPMD group count, budget, or output length")
  }
  guard !output.running else {
    raise @base.exception("SPMD group output is already active")
  }
  let storage = output.require_storage()
  if groups > budget || budget == 1 || grouped_launch_blocked.val > 0 {
    return false
  }
  output.running = true
  output.accessible = false
  defer {
    output.accessible = true
    output.running = false
  }
  let size = output.length * output.stride
  let success = spmd_start_groups(groups, index => {
    output.accessible = true
    let workers = budget / groups +
      (if index < budget % groups { 1 } else { 0 })
    spmd_with_group(workers, scope => callback(index, scope, output))
  })
  if !success {
    fork_join_zero(storage, size)
  }
  success
}

///|
fn spmd_with_group(
  workers : Int32,
  use_group : (SpmdGroup) -> Unit raise,
) -> Unit raise {
  let scope : SpmdGroup = {
    owner: shm_process_id(),
    workers,
    active: true,
    running: false,
  }
  defer {
    scope.active = false
  }
  use_group(scope)
}
