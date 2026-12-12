// MoonRoute infrastructure, no OSRM source.

///|
fn fs_getuid_impl() -> UInt32 {
  0U
}

///|
fn fs_mkdir_impl(path : String) -> Int32 {
  if vfs_files.contains(path) {
    return -17
  }
  if vfs_parent_is_file(path) {
    return -20
  }
  if vfs_is_directory(path) {
    return -17
  }
  if path == "" || !vfs_has_directory_parent(path) {
    return -2
  }
  vfs_directories[path] = ()
  0
}

///|
fn fs_is_directory_impl(path : String) -> Bool raise {
  if vfs_files.contains(path) {
    return false
  }
  let status = fs_path_status_impl(path)
  if status < 0 {
    raise @base.exception("directory query failed with errno \{(-status)}")
  }
  vfs_is_directory(path)
}

///|
fn fs_path_status_impl(path : String) -> Int32 {
  if vfs_files.contains(path) {
    return 0
  }
  if vfs_parent_is_file(path) {
    return -20
  }
  if vfs_is_directory(path) {
    0
  } else {
    -2
  }
}

///|
fn fs_realpath_impl(path : String) -> String raise {
  let status = fs_path_status(path)
  if status != 0 {
    raise @base.exception("cannot resolve path '\{path}' (errno \{(-status)})")
  }
  let components : Array[String] = []
  for component in path.split("/") {
    if component == ".." {
      ignore(components.pop())
    } else if component != "." && component != "" {
      components.push(component.to_owned())
    }
  }
  "/" + components.join("/")
}

///|
fn fs_current_directory() -> String {
  "/"
}

///|
fn fs_rmdir_impl(path : String) -> Int32 {
  if vfs_files.contains(path) || vfs_parent_is_file(path) {
    return -20
  }
  if path == "/" {
    return -16
  }
  if path == "." {
    return -22
  }
  if !vfs_is_directory(path) {
    return -2
  }
  if vfs_has_children(path) {
    return -39
  }
  vfs_directories.remove(path)
  0
}

///|
fn fs_getenv_impl(_name : String) -> String? {
  None
}

///|
fn fs_setenv_impl(_name : String, _value : String?) -> Unit raise {
  raise @base.exception("environment updates are unsupported on this backend")
}
