///|

///|
/// Returns the user ID, or 0 on targets without a host user ID.
pub fn fs_getuid() -> UInt32 {
  fs_getuid_impl()
}

///|
/// Creates a directory. Returns 0 on success or a negative errno value on
/// failure. The portable backend keeps directories in memory.
pub fn fs_mkdir(path : String) -> Int32 {
  fs_mkdir_impl(path)
}

///|
pub fn fs_is_directory(path : String) -> Bool raise {
  fs_is_directory_impl(path)
}

///|
/// Returns 0 for an existing path, -2 for a missing path, or a negative errno.
pub fn fs_path_status(path : String) -> Int32 {
  fs_path_status_impl(path)
}

///|
/// Returns the canonical absolute path of an existing file or directory.
/// Native resolves symlinks. The portable backend normalizes from the virtual root.
pub fn fs_realpath(path : String) -> String raise {
  if path.contains_code_unit(0) {
    raise @base.exception("cannot resolve a path containing a NUL character")
  }
  fs_realpath_impl(path)
}

///|
/// Adds the current directory to a relative path without resolving any components.
pub fn fs_absolute(path : String) -> String raise {
  if path.has_prefix("/") {
    return path
  }
  let directory = fs_current_directory()
  if directory.has_suffix("/") {
    directory + path
  } else {
    directory + "/" + path
  }
}

///|
/// Removes an empty directory. The portable backend returns 0 on success or
/// a negative errno value on failure.
pub fn fs_rmdir(path : String) -> Int32 {
  fs_rmdir_impl(path)
}

///|
/// Returns the environment value, or `None` on targets without a host environment.
pub fn fs_getenv(name : String) -> String? {
  fs_getenv_impl(name)
}

///|
/// Sets or unsets an environment value. Targets without a host environment raise an exception.
pub fn fs_setenv(name : String, value : String?) -> Unit raise {
  fs_setenv_impl(name, value)
}
