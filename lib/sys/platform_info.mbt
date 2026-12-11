// MoonRoute infrastructure, no OSRM source.

///|
/// Returns 1 for Linux, 2 for Windows, 3 for macOS, 4 for FreeBSD, and 0 for unknown systems, including targets without a host OS.
pub fn operating_system() -> Int32 {
  operating_system_impl()
}

///|
/// Returns whether the target is little-endian, or `None` for unknown byte order. Targets without a host OS use little-endian order.
pub fn is_little_endian() -> Bool? {
  is_little_endian_impl()
}

///|
/// Returns the size in bytes of a native pointer, or 4 on other targets.
pub fn pointer_bytes() -> Int32 {
  pointer_bytes_impl()
}
