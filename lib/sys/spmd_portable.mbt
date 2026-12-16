// MoonRoute infrastructure, no OSRM source.

///|
fn spmd_cpu_time_backend() -> Int64? {
  None
}

///|
fn spmd_barrier_wait(_storage : Int64) -> Bool {
  false
}

///|
fn spmd_barrier_abort(_storage : Int64) -> Unit {
  ()
}

///|
fn spmd_worker_count_backend(_requested : Int32) -> Int32 {
  1
}

///|
fn spmd_run_backend(
  _workers : Int32,
  _callback : (Int32, SpmdBarrier) -> Unit raise,
) -> Bool {
  false
}
