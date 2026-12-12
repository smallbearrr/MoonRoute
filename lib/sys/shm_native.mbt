// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn mlockall_current_future_ffi() -> Int32 = "moonroute_mlockall_current_future"

///|
fn mlockall_current_future_impl() -> Unit raise {
  let result = mlockall_current_future_ffi()
  if result < 0 {
    raise @base.exception("mlockall failed with errno \{(-result)}")
  }
}

///|
#borrow(name)
extern "c" fn shm_open_ffi(name : Bytes, mode : Int32) -> Int32 = "moonroute_shm_open"

///|
extern "c" fn shm_lock_file_ffi(descriptor : Int32) -> Int32 = "moonroute_shm_lock_file"

///|
extern "c" fn shm_resize_ffi(descriptor : Int32, size : Int64) -> Int32 = "moonroute_shm_resize"

///|
extern "c" fn shm_map_ffi(descriptor : Int32, size : Int64) -> Int64 = "moonroute_shm_map"

///|
extern "c" fn shm_unmap_ffi(address : Int64, size : Int64) -> Int32 = "moonroute_shm_unmap"

///|
#borrow(name)
extern "c" fn shm_unlink_ffi(name : Bytes) -> Int32 = "moonroute_shm_unlink"

///|
extern "c" fn shm_cond_offset_ffi() -> Int32 = "moonroute_shm_cond_offset"

///|
extern "c" fn shm_sync_size_ffi() -> Int32 = "moonroute_shm_sync_size"

///|
extern "c" fn shm_mutex_init_ffi(address : Int64) -> Int32 = "moonroute_shm_mutex_init"

///|
extern "c" fn shm_cond_init_ffi(address : Int64) -> Int32 = "moonroute_shm_cond_init"

///|
extern "c" fn shm_mutex_lock_ffi(address : Int64) -> Int32 = "moonroute_shm_mutex_lock"

///|
extern "c" fn shm_mutex_trylock_ffi(address : Int64) -> Int32 = "moonroute_shm_mutex_trylock"

///|
extern "c" fn shm_mutex_unlock_ffi(address : Int64) -> Int32 = "moonroute_shm_mutex_unlock"

///|
extern "c" fn shm_cond_wait_ffi(condition : Int64, mutex : Int64) -> Int32 = "moonroute_shm_cond_wait"

///|
extern "c" fn shm_cond_broadcast_ffi(condition : Int64) -> Int32 = "moonroute_shm_cond_broadcast"

///|
extern "c" fn shm_process_id_ffi() -> Int32 = "moonroute_shm_process_id"

///|
#borrow(bytes)
extern "c" fn shm_read_ffi(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Int32 = "moonroute_shm_read"

///|
#borrow(bytes)
extern "c" fn shm_write_ffi(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Int32 = "moonroute_shm_write"

///|
fn shm_open_impl(
  name : String,
  create~ : Bool = false,
  read_only~ : Bool = false,
) -> Int32 raise {
  let encoded = @utf8.encode(name) + Bytes::make(1, 0)
  let mode = if read_only { 0 } else if create { 2 } else { 1 }
  let result = shm_open_ffi(encoded, mode)
  if result < 0 {
    raise @base.exception(
      "shared memory open failed with errno \{(-result).to_string()}",
    )
  }
  result
}

///|
fn shm_lock_file_impl(descriptor : Int32) -> Unit raise {
  let result = shm_lock_file_ffi(descriptor)
  if result < 0 {
    raise @base.exception(
      "shared memory file lock failed with errno \{(-result).to_string()}",
    )
  }
}

///|
fn shm_resize_impl(descriptor : Int32, size : Int64) -> Unit raise {
  let result = shm_resize_ffi(descriptor, size)
  if result < 0 {
    raise @base.exception(
      "shared memory resize failed with errno \{(-result).to_string()}",
    )
  }
}

///|
fn shm_map_impl(descriptor : Int32, size : Int64) -> Int64 raise {
  let result = shm_map_ffi(descriptor, size)
  if result == 0L {
    raise @base.exception("shared memory map failed")
  }
  result
}

///|
fn shm_unmap_impl(address : Int64, size : Int64) -> Unit raise {
  if shm_unmap_ffi(address, size) < 0 {
    raise @base.exception("shared memory unmap failed")
  }
}

///|
fn shm_unlink_impl(name : String) -> Unit raise {
  let encoded = @utf8.encode(name) + Bytes::make(1, 0)
  if shm_unlink_ffi(encoded) < 0 {
    raise @base.exception("shared memory unlink failed")
  }
}

///|
fn shm_cond_offset_impl() -> Int32 {
  shm_cond_offset_ffi()
}

///|
fn shm_sync_size_impl() -> Int32 {
  shm_sync_size_ffi()
}

///|
fn shm_mutex_init_impl(address : Int64) -> Unit raise {
  if shm_mutex_init_ffi(address) < 0 {
    raise @base.exception("shared mutex initialization failed")
  }
}

///|
fn shm_cond_init_impl(address : Int64) -> Unit raise {
  if shm_cond_init_ffi(address) < 0 {
    raise @base.exception("shared condition initialization failed")
  }
}

///|
fn shm_mutex_lock_impl(address : Int64) -> Unit raise {
  if shm_mutex_lock_ffi(address) < 0 {
    raise @base.exception("shared mutex lock failed")
  }
}

///|
fn shm_mutex_trylock_impl(address : Int64) -> Bool raise {
  let status = shm_mutex_trylock_ffi(address)
  if status < 0 {
    raise @base.exception(
      "shared mutex try-lock failed with errno \{(-status)}",
    )
  }
  status == 1
}

///|
fn shm_mutex_unlock_impl(address : Int64) -> Unit raise {
  if shm_mutex_unlock_ffi(address) < 0 {
    raise @base.exception("shared mutex unlock failed")
  }
}

///|
fn shm_cond_wait_impl(condition : Int64, mutex : Int64) -> Unit raise {
  if shm_cond_wait_ffi(condition, mutex) < 0 {
    raise @base.exception("shared condition wait failed")
  }
}

///|
fn shm_cond_broadcast_impl(condition : Int64) -> Unit raise {
  if shm_cond_broadcast_ffi(condition) < 0 {
    raise @base.exception("shared condition broadcast failed")
  }
}

///|
fn shm_process_id_impl() -> Int32 {
  shm_process_id_ffi()
}

///|
fn shm_read_impl(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  if shm_read_ffi(address, offset, bytes, size) < 0 {
    raise @base.exception("shared memory read failed")
  }
}

///|
fn shm_write_impl(
  address : Int64,
  offset : Int32,
  bytes : Bytes,
  size : Int32,
) -> Unit raise {
  if shm_write_ffi(address, offset, bytes, size) < 0 {
    raise @base.exception("shared memory write failed")
  }
}

///|
#borrow(names)
extern "c" fn install_cleanup_signal_handlers_ffi(names : Bytes) -> Int32 = "moonroute_install_cleanup_signal_handlers"

///|
fn install_cleanup_signal_handlers_impl(
  shm_names : Array[String],
) -> Unit raise {
  let names = StringBuilder()
  for name in shm_names {
    if name.is_empty() || name.contains("\u0000") {
      raise @base.exception("invalid shared memory name")
    }
    names.write_string(name)
    names.write_char('\u0000')
  }
  let result = install_cleanup_signal_handlers_ffi(
    @utf8.encode(names.to_string()),
  )
  if result < 0 {
    raise @base.exception(
      "could not install cleanup signal handlers (errno \{(-result)})",
    )
  }
}
