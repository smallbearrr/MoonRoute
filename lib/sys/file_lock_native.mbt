// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
#borrow(path)
extern "c" fn file_lock_open_ffi(path : Bytes) -> Int32 = "moonroute_file_lock_open"

///|
extern "c" fn file_lock_try_ffi(descriptor : Int32) -> Int32 = "moonroute_file_lock_try"

///|
extern "c" fn file_lock_wait_ffi(descriptor : Int32) -> Int32 = "moonroute_file_lock_wait"

///|
extern "c" fn file_lock_unlock_ffi(descriptor : Int32) -> Int32 = "moonroute_file_lock_unlock"

///|
fn check_file_lock_status(
  path : String,
  action : String,
  status : Int32,
) -> Unit raise {
  if status < 0 {
    raise @base.exception(
      "cannot \{action} lock file '\{path}' (errno \{(-status)})",
    )
  }
}

///|
fn file_lock_open(path : String) -> Int32 raise {
  let descriptor = file_lock_open_ffi(nul_string(path))
  check_file_lock_status(path, "open", descriptor)
  descriptor
}

///|
fn file_lock_try(lock : FileLock) -> Bool raise {
  let status = file_lock_try_ffi(lock.descriptor)
  check_file_lock_status(lock.path, "acquire", status)
  status == 1
}

///|
fn file_lock_wait(lock : FileLock) -> Unit raise {
  check_file_lock_status(
    lock.path,
    "acquire",
    file_lock_wait_ffi(lock.descriptor),
  )
}

///|
fn file_lock_unlock(lock : FileLock) -> Unit raise {
  check_file_lock_status(
    lock.path,
    "release",
    file_lock_unlock_ffi(lock.descriptor),
  )
}

///|
fn file_lock_close(_lock : FileLock, descriptor : Int32) -> Unit raise {
  fileio_close(descriptor)
}
