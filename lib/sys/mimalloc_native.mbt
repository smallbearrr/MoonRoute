// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn mimalloc_enable_large_os_pages_ffi() = "moonroute_mimalloc_enable_large_os_pages"

///|
fn mimalloc_enable_large_os_pages_impl() -> Unit {
  mimalloc_enable_large_os_pages_ffi()
}
