// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/csv_source.hpp, src/updater/csv_source.cpp

///|
pub fn read_segment_values(paths : Array[String]) -> SegmentLookupTable raise {
  let parser : CSVFilesParser[Segment, SpeedSource] = CSVFilesParser::new(
    1, parse_csv_segment_key, parse_csv_speed_source,
  )
  let result = parser.parse_files(paths)
  for (key, _) in result.lookup {
    if key.from == key.to {
      @base.Log::new(@base.LogWarning)
      .write("Empty segment in CSV with node " + key.from.to_string())
      .flush()
      break
    }
  }
  result
}

///|
pub fn read_turn_values(paths : Array[String]) -> TurnLookupTable raise {
  let parser : CSVFilesParser[Turn, PenaltySource] = CSVFilesParser::new(
    1, parse_csv_turn_key, parse_csv_penalty_source,
  )
  parser.parse_files(paths)
}

///|
fn parse_csv_segment_key(
  bytes : Bytes,
  cursor : Iterator,
) -> (Segment, Iterator)? {
  match parse_csv_uint64(bytes, cursor) {
    Some((from, comma)) => {
      if comma >= bytes.length() || bytes[comma] != b',' {
        return None
      }
      match parse_csv_uint64(bytes, comma + 1) {
        Some((to, end)) => Some((Segment::new(from, to), end))
        None => None
      }
    }
    None => None
  }
}

///|
fn parse_csv_turn_key(bytes : Bytes, cursor : Iterator) -> (Turn, Iterator)? {
  match parse_csv_uint64(bytes, cursor) {
    Some((from, first_comma)) => {
      if first_comma >= bytes.length() || bytes[first_comma] != b',' {
        return None
      }
      match parse_csv_uint64(bytes, first_comma + 1) {
        Some((via, second_comma)) => {
          if second_comma >= bytes.length() || bytes[second_comma] != b',' {
            return None
          }
          match parse_csv_uint64(bytes, second_comma + 1) {
            Some((to, end)) => Some((Turn::new(from, via, to), end))
            None => None
          }
        }
        None => None
      }
    }
    None => None
  }
}

///|
fn parse_csv_speed_source(
  bytes : Bytes,
  cursor : Iterator,
) -> (SpeedSource, Iterator)? {
  match parse_csv_real(bytes, cursor, false) {
    Some((speed, speed_end)) => {
      let source = SpeedSource::default()
      if speed_end < bytes.length() && bytes[speed_end] == b',' {
        match parse_csv_real(bytes, speed_end + 1, true) {
          Some((rate, rate_end)) =>
            Some(({ ..source, speed, rate: Some(rate), }, rate_end))
          None => {
            let missing_rate = 0.0 / 0.0
            Some(
              ({ ..source, speed, rate: Some(missing_rate), }, speed_end + 1),
            )
          }
        }
      } else {
        Some(({ ..source, speed, }, speed_end))
      }
    }
    None => None
  }
}

///|
fn parse_csv_penalty_source(
  bytes : Bytes,
  cursor : Iterator,
) -> (PenaltySource, Iterator)? {
  match parse_csv_real(bytes, cursor, true) {
    Some((duration, duration_end)) => {
      let source = PenaltySource::default()
      if duration_end < bytes.length() && bytes[duration_end] == b',' {
        match parse_csv_real(bytes, duration_end + 1, true) {
          Some((weight, weight_end)) =>
            Some(({ ..source, duration, weight, }, weight_end))
          None => Some(({ ..source, duration, }, duration_end))
        }
      } else {
        Some(({ ..source, duration, }, duration_end))
      }
    }
    None => None
  }
}

///|
fn parse_csv_uint64(bytes : Bytes, cursor : Iterator) -> (UInt64, Iterator)? {
  let mut position = cursor
  let mut value = 0UL
  while position < bytes.length() &&
        bytes[position] >= b'0' &&
        bytes[position] <= b'9' {
    let digit = (bytes[position] - b'0').to_uint64()
    if value > (0xFFFFFFFFFFFFFFFFUL - digit) / 10UL {
      return None
    }
    value = value * 10UL + digit
    position = position + 1
  }
  if position == cursor {
    None
  } else {
    Some((value, position))
  }
}

///|
fn parse_csv_real(
  bytes : Bytes,
  cursor : Iterator,
  allow_sign : Bool,
) -> (Double, Iterator)? {
  let mut position = cursor
  if allow_sign &&
    position < bytes.length() &&
    (bytes[position] == b'+' || bytes[position] == b'-') {
    position = position + 1
  }
  let mut digits = 0
  while position < bytes.length() &&
        bytes[position] >= b'0' &&
        bytes[position] <= b'9' {
    digits = digits + 1
    position = position + 1
  }
  if position < bytes.length() && bytes[position] == b'.' {
    position = position + 1
    while position < bytes.length() &&
          bytes[position] >= b'0' &&
          bytes[position] <= b'9' {
      digits = digits + 1
      position = position + 1
    }
  }
  if digits == 0 {
    parse_csv_special_real(bytes, cursor, position, allow_sign)
  } else {
    if position < bytes.length() &&
      (bytes[position] == b'e' || bytes[position] == b'E') {
      let mut exponent = position + 1
      if exponent < bytes.length() &&
        (bytes[exponent] == b'+' || bytes[exponent] == b'-') {
        exponent = exponent + 1
      }
      let exponent_digits = exponent
      while exponent < bytes.length() &&
            bytes[exponent] >= b'0' &&
            bytes[exponent] <= b'9' {
        exponent = exponent + 1
      }
      if exponent > exponent_digits {
        position = exponent
      }
    }
    parse_csv_real_token(bytes, cursor, position)
  }
}

///|
fn parse_csv_special_real(
  bytes : Bytes,
  cursor : Iterator,
  position : Iterator,
  allow_sign : Bool,
) -> (Double, Iterator)? {
  let mut end = position
  while end < bytes.length() &&
        (
          (bytes[end] >= b'a' && bytes[end] <= b'z') ||
          (bytes[end] >= b'A' && bytes[end] <= b'Z')
        ) {
    end = end + 1
  }
  let signed_start = if allow_sign { cursor } else { position }
  if end == position || end == signed_start {
    return None
  }
  parse_csv_real_token(bytes, signed_start, end)
}

///|
fn parse_csv_real_token(
  bytes : Bytes,
  token_start : Iterator,
  token_end : Iterator,
) -> (Double, Iterator)? {
  let token = @utf8.decode_lossy(
    Bytes::from_array(bytes[token_start:token_end].to_array()),
  )
  let value = @string.parse_double(token) catch { _ => return None }
  Some((value, token_end))
}
