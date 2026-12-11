///|

///|
/// Shared memory operations raise on targets without shared memory.
pub fn sysv_key(path : String, project_id : UInt16) -> Int32 raise {
  sysv_key_impl(path, project_id)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shmget(key : Int32, size : Int64, create : Bool) -> Int32 raise {
  sysv_shmget_impl(key, size, create)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shmat(identifier : Int32, read_only : Bool) -> Int64 raise {
  sysv_shmat_impl(identifier, read_only)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shmdt(address : Int64) -> Unit raise {
  sysv_shmdt_impl(address)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shm_stat(identifier : Int32) -> (Int64, Int64) raise {
  sysv_shm_stat_impl(identifier)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shm_stat_result(identifier : Int32) -> (Int64, Int64, Int32) raise {
  sysv_shm_stat_result_impl(identifier)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shm_remove(identifier : Int32) -> Bool raise {
  sysv_shm_remove_impl(identifier)
}

///|
/// Raises when shared memory is unavailable.
pub fn sysv_shm_lock(identifier : Int32) -> Int32 raise {
  sysv_shm_lock_impl(identifier)
}

///|
/// Sleeps on the native target. Returns immediately on other targets.
pub fn sleep_millis(milliseconds : Int32) -> Unit {
  sleep_millis_impl(milliseconds)
}
