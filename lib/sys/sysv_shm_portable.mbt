// MoonRoute infrastructure, no OSRM source.

///|
fn sysv_key_impl(_path : String, _project_id : UInt16) -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shmget_impl(_key : Int32, _size : Int64, _create : Bool) -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shmat_impl(_identifier : Int32, _read_only : Bool) -> Int64 raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shmdt_impl(_address : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shm_stat_impl(_identifier : Int32) -> (Int64, Int64) raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shm_stat_result_impl(
  _identifier : Int32,
) -> (Int64, Int64, Int32) raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shm_remove_impl(_identifier : Int32) -> Bool raise {
  raise unsupported_shared_memory()
}

///|
fn sysv_shm_lock_impl(_identifier : Int32) -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn sleep_millis_impl(_milliseconds : Int32) -> Unit {
  ()
}
