// MoonRoute infrastructure, no OSRM source.

///|
fn floor_div(value : Int64, divisor : Int64) -> Int64 {
  let quotient = value / divisor
  if value % divisor < 0L {
    quotient - 1L
  } else {
    quotient
  }
}

///|
fn days_from_date(year : Int64, month : Int64, day : Int64) -> Int64 {
  let year = if month <= 2L { year - 1L } else { year }
  let era = floor_div(year, 400L)
  let year_in_era = year - era * 400L
  let march_month = if month > 2L { month - 3L } else { month + 9L }
  let day_in_year = (153L * march_month + 2L) / 5L + day - 1L
  era * 146097L +
  year_in_era * 365L +
  year_in_era / 4L -
  year_in_era / 100L +
  day_in_year -
  719468L
}

///|
fn format_utc(seconds : Int64) -> String raise OsmError {
  if seconds < -62167219200L || seconds > 253402300799L {
    raise OsmError("replication timestamp outside years 0000..9999")
  }
  let days = floor_div(seconds, 86400L)
  let time = seconds - 86400L * days
  // Work in Gregorian 400-year eras starting in March.
  let shifted = days + 719468L
  let era = floor_div(shifted, 146097L)
  let day_in_era = shifted - era * 146097L
  let year_in_era = (
      day_in_era -
      day_in_era / 1460L +
      day_in_era / 36524L -
      day_in_era / 146096L
    ) /
    365L
  let day_in_year = day_in_era -
    (365L * year_in_era + year_in_era / 4L - year_in_era / 100L)
  let march_month = (5L * day_in_year + 2L) / 153L
  let day = day_in_year - (153L * march_month + 2L) / 5L + 1L
  let month = if march_month < 10L {
    march_month + 3L
  } else {
    march_month - 9L
  }
  let year = year_in_era + era * 400L + (if month <= 2L { 1L } else { 0L })
  let year_text = pad_decimal(year, 4)
  let month_text = pad_decimal(month, 2)
  let day_text = pad_decimal(day, 2)
  let hour = pad_decimal(time / 3600L, 2)
  let minute = pad_decimal(time / 60L % 60L, 2)
  let second = pad_decimal(time % 60L, 2)
  "\{year_text}-\{month_text}-\{day_text}T\{hour}:\{minute}:\{second}Z"
}

///|
fn pad_decimal(value : Int64, width : Int32) -> String {
  let text = value.to_string()
  "0".repeat(width - text.length()) + text
}

///|
fn timestamp_part(
  text : String,
  start : Int32,
  end : Int32,
) -> Int64 raise OsmError {
  let mut value = 0L
  for i in start..<end {
    let unit = text[i].to_int()
    if unit < 48 || unit > 57 {
      raise OsmError("invalid timestamp")
    }
    value = value * 10L + (unit - 48).to_int64()
  }
  value
}

///|
fn parse_utc(text : String) -> Int64 raise OsmError {
  if text.length() != 20 ||
    text[4] != 45 ||
    text[7] != 45 ||
    text[10] != 84 ||
    text[13] != 58 ||
    text[16] != 58 ||
    text[19] != 90 {
    raise OsmError("invalid timestamp")
  }
  let year = timestamp_part(text, 0, 4)
  let month = timestamp_part(text, 5, 7)
  let day = timestamp_part(text, 8, 10)
  let hour = timestamp_part(text, 11, 13)
  let minute = timestamp_part(text, 14, 16)
  let second = timestamp_part(text, 17, 19)
  let max_day = match month {
    1L | 3L | 5L | 7L | 8L | 10L | 12L => 31L
    4L | 6L | 9L | 11L => 30L
    2L =>
      if year % 4L == 0L && (year % 100L != 0L || year % 400L == 0L) {
        29L
      } else {
        28L
      }
    _ => 0L
  }
  if day < 1L || day > max_day || hour > 23L || minute > 59L || second > 59L {
    raise OsmError("invalid timestamp")
  }
  days_from_date(year, month, day) * 86400L +
  hour * 3600L +
  minute * 60L +
  second
}
