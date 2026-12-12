// MoonRoute infrastructure, no OSRM source.

///|
#borrow(path)
extern "c" fn fs_mkdir_ffi(path : Bytes) -> Int32 = "moonroute_fs_mkdir"

///|
#borrow(path)
extern "c" fn fs_directory_ffi(path : Bytes) -> Int32 = "moonroute_fs_directory"

///|
#borrow(path)
extern "c" fn fs_path_status_ffi(path : Bytes) -> Int32 = "moonroute_fs_path_status"

///|
#borrow(path, error_number)
extern "c" fn fs_realpath_ffi(
  path : Bytes,
  error_number : FixedArray[Int32],
) -> Bytes = "moonroute_fs_realpath"

///|
#borrow(error_number)
extern "c" fn fs_getcwd_ffi(error_number : FixedArray[Int32]) -> Bytes = "moonroute_fs_getcwd"

///|
#borrow(path)
extern "c" fn fs_rmdir_ffi(path : Bytes) -> Int32 = "moonroute_fs_rmdir"

///|
extern "c" fn fs_getuid_ffi() -> UInt32 = "moonroute_fs_getuid"

///|
#borrow(name, result)
extern "c" fn fs_getenv_ffi(name : Bytes, result : Bytes) -> Int32 = "moonroute_fs_getenv"

///|
#borrow(name, value)
extern "c" fn fs_setenv_ffi(
  name : Bytes,
  value : Bytes,
  unset : Int32,
) -> Int32 = "moonroute_fs_setenv"

///|
fn nul_string(value : String) -> Bytes {
  @utf8.encode(value) + Bytes::make(1, 0)
}

///|
fn fs_getuid_impl() -> UInt32 {
  fs_getuid_ffi()
}

///|
fn fs_mkdir_impl(path : String) -> Int32 {
  fs_mkdir_ffi(nul_string(path))
}

///|
fn fs_is_directory_impl(path : String) -> Bool raise {
  let result = fs_directory_ffi(nul_string(path))
  if result < 0 {
    raise @base.exception("directory query failed with errno {(-result)}")
  }
  result == 1
}

///|
fn fs_path_status_impl(path : String) -> Int32 {
  fs_path_status_ffi(nul_string(path))
}

///|
fn fs_realpath_impl(path : String) -> String raise {
  let error_number = FixedArray::make(1, 0)
  let result = fs_realpath_ffi(nul_string(path), error_number)
  if error_number[0] != 0 {
    let message = @utf8.decode_lossy(result)
    raise @base.exception(
      "cannot resolve path '\{path}' (errno \{error_number[0]}): \{message}",
    )
  }
  @utf8.decode(result) catch {
    _ => raise @base.exception("resolved path for '\{path}' is not valid UTF-8")
  }
}

///|
fn fs_current_directory() -> String raise {
  let error_number = FixedArray::make(1, 0)
  let directory = fs_getcwd_ffi(error_number)
  if error_number[0] != 0 {
    raise @base.exception(
      "cannot get working directory (errno \{error_number[0]})",
    )
  }
  @utf8.decode(directory) catch {
    _ => raise @base.exception("working directory is not valid UTF-8")
  }
}

///|
fn fs_rmdir_impl(path : String) -> Int32 {
  fs_rmdir_ffi(nul_string(path))
}

///|
fn fs_getenv_impl(name : String) -> String? {
  let result = Bytes::make(4096, 0)
  let length = fs_getenv_ffi(nul_string(name), result)
  if length < 0 {
    None
  } else {
    Some(@utf8.decode(result[0:length]) catch { _ => "" })
  }
}

///|
fn fs_setenv_impl(name : String, value : String?) -> Unit raise {
  let encoded_name = nul_string(name)
  let encoded_value = nul_string(value.unwrap_or(""))
  let result = fs_setenv_ffi(
    encoded_name,
    encoded_value,
    if value is None {
      1
    } else {
      0
    },
  )
  if result < 0 {
    raise @base.exception("environment update failed with errno {(-result)}")
  }
}
