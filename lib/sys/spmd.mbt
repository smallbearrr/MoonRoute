// MoonRoute infrastructure, no OSRM source.

///|
/// Process-shared barrier used by a long-lived SPMD worker group.
pub struct SpmdBarrier {
  priv storage : Int64
  priv mut aborted : Bool
}

///|
let grouped_launch_blocked : Ref[Int32] = { val: 0, }

///|
/// Waits for all participants. Returns false if the group aborts or a worker
/// exits while the group is waiting for it.
pub fn SpmdBarrier::wait(self : SpmdBarrier) -> Bool {
  !self.aborted && (self.storage == 0L || spmd_barrier_wait(self.storage))
}

///|
/// Releases any participants waiting at this barrier with a failure result.
pub fn SpmdBarrier::abort(self : SpmdBarrier) -> Unit {
  if !self.aborted && self.storage != 0L {
    spmd_barrier_abort(self.storage)
  }
  self.aborted = true
}

///|
/// Starts a persistent group with worker 0 in the calling process. Each
/// worker callback remains alive until it returns. Call from a single-threaded
/// process that owns its children. The barrier is valid inside the callback.
/// Returns false after a failed launch, abort, or child exit with an error.
/// Backends without fork support decline multi-worker runs.
pub fn spmd_run(
  workers : Int32,
  callback : (Int32, SpmdBarrier) -> Unit raise,
) -> Bool raise {
  guard workers > 0 else {
    raise @base.exception("SPMD worker count must be positive")
  }
  grouped_launch_blocked.val += 1
  defer {
    grouped_launch_blocked.val -= 1
  }
  if workers == 1 {
    let barrier = SpmdBarrier::{ storage: 0L, aborted: false, }
    defer {
      barrier.aborted = true
    }
    callback(0, barrier)
    return !barrier.aborted
  }
  spmd_run_backend(workers, callback)
}

///|
/// Returns the process count available for an SPMD run on this backend.
pub fn spmd_worker_count(requested : Int32) -> Int32 {
  spmd_worker_count_backend(requested)
}

///|
/// Returns user and system CPU time used by this process and its completed
/// child processes, when the native platform exposes that information.
pub fn spmd_cpu_time_microseconds() -> Int64? {
  spmd_cpu_time_backend()
}
