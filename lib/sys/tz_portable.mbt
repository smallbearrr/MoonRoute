// MoonRoute infrastructure, no OSRM source.

///|
fn local_time_impl(timezone : String, utc_seconds : Int64) -> LocalTime? {
  if timezone != "" && timezone != "UTC" && timezone != "Etc/UTC" {
    return None
  }
  let day_seconds = 86400L
  let mut days = utc_seconds / day_seconds
  let mut seconds = utc_seconds % day_seconds
  if seconds < 0L {
    seconds += day_seconds
    days -= 1L
  }
  // Start the calendar in March so leap day ends each leap year.
  let shifted = days + 719468L
  let era = (if shifted >= 0L { shifted } else { shifted - 146096L }) / 146097L
  let day_of_era = shifted - era * 146097L
  let year_of_era = (
      day_of_era -
      day_of_era / 1460L +
      day_of_era / 36524L -
      day_of_era / 146096L
    ) /
    365L
  let mut year = year_of_era + era * 400L
  let day_of_year = day_of_era -
    (365L * year_of_era + year_of_era / 4L - year_of_era / 100L)
  let month_prime = (5L * day_of_year + 2L) / 153L
  let day = day_of_year - (153L * month_prime + 2L) / 5L + 1L
  let adjustment = if month_prime < 10L { 3L } else { -9L }
  let month = month_prime + adjustment
  year += if month <= 2L { 1L } else { 0L }
  if year < -2147483648L || year > 2147483647L {
    return None
  }
  Some({
    year: year.to_int(),
    month: month.to_int(),
    day: day.to_int(),
    hour: (seconds / 3600L).to_int(),
    minute: (seconds % 3600L / 60L).to_int(),
    second: (seconds % 60L).to_int(),
    utc_offset_seconds: 0,
  })
}
