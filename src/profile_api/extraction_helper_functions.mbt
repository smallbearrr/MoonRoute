// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_helper_functions.hpp

///|
priv struct ParsedNumber {
  value : UInt32
  next : Int32
}

///|
fn parse_number(
  input : String,
  start : Int32,
  minimum_digits : Int32,
  maximum_digits : Int32,
) -> ParsedNumber? {
  let mut position = start
  let mut value = 0U
  while position - start < maximum_digits {
    guard input.get_char(position) is Some(character) &&
      character >= '0' &&
      character <= '9' else {
      break
    }
    let digit = character.to_uint() - '0'.to_uint()
    guard value <= (@uint.MAX_VALUE - digit) / 10U else { return None }
    value = value * 10U + digit
    position += 1
  }
  if position - start >= minimum_digits {
    Some({ value, next: position, })
  } else {
    None
  }
}

///|
fn parse_osm_time(input : String) -> UInt32? {
  let end = input.length()
  guard parse_number(input, 0, 1, 2) is Some(first) else { return None }
  if first.next == end {
    return Some(first.value * 60U)
  }
  guard input.get_char(first.next) == Some(':') &&
    parse_number(input, first.next + 1, 1, 2) is Some(second) else {
    return None
  }
  let seconds = first.value * 3600U + second.value * 60U
  if second.next == end {
    return Some(seconds)
  }
  guard input.get_char(second.next) == Some(':') &&
    parse_number(input, second.next + 1, 1, 2) is Some(third) &&
    third.next == end else {
    return None
  }
  Some(seconds + third.value)
}

///|
fn parse_clock_time(
  input : String,
  start : Int32,
  extended : Bool,
) -> ParsedNumber? {
  let separator_width = if extended { 1 } else { 0 }
  guard input.get_char(start) == Some('T') &&
    parse_number(input, start + 1, 2, 2) is Some(hours) &&
    hours.value < 24U &&
    (!extended || input.get_char(hours.next) == Some(':')) &&
    parse_number(input, hours.next + separator_width, 2, 2) is Some(minutes) &&
    minutes.value < 60U &&
    (!extended || input.get_char(minutes.next) == Some(':')) &&
    parse_number(input, minutes.next + separator_width, 2, 2) is Some(seconds) &&
    seconds.value < 60U else {
    return None
  }
  Some({
    value: hours.value * 3600U + minutes.value * 60U + seconds.value,
    next: seconds.next,
  })
}

///|
fn parse_designator(
  input : String,
  start : Int32,
  uppercase : Char,
  lowercase : Char,
  seconds_per_unit : UInt32,
) -> ParsedNumber? {
  guard parse_number(input, start, 1, input.length() - start) is Some(number) else {
    return None
  }
  let unit = input.get_char(number.next)
  if unit == Some(uppercase) || unit == Some(lowercase) {
    Some({ value: number.value * seconds_per_unit, next: number.next + 1, })
  } else {
    None
  }
}

///|
fn parse_date_time_duration(input : String, start : Int32) -> ParsedNumber {
  let date = parse_designator(input, start, 'D', 'd', 86400U).unwrap_or({
    value: 0U,
    next: start,
  })
  if input.get_char(date.next) != Some('T') {
    return date
  }
  for
    unit in [('H', 'h', 3600U), ('M', 'm', 60U), ('S', 's', 1U)]
    total = date.value, position = date.next + 1 {
    let (uppercase, lowercase, seconds_per_unit) = unit
    match
      parse_designator(input, position, uppercase, lowercase, seconds_per_unit) {
      Some(component) => continue total + component.value, component.next
      None => continue total, position
    }
  } nobreak {
    { value: total, next: position, }
  }
}

///|
fn parse_iso_period(input : String) -> UInt32? {
  if parse_osm_time(input) is Some(seconds) {
    return Some(seconds)
  }
  guard input.get_char(0) == Some('P') else { return None }
  let end = input.length()
  if parse_designator(input, 1, 'W', 'w', 604800U) is Some(week) &&
    week.next == end {
    return Some(week.value)
  }
  // Select the first matching time form before checking for trailing input.
  let duration = match parse_clock_time(input, 1, false) {
    Some(compact_time) => compact_time
    None =>
      match parse_clock_time(input, 1, true) {
        Some(extended_time) => extended_time
        None => parse_date_time_duration(input, 1)
      }
  }
  if duration.next == end {
    Some(duration.value)
  } else {
    None
  }
}

///|
pub fn durationIsValid(value : String) -> Bool {
  parse_iso_period(value) is Some(_)
}

///|
pub fn parseDuration(value : String) -> UInt32 {
  parse_iso_period(value).unwrap_or(@uint.MAX_VALUE)
}

///|
pub fn trimLaneString(
  lane_string : String,
  count_left : Int32,
  count_right : Int32,
) -> String {
  @model.trimLaneString(lane_string, count_left, count_right)
}

///|
pub fn applyAccessTokens(
  lane_string : String,
  access_tokens : String,
) -> String {
  @model.applyAccessTokens(lane_string, access_tokens)
}

///|
fn is_ascii_whitespace(character : Char) -> Bool {
  match character {
    ' ' | '\t' | '\n' | '\r' | '\u{000c}' | '\u{000b}' => true
    _ => false
  }
}

///|
pub fn canonicalizeStringList(strlist : String, delimiter : String) -> String {
  let expanded = if delimiter == "" {
    strlist
  } else {
    strlist.replace_all(old=delimiter, new=delimiter + " ")
  }
  let result = StringBuilder()
  let mut previous_was_space = false
  for character in expanded {
    let is_space = is_ascii_whitespace(character)
    if !is_space || !previous_was_space {
      result.write_char(character)
    }
    previous_was_space = is_space
  }
  result.to_string()
}

///|
fn c_string_prefix(value : String) -> StringView {
  value[:value.find_code_unit(0).unwrap_or(value.length())]
}

///|
pub fn is_true_value(value : String?) -> Bool {
  guard value is Some(text) else { return false }
  match c_string_prefix(text) {
    "yes" | "true" | "1" => true
    _ => false
  }
}

///|
pub fn is_false_value(value : String?) -> Bool {
  guard value is Some(text) else { return false }
  match c_string_prefix(text) {
    "no" | "false" | "0" => true
    _ => false
  }
}
