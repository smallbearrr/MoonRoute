// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn operating_system_ffi() -> Int32 = "moonroute_operating_system"

///|
extern "c" fn byte_order_ffi() -> Int32 = "moonroute_byte_order"

///|
extern "c" fn pointer_bytes_ffi() -> Int32 = "moonroute_pointer_bytes"

///|
fn operating_system_impl() -> Int32 {
  operating_system_ffi()
}

///|
fn is_little_endian_impl() -> Bool? {
  match byte_order_ffi() {
    1 => Some(true)
    2 => Some(false)
    _ => None
  }
}

///|
fn pointer_bytes_impl() -> Int32 {
  pointer_bytes_ffi()
}
