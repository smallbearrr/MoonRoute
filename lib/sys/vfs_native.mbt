// MoonRoute infrastructure, no OSRM source.

///|
/// Native file I/O uses real files and does not read or write the virtual table.
pub fn vfs_enabled() -> Bool {
  false
}

///|
fn vfs_clear_directories() -> Unit {
  ()
}
