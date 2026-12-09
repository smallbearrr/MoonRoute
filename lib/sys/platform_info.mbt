// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/fingerprint.hpp, src/util/fingerprint.cpp

///|
extern "c" fn operating_system_ffi() -> Int32 = "moonroute_operating_system"

///|
extern "c" fn byte_order_ffi() -> Int32 = "moonroute_byte_order"

///|
extern "c" fn pointer_bytes_ffi() -> Int32 = "moonroute_pointer_bytes"

///|
/// Returns 1 for Linux, 2 for Windows, 3 for macOS, 4 for FreeBSD, and 0 for unknown systems.
pub fn operating_system() -> Int32 {
  operating_system_ffi()
}

///|
/// Returns whether the target is little-endian, or `None` for unknown byte order.
pub fn is_little_endian() -> Bool? {
  match byte_order_ffi() {
    1 => Some(true)
    2 => Some(false)
    _ => None
  }
}

///|
/// Returns the size in bytes of a native pointer.
pub fn pointer_bytes() -> Int32 {
  pointer_bytes_ffi()
}
