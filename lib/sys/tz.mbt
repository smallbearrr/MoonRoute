///|
pub(all) struct LocalTime {
  year : Int32
  month : Int32
  day : Int32
  hour : Int32
  minute : Int32
  second : Int32
  utc_offset_seconds : Int32
}

///|
#borrow(timezone)
extern "c" fn local_time_ffi(timezone : Bytes, utc_seconds : Int64) -> Bytes = "moonroute_local_time"

///|
pub fn local_time(timezone : String, utc_seconds : Int64) -> LocalTime? {
  let encoded = @utf8.encode(timezone)
  let zone = encoded + Bytes::from_array([b'\x00'][:])
  let result = local_time_ffi(zone, utc_seconds)
  if result.length() != 32 {
    return None
  }
  let status = read_i32(result, 0)
  if status != 0 {
    return None
  }
  Some({
    year: read_i32(result, 4),
    month: read_i32(result, 8),
    day: read_i32(result, 12),
    hour: read_i32(result, 16),
    minute: read_i32(result, 20),
    second: read_i32(result, 24),
    utc_offset_seconds: read_i32(result, 28),
  })
}

///|
fn read_i32(bytes : Bytes, offset : Int32) -> Int32 {
  let mut value = 0
  for i in 0..<4 {
    value = value | (bytes[offset + i].to_int() << (i * 8))
  }
  value
}
