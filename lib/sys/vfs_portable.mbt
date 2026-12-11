// MoonRoute infrastructure, no OSRM source.

///|
/// Portable file I/O reads and writes the process-local virtual file table.
pub fn vfs_enabled() -> Bool {
  true
}

///|
let vfs_directories : Map[String, Unit] = Map([])

///|
fn vfs_clear_directories() -> Unit {
  vfs_directories.clear()
}

///|
fn vfs_parent(path : String) -> String? {
  if path == "/" {
    return None
  }
  for index = path.length() - 1; index >= 0; index = index - 1 {
    if path[index] == '/' {
      return Some(if index == 0 { "/" } else { path[:index].to_owned() })
    }
  }
  None
}

///|
fn vfs_has_children(path : String) -> Bool {
  let prefix = if path == "/" { path } else { path + "/" }
  for file in vfs_files.keys() {
    if file != path && file.has_prefix(prefix) {
      return true
    }
  }
  for directory in vfs_directories.keys() {
    if directory != path && directory.has_prefix(prefix) {
      return true
    }
  }
  false
}

///|
fn vfs_is_directory(path : String) -> Bool {
  path == "/" ||
  path == "." ||
  (path != "" && (vfs_directories.contains(path) || vfs_has_children(path)))
}

///|
fn vfs_has_directory_parent(path : String) -> Bool {
  match vfs_parent(path) {
    Some(parent) => vfs_is_directory(parent)
    None => true
  }
}

///|
fn vfs_parent_is_file(path : String) -> Bool {
  let mut current = vfs_parent(path)
  while current is Some(parent) {
    if vfs_files.contains(parent) {
      return true
    }
    current = vfs_parent(parent)
  }
  false
}
