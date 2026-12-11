// MoonRoute infrastructure, no OSRM source.

///|
/// Returns size and regular-file status. Virtual directory sizes are zero.
pub fn stat_path(path : String) -> (Int64, Bool) raise {
  stat_path_impl(path)
}

///|
pub fn fstat_descriptor(descriptor : Int32) -> (Int64, Bool) raise {
  fstat_descriptor_impl(descriptor)
}

///|
pub fn is_regular_file(path : String) -> Bool raise {
  is_regular_file_impl(path)
}
