// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/meminfo.hpp

///|
extern "c" fn peak_resident_memory_bytes_ffi() -> UInt64 = "moonroute_peak_resident_memory_bytes"

///|
/// Return the process's peak resident memory in bytes. `None` indicates
/// Windows. On other platforms, a failed system call returns `Some(0UL)`.
pub fn peak_resident_memory_bytes() -> UInt64? {
  match peak_resident_memory_bytes_ffi() {
    0xffffffffffffffffUL => None
    bytes => Some(bytes)
  }
}
