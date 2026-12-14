// MoonRoute infrastructure, no OSRM source.

///|
/// Enables large operating system pages for the current allocator process.
pub fn mimalloc_enable_large_os_pages() -> Unit {
  mimalloc_enable_large_os_pages_impl()
}
