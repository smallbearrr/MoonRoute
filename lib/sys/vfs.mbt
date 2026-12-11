// MoonRoute infrastructure, no OSRM source.

///|
priv struct VfsFile {
  mut data : Bytes
}

///|
let vfs_files : Map[String, VfsFile] = Map([])

///|
/// Stores bytes in the process-local virtual file table. Native file I/O still
/// uses real files and does not read or write this table.
pub fn vfs_put(path : String, data : Bytes) -> Unit {
  let data = Bytes::makei(data.length(), i => data[i])
  match vfs_files.get(path) {
    Some(file) => file.data = data
    None => vfs_files[path] = { data, }
  }
}

///|
/// Returns bytes stored in the process-local virtual file table. Native file
/// I/O still uses real files and does not read or write this table.
pub fn vfs_get(path : String) -> Bytes? {
  vfs_files
  .get(path)
  .map(file => Bytes::makei(file.data.length(), i => file.data[i]))
}

///|
/// Removes a virtual file and reports whether it existed.
pub fn vfs_remove(path : String) -> Bool {
  if vfs_files.contains(path) {
    vfs_files.remove(path)
    true
  } else {
    false
  }
}

///|
/// Lists virtual file paths in dictionary order.
pub fn vfs_list() -> Array[String] {
  let paths = vfs_files.keys().to_array()
  paths.sort()
  paths
}

///|
/// Clears virtual files and directories.
pub fn vfs_clear() -> Unit {
  vfs_files.clear()
  vfs_clear_directories()
}
