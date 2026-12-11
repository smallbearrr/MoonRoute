// MoonRoute infrastructure, no OSRM source.

///|
fn portable_stat(path : String) -> (Int64, Bool) raise {
  match vfs_files.get(path) {
    Some(file) => (file.data.length().to_int64(), true)
    None =>
      if vfs_is_directory(path) {
        (0L, false)
      } else {
        let error = if vfs_parent_is_file(path) { 20 } else { 2 }
        raise @base.exception("stat failed with errno \{error}")
      }
  }
}

///|
fn stat_path_impl(path : String) -> (Int64, Bool) raise {
  portable_stat(path)
}

///|
fn fstat_descriptor_impl(descriptor : Int32) -> (Int64, Bool) raise {
  let file = match fileio_descriptors.get(descriptor) {
    Some(file) => file
    None => raise @base.exception("stat failed with errno 9")
  }
  match file.file {
    Some(entry) => (entry.data.length().to_int64(), true)
    None => (0L, false)
  }
}

///|
fn is_regular_file_impl(path : String) -> Bool raise {
  vfs_files.contains(path)
}
