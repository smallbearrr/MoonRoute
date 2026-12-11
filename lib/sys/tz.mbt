///|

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
/// With no host time-zone data, accepts UTC, Etc/UTC, and the empty string.
pub fn local_time(timezone : String, utc_seconds : Int64) -> LocalTime? {
  local_time_impl(timezone, utc_seconds)
}
