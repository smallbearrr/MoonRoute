// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/opening_hours.hpp, src/util/opening_hours.cpp

///|
#derive(Eq, Debug)
pub(all) enum Modifier {
  Unknown
  Open
  Closed
  Off
  Is24_7
}

///|
#derive(Eq, Debug)
pub(all) enum Event {
  Invalid
  NoEvent
  Dawn
  Sunrise
  Sunset
  Dusk
}

///|
#derive(Eq, Debug)
pub(all) struct Time {
  event : Event
  minutes : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct TimeSpan {
  from : Time
  to : Time
}

///|
#derive(Eq, Debug)
pub(all) struct WeekdayRange {
  weekdays : Int32
  overnight_weekdays : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct Monthday {
  year : Int32
  month : Int32
  day : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct MonthdayRange {
  from : Monthday
  to : Monthday
}

///|
#derive(Eq, Debug)
pub(all) struct CivilTime {
  year : Int32
  month : Int32
  day : Int32
  weekday : Int32
  hour : Int32
  minute : Int32
  second : Int32
}

///|
#derive(Debug)
pub(all) struct OpeningHours {
  times : Array[TimeSpan]
  weekdays : Array[WeekdayRange]
  monthdays : Array[MonthdayRange]
  modifier : Modifier
}

///|
pub fn Time::new(hour : Int32, minute : Int32) -> Time {
  { event: NoEvent, minutes: hour * 60 + minute, }
}

///|
pub fn TimeSpan::new(from : Time, to : Time) -> TimeSpan {
  let end = if to.minutes < from.minutes {
    { ..to, minutes: to.minutes + 24 * 60, }
  } else {
    to
  }
  { from, to: end, }
}

///|
pub fn TimeSpan::is_in_range(
  self : TimeSpan,
  time : CivilTime,
  use_curr_day : Ref[Bool],
  use_next_day : Ref[Bool],
) -> Bool {
  if self.from.event != NoEvent || self.to.event != NoEvent {
    return false
  }
  let minutes = time.hour * 60 + time.minute
  if self.to.minutes > 24 * 60 {
    use_curr_day.val = self.from.minutes <= minutes
    use_next_day.val = minutes < self.to.minutes - 24 * 60
  } else {
    use_curr_day.val = self.from.minutes <= minutes && minutes < self.to.minutes
    use_next_day.val = false
  }
  use_curr_day.val || use_next_day.val
}

///|
pub fn WeekdayRange::new(from : Int32, to : Int32) -> WeekdayRange {
  let mut mask = 0
  let mut day = from
  let mut count = 0
  while count < 7 {
    mask = mask | (1 << day)
    if day == to {
      break
    }
    day = (day + 1) % 7
    count += 1
  }
  { weekdays: mask, overnight_weekdays: ((mask << 1) | (mask >> 6)) & 0x7f, }
}

///|
pub fn WeekdayRange::is_in_range(
  self : WeekdayRange,
  time : CivilTime,
  use_curr_day : Bool,
  use_next_day : Bool,
) -> Bool {
  (use_curr_day && (self.weekdays & (1 << time.weekday)) != 0) ||
  (use_next_day && (self.overnight_weekdays & (1 << time.weekday)) != 0)
}

///|
pub fn Monthday::is_valid(self : Monthday) -> Bool {
  self.year > 0 || self.month != 0 || self.day != 0
}

///|
fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    2 => if is_leap_year(year) { 29 } else { 28 }
    4 | 6 | 9 | 11 => 30
    _ => 31
  }
}

///|
fn date_ordinal(year : Int32, month : Int32, day : Int32) -> Int64 {
  let adjusted_year = if month <= 2 { year - 1 } else { year }
  let era = adjusted_year / 400
  let year_of_era = adjusted_year - era * 400
  let adjusted_month = if month > 2 { month - 3 } else { month + 9 }
  let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1
  let day_of_era = year_of_era * 365 +
    year_of_era / 4 -
    year_of_era / 100 +
    day_of_year
  (era * 146097 + day_of_era).to_int64()
}

///|
pub fn MonthdayRange::is_in_range(
  self : MonthdayRange,
  time : CivilTime,
  use_curr_day : Bool,
  use_next_day : Bool,
) -> Bool {
  if time.month < 1 ||
    time.month > 12 ||
    time.day < 1 ||
    time.day > days_in_month(time.year, time.month) {
    return false
  }
  let current = date_ordinal(time.year, time.month, time.day)
  let from_year = if self.from.year == 0 { time.year } else { self.from.year }
  let from_month = if self.from.month == 0 {
    time.month
  } else {
    self.from.month
  }
  let from_day = if self.from.day == 0 { 1 } else { self.from.day }
  let to_year = if self.to.year != 0 {
    self.to.year
  } else if self.from.year != 0 {
    self.from.year
  } else {
    time.year
  }
  let to_month = if self.to.month != 0 {
    self.to.month
  } else if self.from.month != 0 {
    self.from.month
  } else {
    time.month
  }
  let to_day = if self.to.day != 0 {
    self.to.day
  } else if self.to.month != 0 {
    days_in_month(to_year, to_month)
  } else {
    from_day
  }
  let mut first = date_ordinal(from_year, from_month, from_day)
  let mut last = date_ordinal(to_year, to_month, to_day)
  let inverse = self.from.year == 0 && self.to.year == 0 && first > last
  if inverse {
    let old_first = first
    first = last
    last = old_first
  }
  if !use_curr_day {
    first += 1
  }
  if use_next_day {
    last += 1
  }
  let inside = first <= current && current <= last
  if inverse {
    !inside
  } else {
    inside
  }
}

///|
pub fn OpeningHours::is_in_range(self : OpeningHours, time : CivilTime) -> Bool {
  if self.times.is_empty() &&
    self.weekdays.is_empty() &&
    self.monthdays.is_empty() {
    return false
  }
  let use_curr_day = Ref::new(true)
  let use_next_day = Ref::new(false)
  let time_match = self.times.is_empty() ||
    self.times.any(fn(span) {
      span.is_in_range(time, use_curr_day, use_next_day)
    })
  let weekday_match = self.weekdays.is_empty() ||
    self.weekdays.any(fn(range) {
      range.is_in_range(time, use_curr_day.val, use_next_day.val)
    })
  let monthday_match = self.monthdays.is_empty() ||
    self.monthdays.any(fn(range) {
      range.is_in_range(time, use_curr_day.val, use_next_day.val)
    })
  time_match && weekday_match && monthday_match
}

///|
pub fn check_opening_hours(
  input : Array[OpeningHours],
  time : CivilTime,
) -> Bool {
  let mut is_open = false
  for hours in input {
    if hours.modifier == Is24_7 {
      return true
    }
    if hours.is_in_range(time) {
      is_open = hours.modifier == Open
    }
  }
  is_open
}

///|
fn parse_number(input : StringView) -> Int32? {
  if input.is_empty() {
    return None
  }
  let mut result = 0
  for char in input {
    if char < '0' || char > '9' {
      return None
    }
    result = result * 10 + (char.to_int() - '0'.to_int())
  }
  Some(result)
}

///|
fn find_char(input : StringView, target : Char) -> Int32? {
  for index in 0..<input.length() {
    if input.get_char(index) == Some(target) {
      return Some(index)
    }
  }
  None
}

///|
fn split_strings(input : StringView, delimiter : String) -> Array[String] {
  let parts : Array[String] = []
  for part in input.split(delimiter) {
    let owned = part.to_owned()
    if owned != "" {
      parts.push(owned)
    }
  }
  parts
}

///|
fn weekday_index(token : StringView) -> Int32? {
  match token {
    "Su" => Some(0)
    "Mo" => Some(1)
    "Tu" => Some(2)
    "We" => Some(3)
    "Th" => Some(4)
    "Fr" => Some(5)
    "Sa" => Some(6)
    _ => None
  }
}

///|
fn month_index(token : StringView) -> Int32? {
  match token {
    "Jan" | "January" => Some(1)
    "Feb" | "February" => Some(2)
    "Mar" | "March" => Some(3)
    "Apr" | "April" => Some(4)
    "May" => Some(5)
    "Jun" | "June" => Some(6)
    "Jul" | "July" => Some(7)
    "Aug" | "August" => Some(8)
    "Sep" | "September" => Some(9)
    "Oct" | "October" => Some(10)
    "Nov" | "November" => Some(11)
    "Dec" | "December" => Some(12)
    _ => None
  }
}

///|
fn is_month_range(input : StringView) -> Bool {
  match find_char(input, '-') {
    Some(index) =>
      month_index(input[:index]) is Some(_) &&
      month_index(input[index + 1:]) is Some(_)
    None => false
  }
}

///|
fn parse_clock(input : StringView, allow_extended : Bool) -> Time? {
  let colon = find_char(input, ':')
  match colon {
    Some(index) => {
      let hour = parse_number(input[:index])
      let minute = parse_number(input[index + 1:])
      match (hour, minute) {
        (Some(h), Some(m)) if h <= (if allow_extended { 48 } else { 24 }) &&
          m < 60 => Some(Time::new(h, m))
        _ => None
      }
    }
    None => None
  }
}

///|
fn parse_time_selector(input : StringView) -> Array[TimeSpan]? {
  let spans : Array[TimeSpan] = []
  for item in input.split(",") {
    let clock = item.trim()
    if clock == "" {
      continue
    }
    let plus = clock.has_suffix("+")
    let clock = if plus { clock[:clock.length() - 1] } else { clock }
    let dash = find_char(clock, '-')
    match dash {
      Some(index) => {
        let from = parse_clock(clock[:index], false)
        let to = parse_clock(clock[index + 1:], true)
        match (from, to) {
          (Some(start), Some(end)) => spans.push(TimeSpan::new(start, end))
          _ => return None
        }
      }
      None => {
        let from = parse_clock(clock, false)
        match from {
          Some(start) => spans.push(TimeSpan::new(start, Time::new(24, 0)))
          None => return None
        }
      }
    }
  }
  if spans.is_empty() {
    None
  } else {
    Some(spans)
  }
}

///|
fn parse_weekday_selector(input : StringView) -> Array[WeekdayRange]? {
  let ranges : Array[WeekdayRange] = []
  for item in input.split(",") {
    let dash = find_char(item, '-')
    match dash {
      Some(index) => {
        let from = weekday_index(item[:index])
        let to = weekday_index(item[index + 1:])
        match (from, to) {
          (Some(first), Some(last)) =>
            ranges.push(WeekdayRange::new(first, last))
          _ => return None
        }
      }
      None =>
        match weekday_index(item) {
          Some(day) => ranges.push(WeekdayRange::new(day, day))
          None => return None
        }
    }
  }
  if ranges.is_empty() {
    None
  } else {
    Some(ranges)
  }
}

///|
fn parse_monthday_selector(input : StringView) -> Array[MonthdayRange]? {
  let input = if input.has_suffix(":") {
    input[:input.length() - 1]
  } else {
    input
  }
  let output : Array[MonthdayRange] = []
  let tokens = split_strings(input, " ")
  if tokens.length() == 0 {
    return None
  }
  let first_year = parse_number(tokens[0][:])
  if first_year is Some(year) && year > 1900 {
    if tokens.length() == 1 {
      let dash = find_char(tokens[0][:], '-')
      match dash {
        Some(position) =>
          match parse_number(tokens[0][position + 1:]) {
            Some(last_year) => {
              output.push({
                from: { year, month: 1, day: 1, },
                to: { year: last_year, month: 12, day: 0, },
              })
              return Some(output)
            }
            None => return None
          }
        None => {
          output.push({
            from: { year, month: 1, day: 1, },
            to: { year, month: 12, day: 0, },
          })
          return Some(output)
        }
      }
    }
    let month_field = tokens[1][:]
    let month_dash = find_char(month_field, '-')
    match month_dash {
      Some(position) => {
        let from_month = month_index(month_field[:position])
        let end_part = month_field[position + 1:]
        let end_year = parse_number(end_part)
        match (from_month, end_year, month_index(end_part)) {
          (Some(start_month), Some(to_year), _) if tokens.length() > 2 =>
            match month_index(tokens[2][:]) {
              Some(end_month) => {
                output.push({
                  from: { year, month: start_month, day: 1, },
                  to: { year: to_year, month: end_month, day: 0, },
                })
                return Some(output)
              }
              None => return None
            }
          (Some(start_month), _, Some(end_month)) => {
            output.push({
              from: { year, month: start_month, day: 1, },
              to: { year, month: end_month, day: 0, },
            })
            return Some(output)
          }
          (Some(start_month), _, _) => {
            output.push({
              from: { year, month: start_month, day: 1, },
              to: {
                year,
                month: start_month,
                day: days_in_month(year, start_month),
              },
            })
            return Some(output)
          }
          _ => return None
        }
      }
      None =>
        match month_index(month_field) {
          Some(start_month) if tokens.length() > 2 => {
            let day_field = tokens[2][:]
            let dash = find_char(day_field, '-')
            match dash {
              Some(position) => {
                let start_day = parse_number(day_field[:position])
                let end_month = month_index(day_field[position + 1:])
                match (start_day, end_month) {
                  (Some(from_day), Some(to_month)) if tokens.length() > 3 =>
                    match parse_number(tokens[3][:]) {
                      Some(to_day) => {
                        output.push({
                          from: { year, month: start_month, day: from_day, },
                          to: { year, month: to_month, day: to_day, },
                        })
                        return Some(output)
                      }
                      None => return None
                    }
                  _ => return None
                }
              }
              None =>
                match parse_number(day_field) {
                  Some(day) => {
                    output.push({
                      from: { year, month: start_month, day, },
                      to: { year, month: start_month, day, },
                    })
                    return Some(output)
                  }
                  None => return None
                }
            }
          }
          Some(start_month) => {
            output.push({
              from: { year, month: start_month, day: 1, },
              to: { year, month: start_month, day: 0, },
            })
            return Some(output)
          }
          None => return None
        }
    }
  }
  match month_index(tokens[0][:]) {
    Some(start_month) if tokens.length() == 1 => {
      output.push({
        from: { year: 0, month: start_month, day: 1, },
        to: { year: 0, month: start_month, day: 0, },
      })
      return Some(output)
    }
    Some(start_month) if tokens.length() >= 2 => {
      let day_field = tokens[1][:]
      let dash = find_char(day_field, '-')
      match dash {
        Some(position) => {
          let start_day = parse_number(day_field[:position])
          let right = day_field[position + 1:]
          let to_month = month_index(right)
          match (start_day, to_month) {
            (Some(from_day), Some(end_month)) if tokens.length() >= 3 =>
              match parse_number(tokens[2][:]) {
                Some(to_day) => {
                  output.push({
                    from: { year: 0, month: start_month, day: from_day, },
                    to: { year: 0, month: end_month, day: to_day, },
                  })
                  return Some(output)
                }
                None => return None
              }
            (Some(from_day), _) =>
              match parse_number(right) {
                Some(to_day) => {
                  output.push({
                    from: { year: 0, month: start_month, day: from_day, },
                    to: { year: 0, month: start_month, day: to_day, },
                  })
                  return Some(output)
                }
                None => return None
              }
            _ => return None
          }
        }
        None =>
          match parse_number(day_field) {
            Some(day) => {
              output.push({
                from: { year: 0, month: start_month, day, },
                to: { year: 0, month: start_month, day, },
              })
              return Some(output)
            }
            None => return None
          }
      }
    }
    _ => ()
  }
  let first_dash = find_char(tokens[0][:], '-')
  match first_dash {
    Some(position) => {
      let from_year = parse_number(tokens[0][:position])
      let to_year = parse_number(tokens[0][position + 1:])
      match (from_year, to_year) {
        (Some(first), Some(last)) if first > 1900 && last > 1900 => {
          output.push({
            from: { year: first, month: 1, day: 1, },
            to: { year: last, month: 12, day: 0, },
          })
          return Some(output)
        }
        _ => ()
      }
    }
    None =>
      match parse_number(tokens[0][:]) {
        Some(day) if day > 0 && day <= 31 => {
          output.push({
            from: { year: 0, month: 0, day, },
            to: { year: 0, month: 0, day, },
          })
          return Some(output)
        }
        _ => ()
      }
  }
  let mut year = 0
  let mut month = 0
  let mut day = 0
  let mut index = 0
  if tokens.length() > 1 {
    match parse_number(tokens[0]) {
      Some(value) if value > 1900 => {
        year = value
        index = 1
      }
      _ => ()
    }
  }
  match month_index(tokens[index]) {
    Some(value) => {
      month = value
      index += 1
      if index < tokens.length() {
        let day_token = tokens[index]
        let range_dash = find_char(day_token[:], '-')
        match range_dash {
          Some(pos) => {
            let first = parse_number(day_token[:pos])
            let last = parse_number(day_token[pos + 1:])
            match (first, last) {
              (Some(a), Some(b)) => {
                output.push({
                  from: { year, month, day: a, },
                  to: { year, month, day: b, },
                })
                return Some(output)
              }
              _ => return None
            }
          }
          None =>
            match parse_number(day_token) {
              Some(value) => day = value
              None => return None
            }
        }
      }
      let tail = if index + 1 < tokens.length() {
        tokens[index + 1]
      } else {
        ""
      }
      if tail == "" {
        output.push({ from: { year, month, day, }, to: { year, month, day, }, })
        return Some(output)
      }
      let tail_dash = find_char(tail[:], '-')
      match tail_dash {
        Some(pos) => {
          let from_day = if day == 0 { 1 } else { day }
          match parse_number(tail[pos + 1:]) {
            Some(to_day) =>
              output.push({
                from: { year, month, day: from_day, },
                to: { year, month, day: to_day, },
              })
            None => return None
          }
        }
        None =>
          match month_index(tail) {
            Some(to_month) =>
              output.push({
                from: { year, month, day: if day == 0 { 1 } else { day }, },
                to: { year, month: to_month, day: 0, },
              })
            None => return None
          }
      }
      Some(output)
    }
    None =>
      match parse_number(tokens[index]) {
        Some(first_year) if first_year > 1900 => {
          let end = if index + 1 < tokens.length() {
            tokens[index + 1]
          } else {
            ""
          }
          let last_year = if end.has_prefix("-") {
            parse_number(end[1:]).unwrap_or(first_year)
          } else {
            first_year
          }
          output.push({
            from: { year: first_year, month: 1, day: 1, },
            to: { year: last_year, month: 12, day: 0, },
          })
          Some(output)
        }
        _ => None
      }
  }
}

///|
fn parse_rule(input : StringView) -> OpeningHours? {
  let rule = input.trim()
  if rule == "" {
    return None
  }
  if rule.has_prefix("\"") && rule.has_suffix("\"") {
    return Some({ times: [], weekdays: [], monthdays: [], modifier: Open, })
  }
  if rule == "24/7" {
    return Some({ times: [], weekdays: [], monthdays: [], modifier: Is24_7, })
  }
  let fields = split_strings(rule, " ")
  let times : Array[TimeSpan] = []
  let weekdays : Array[WeekdayRange] = []
  let monthdays : Array[MonthdayRange] = []
  let mut modifier = Open
  for field in fields {
    match parse_time_selector(field) {
      Some(parsed) =>
        for span in parsed {
          times.push(span)
        }
      None =>
        match parse_weekday_selector(field) {
          Some(parsed) =>
            for range in parsed {
              weekdays.push(range)
            }
          None => ()
        }
    }
  }
  let first_prefix = match parse_number(fields[0][:]) {
    Some(year) if year > 1900 && fields.length() > 1 => 2
    _ => 1
  }
  for prefix in first_prefix..<=fields.length() {
    match parse_monthday_selector(fields[:prefix].join(" ")) {
      Some(parsed) => {
        monthdays.clear()
        for range in parsed {
          monthdays.push(range)
        }
      }
      None => ()
    }
  }
  let has_solar_event = rule.contains("sunrise") ||
    rule.contains("sunset") ||
    rule.contains("dawn") ||
    rule.contains("dusk")
  if fields.any(fn(field) { field.contains(":") }) &&
    times.is_empty() &&
    !has_solar_event {
    return None
  }
  if fields.any(fn(field) {
      field.contains(".") ||
      (field.contains("/") && field != "24/7" && !rule.contains("week")) ||
      field == "-" ||
      field == "/" ||
      (
        field.has_suffix(":") &&
        parse_number(field[:field.length() - 1]) is None &&
        weekday_index(field[:field.length() - 1]) is None &&
        month_index(field[:field.length() - 1]) is None &&
        !is_month_range(field[:field.length() - 1])
      ) ||
      (
        field.has_suffix(",") &&
        parse_weekday_selector(field[:field.length() - 1]) is Some(_)
      ) ||
      (
        field.has_suffix(":") &&
        weekday_index(field[:field.length() - 1]) is Some(_)
      ) ||
      (
        field.contains("-") &&
        field.contains("/") &&
        !rule.contains("week") &&
        parse_time_selector(field) is None
      ) ||
      (
        find_char(field[:], '-') is Some(dash) &&
        parse_number(field[:dash]) is Some(left) &&
        parse_number(field[dash + 1:]) is Some(right) &&
        (left > 31 || right > 31) &&
        !(left > 1900 && right > 1900) &&
        !field.contains(":")
      )
    }) {
    return None
  }
  if fields.any(fn(field) { field == "off" }) {
    modifier = Off
  }
  if fields.any(fn(field) { field == "closed" }) {
    modifier = Closed
  }
  if fields.any(fn(field) { field == "open" }) {
    modifier = Open
  }
  if times.is_empty() && weekdays.is_empty() && monthdays.is_empty() {
    let has_supported_extension = rule.contains("easter") ||
      rule.contains("week") ||
      rule.contains("PH") ||
      rule.contains("SH") ||
      rule.contains("[") ||
      has_solar_event
    if has_supported_extension {
      return Some({ times, weekdays, monthdays, modifier, })
    }
    return None
  }
  Some({ times, weekdays, monthdays, modifier, })
}

///|
pub fn parse_opening_hours(input : String) -> Array[OpeningHours] {
  if input.contains(";00-") {
    return []
  }
  let result : Array[OpeningHours] = []
  let mut start = 0
  let mut quote = false
  for index in 0..<input.length() {
    match input.get_char(index) {
      Some('"') => quote = !quote
      Some(';') if !quote => {
        let part = input[start:index].trim()
        match parse_rule(part) {
          Some(rule) => result.push(rule)
          None => return []
        }
        start = index + 1
      }
      Some(',') if !quote => {
        let previous = input[start:index].trim()
        let rest = input[index + 1:].trim()
        let next_space = find_char(rest, ' ')
        let next_token = match next_space {
          Some(position) => rest[:position]
          None => rest
        }
        if previous.contains(":") &&
          parse_weekday_selector(next_token) is Some(_) {
          match parse_rule(previous) {
            Some(rule) => result.push(rule)
            None => return []
          }
          start = index + 1
        }
      }
      Some('|') if !quote && input.get_char(index + 1) == Some('|') => {
        match parse_rule(input[start:index].trim()) {
          Some(rule) => result.push(rule)
          None => return []
        }
        start = index + 2
      }
      _ => ()
    }
  }
  let part = input[start:].trim()
  match parse_rule(part) {
    Some(rule) => result.push(rule)
    None => if result.is_empty() { return [] }
  }
  result
}
