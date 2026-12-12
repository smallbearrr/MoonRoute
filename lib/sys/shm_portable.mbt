// MoonRoute infrastructure, no OSRM source.

///|
fn mlockall_current_future_impl() -> Unit raise {
  raise @base.exception("mlockall is unsupported on this backend")
}

///|
fn unsupported_shared_memory() -> @base.Exception {
  @base.exception("shared memory is unsupported on this backend")
}

///|
fn shm_open_impl(
  name : String,
  create~ : Bool = false,
  read_only~ : Bool = false,
) -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn shm_lock_file_impl(descriptor : Int32) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_resize_impl(descriptor : Int32, size : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_map_impl(descriptor : Int32, size : Int64) -> Int64 raise {
  raise unsupported_shared_memory()
}

///|
fn shm_unmap_impl(address : Int64, size : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_unlink_impl(name : String) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn install_cleanup_signal_handlers_impl(_shm_names : Array[String]) -> Unit {

}

///|
fn shm_cond_offset_impl() -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn shm_sync_size_impl() -> Int32 raise {
  raise unsupported_shared_memory()
}

///|
fn shm_mutex_init_impl(address : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_cond_init_impl(address : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_mutex_lock_impl(address : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_mutex_trylock_impl(_address : Int64) -> Bool raise {
  raise unsupported_shared_memory()
}

///|
fn shm_mutex_unlock_impl(address : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_cond_wait_impl(condition : Int64, mutex : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_cond_broadcast_impl(condition : Int64) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_process_id_impl() -> Int32 {
  0
}

///|
fn shm_read_impl(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  raise unsupported_shared_memory()
}

///|
fn shm_write_impl(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  raise unsupported_shared_memory()
}
