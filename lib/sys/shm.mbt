///|
/// Locks current and future process mappings in RAM on Linux.
pub fn mlockall_current_future() -> Unit raise {
  mlockall_current_future_impl()
}

///|
/// Shared memory operations raise an exception on targets without shared memory.
pub fn shm_open(
  name : String,
  create~ : Bool = false,
  read_only~ : Bool = false,
) -> Int32 raise {
  shm_open_impl(name, create~, read_only~)
}

///|
pub fn shm_lock_file(descriptor : Int32) -> Unit raise {
  shm_lock_file_impl(descriptor)
}

///|
pub fn shm_resize(descriptor : Int32, size : Int64) -> Unit raise {
  shm_resize_impl(descriptor, size)
}

///|
pub fn shm_map(descriptor : Int32, size : Int64) -> Int64 raise {
  shm_map_impl(descriptor, size)
}

///|
pub fn shm_unmap(address : Int64, size : Int64) -> Unit raise {
  shm_unmap_impl(address, size)
}

///|
pub fn shm_unlink(name : String) -> Unit raise {
  shm_unlink_impl(name)
}

///|
/// On native, installs process-wide handlers that unlink the given POSIX
/// shared memory names before exiting with status `128 + signal`.
/// On other targets this operation has no effect.
pub fn install_cleanup_signal_handlers(shm_names : Array[String]) -> Unit raise {
  install_cleanup_signal_handlers_impl(shm_names)
}

///|
/// Returns the condition field offset. Raises when shared memory is unavailable.
pub fn shm_cond_offset() -> Int32 raise {
  shm_cond_offset_impl()
}

///|
/// Returns the synchronization layout size. Raises when shared memory is unavailable.
pub fn shm_sync_size() -> Int32 raise {
  shm_sync_size_impl()
}

///|
pub fn shm_mutex_init(address : Int64) -> Unit raise {
  shm_mutex_init_impl(address)
}

///|
pub fn shm_cond_init(address : Int64) -> Unit raise {
  shm_cond_init_impl(address)
}

///|
pub fn shm_mutex_lock(address : Int64) -> Unit raise {
  shm_mutex_lock_impl(address)
}

///|
/// Attempts to acquire an initialized shared mutex. Returns false if busy.
pub fn shm_mutex_trylock(address : Int64) -> Bool raise {
  shm_mutex_trylock_impl(address)
}

///|
pub fn shm_mutex_unlock(address : Int64) -> Unit raise {
  shm_mutex_unlock_impl(address)
}

///|
pub fn shm_cond_wait(condition : Int64, mutex : Int64) -> Unit raise {
  shm_cond_wait_impl(condition, mutex)
}

///|
pub fn shm_cond_broadcast(condition : Int64) -> Unit raise {
  shm_cond_broadcast_impl(condition)
}

///|
/// Returns 0 on targets without a host process ID.
pub fn shm_process_id() -> Int32 {
  shm_process_id_impl()
}

///|
pub fn shm_read(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  shm_read_impl(address, offset, bytes, size)
}

///|
pub fn shm_write(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  shm_write_impl(address, offset, bytes, size)
}
