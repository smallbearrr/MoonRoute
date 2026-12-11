// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn peak_resident_memory_bytes_ffi() -> UInt64 = "moonroute_peak_resident_memory_bytes"

///|
fn peak_resident_memory_bytes_impl() -> UInt64? {
  match peak_resident_memory_bytes_ffi() {
    0xffffffffffffffffUL => None
    bytes => Some(bytes)
  }
}
