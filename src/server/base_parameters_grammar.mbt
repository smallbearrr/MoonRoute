// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/base_parameters_grammar.hpp

///|
/// The suffix starts immediately after the decimal point.
pub(all) struct NoTrailingDotPolicy {
  format_suffix : Bytes
}

///|
pub(all) struct JsonPolicy {}

///|
/// The rules advance the byte cursor on a match. A committed failure raises
/// with the cursor at the expected token. Top-level callers check for end of input.
pub fn NoTrailingDotPolicy::parse_dot(
  self : NoTrailingDotPolicy,
  input : BytesView,
  position : Ref[Int32],
) -> Bool {
  parse_dot_for_suffix(input, position, self.format_suffix[:])
}

///|
fn parse_dot_for_suffix(
  input : BytesView,
  position : Ref[Int32],
  format_suffix : BytesView,
) -> Bool {
  let dot = position.val
  if input.get(dot) is Some(b'.') && !input[dot + 1:].has_prefix(format_suffix) {
    position.val += 1
    true
  } else {
    false
  }
}

///|
pub fn JsonPolicy::parse_dot(
  _self : JsonPolicy,
  input : BytesView,
  position : Ref[Int32],
) -> Bool {
  parse_dot_for_suffix(input, position, b"json")
}

///|
pub fn JsonPolicy::parse_exp(
  _self : JsonPolicy,
  _input : BytesView,
  _position : Ref[Int32],
) -> Bool {
  false
}

///|
pub fn[T] JsonPolicy::parse_exp_n(
  _self : JsonPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
pub fn[T] JsonPolicy::parse_nan(
  _self : JsonPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
pub fn[T] JsonPolicy::parse_inf(
  _self : JsonPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
pub fn NoTrailingDotPolicy::parse_exp(
  _self : NoTrailingDotPolicy,
  _input : BytesView,
  _position : Ref[Int32],
) -> Bool {
  false
}

///|
pub fn[T] NoTrailingDotPolicy::parse_exp_n(
  _self : NoTrailingDotPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
pub fn[T] NoTrailingDotPolicy::parse_nan(
  _self : NoTrailingDotPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
pub fn[T] NoTrailingDotPolicy::parse_inf(
  _self : NoTrailingDotPolicy,
  _input : BytesView,
  _position : Ref[Int32],
  _value : Ref[T],
) -> Bool {
  false
}

///|
fn take_byte(input : BytesView, position : Ref[Int32], byte : Byte) -> Bool {
  if input.get(position.val) == Some(byte) {
    position.val += 1
    true
  } else {
    false
  }
}

///|
fn take_literal(
  input : BytesView,
  position : Ref[Int32],
  literal : BytesView,
) -> Bool {
  if input[position.val:].has_prefix(literal) {
    position.val += literal.length()
    true
  } else {
    false
  }
}

///|
fn scan_bytes(
  input : BytesView,
  start : Int32,
  accepts : (Byte) -> Bool,
) -> Int32 {
  let mut end = start
  while end < input.length() && accepts(input[end]) {
    end += 1
  }
  end
}

///|
fn ascii_alphanumeric(byte : Byte) -> Bool {
  is_letter(byte) || is_digit(byte)
}

///|
pub fn json_double(input : BytesView, position : Ref[Int32]) -> Double? {
  let start = position.val
  let cursor = Ref(start)
  if input.get(start) is Some(b'+' | b'-') {
    cursor.val += 1
  }
  let digits_start = cursor.val
  cursor.val = scan_bytes(input, digits_start, is_digit)
  let integral_end = cursor.val
  if parse_dot_for_suffix(input, cursor, b"json") {
    let fractional_start = cursor.val
    cursor.val = scan_bytes(input, fractional_start, is_digit)
    if digits_start == integral_end && fractional_start == cursor.val {
      return None
    }
  } else if digits_start == integral_end {
    return None
  }
  let token = @utf8.decode_lossy(input[start:cursor.val])
  let value = @string.parse_double(token[:]) catch { _ => return None }
  if !value.is_finite() {
    return None
  }
  position.val = cursor.val
  Some(value)
}

///|
pub fn polyline_chars(byte : Byte) -> Bool {
  is_polyline_char(byte) || byte == b'.' || byte == b'-' || byte == b'%'
}

///|
pub fn base64_char(byte : Byte) -> Bool {
  ascii_alphanumeric(byte) || (byte >= b'-' && byte <= b'_') || byte == b'='
}

///|
pub fn unlimited(input : BytesView, position : Ref[Int32]) -> Double? {
  if take_literal(input, position, b"unlimited") {
    Some(@double.infinity)
  } else {
    None
  }
}

///|
fn parse_short(input : BytesView, position : Ref[Int32]) -> Int16? {
  let mut end = position.val
  let negative = input.get(end) is Some(b'-')
  if negative || input.get(end) is Some(b'+') {
    end += 1
  }
  let digits_start = end
  let limit = if negative { 32768 } else { 32767 }
  let mut value = 0
  while end < input.length() && is_digit(input[end]) {
    let digit = input[end].to_int() - b'0'.to_int()
    if value > (limit - digit) / 10 {
      return None
    }
    value = value * 10 + digit
    end += 1
  }
  guard end > digits_start else { return None }
  position.val = end
  Some(Int16::from_int(if negative { -value } else { value }))
}

///|
pub fn bearing_rule(
  input : BytesView,
  position : Ref[Int32],
) -> @geo.Bearing? raise @base.Exception {
  guard parse_short(input, position) is Some(bearing) else { return None }
  guard take_byte(input, position, b',') else {
    raise @base.exception("expected ',' after bearing")
  }
  guard parse_short(input, position) is Some(range) else {
    raise @base.exception("expected bearing range")
  }
  Some({ bearing, range, })
}

///|
pub fn location_rule(
  input : BytesView,
  position : Ref[Int32],
) -> @geo.Coordinate? raise @base.Exception {
  let start = position.val
  guard json_double(input, position) is Some(lon) else { return None }
  guard take_byte(input, position, b',') else {
    raise @base.exception("expected ',' after longitude")
  }
  guard json_double(input, position) is Some(lat) else {
    raise @base.exception("expected latitude")
  }
  let coordinate = @geo.Coordinate::from_unsafe(
    @geo.UnsafeFloatLongitude(lon),
    @geo.UnsafeFloatLatitude(lat),
  ) catch {
    _ => {
      position.val = start
      return None
    }
  }
  Some(coordinate)
}

///|
pub fn polyline_content(input : BytesView, position : Ref[Int32]) -> String? {
  let start = position.val
  let end = scan_bytes(input, start, polyline_chars)
  guard end > start else { return None }
  position.val = end
  Some(@utf8.decode_lossy(input[start:end]))
}

///|
fn parse_polyline(
  input : BytesView,
  position : Ref[Int32],
  prefix : BytesView,
  precision : UInt32,
) -> Array[@geo.Coordinate]? raise @base.Exception {
  guard take_literal(input, position, prefix) else { return None }
  guard polyline_content(input, position) is Some(content) else {
    raise @base.exception("expected polyline content")
  }
  guard take_byte(input, position, b')') else {
    raise @base.exception("expected ')' after polyline")
  }
  Some(@engine_types.decodePolyline(content, precision~))
}

///|
pub fn polyline_rule(
  input : BytesView,
  position : Ref[Int32],
) -> Array[@geo.Coordinate]? raise @base.Exception {
  parse_polyline(input, position, b"polyline(", 100000U)
}

///|
pub fn polyline6_rule(
  input : BytesView,
  position : Ref[Int32],
) -> Array[@geo.Coordinate]? raise @base.Exception {
  parse_polyline(input, position, b"polyline6(", 1000000U)
}

///|
pub fn hint_string(input : BytesView, position : Ref[Int32]) -> String? {
  let start = position.val
  let size = @engine_datafacade.ENCODED_SEGMENT_HINT_SIZE
  guard size <= input.length() - start else { return None }
  let end = start + size
  for i in start..<end {
    if input[i] == b';' || !base64_char(input[i]) {
      return None
    }
  }
  position.val = end
  Some(@utf8.decode_lossy(input[start:end]))
}

///|
pub fn approach_type(
  input : BytesView,
  position : Ref[Int32],
) -> @geo.Approach? {
  if take_literal(input, position, b"unrestricted") {
    Some(UNRESTRICTED)
  } else if take_literal(input, position, b"curb") {
    Some(CURB)
  } else if take_literal(input, position, b"opposite") {
    Some(OPPOSITE)
  } else {
    None
  }
}

///|
pub fn snapping_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.SnappingType? {
  if take_literal(input, position, b"default") {
    Some(Default)
  } else if take_literal(input, position, b"any") {
    Some(Any)
  } else {
    None
  }
}

///|
pub fn format_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.OutputFormatType? {
  if take_literal(input, position, b".json") {
    Some(JSON)
  } else if take_literal(input, position, b".flatbuffers") {
    Some(FLATBUFFERS)
  } else {
    None
  }
}

///|
fn[T] parse_separated(
  input : BytesView,
  position : Ref[Int32],
  separator : Byte,
  values : Array[T],
  parse_value : () -> T? raise?,
) -> Bool raise? {
  guard parse_value() is Some(first) else { return false }
  values.push(first)
  while input.get(position.val) == Some(separator) {
    let delimiter = position.val
    position.val += 1
    match parse_value() {
      Some(value) => values.push(value)
      None => {
        position.val = delimiter
        break
      }
    }
  }
  true
}

///|
pub fn coords_parser(
  input : BytesView,
  position : Ref[Int32],
) -> Array[@geo.Coordinate]? raise @base.Exception {
  let coordinates = []
  if parse_separated(input, position, b';', coordinates, () => {
      location_rule(input, position)
    }) {
    Some(coordinates)
  } else if polyline_rule(input, position) is Some(coords) {
    Some(coords)
  } else {
    polyline6_rule(input, position)
  }
}

///|
pub fn radius_value(input : BytesView, position : Ref[Int32]) -> Double? {
  match json_double(input, position) {
    Some(value) => Some(value)
    None => unlimited(input, position)
  }
}

///|
pub fn query_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard coords_parser(input, position) is Some(coordinates) else {
    return false
  }
  params.coordinates = coordinates
  true
}

///|
pub fn format_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Unit {
  if format_type(input, position) is Some(format) {
    params.format = Some(format)
  }
}

///|
pub fn radiuses_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool {
  guard take_literal(input, position, b"radiuses=") else { return false }
  parse_separated(input, position, b';', params.radiuses, () => {
    Some(radius_value(input, position))
  })
}

///|
fn parse_location_hint(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_datafacade.Hint? raise @base.Exception {
  let segment_hints = []
  while hint_string(input, position) is Some(value) {
    segment_hints.push(@engine_datafacade.SegmentHint::from_base64(value))
  }
  if segment_hints.is_empty() {
    None
  } else {
    Some(@engine_datafacade.Hint::new(segment_hints~))
  }
}

///|
pub fn hints_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"hints=") else { return false }
  parse_separated(input, position, b';', params.hints, () => {
    Some(parse_location_hint(input, position))
  })
}

///|
pub fn bearings_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"bearings=") else { return false }
  parse_separated(input, position, b';', params.bearings, () => {
    Some(bearing_rule(input, position))
  })
}

///|
fn parse_bool(
  input : BytesView,
  position : Ref[Int32],
) -> Bool raise @base.Exception {
  if take_literal(input, position, b"true") {
    true
  } else if take_literal(input, position, b"false") {
    false
  } else {
    raise @base.exception("expected 'true' or 'false'")
  }
}

///|
pub fn generate_hints_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"generate_hints=") else { return false }
  params.generate_hints = parse_bool(input, position)
  true
}

///|
pub fn skip_waypoints_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"skip_waypoints=") else { return false }
  params.skip_waypoints = parse_bool(input, position)
  true
}

///|
pub fn approach_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool {
  guard take_literal(input, position, b"approaches=") else { return false }
  parse_separated(input, position, b';', params.approaches, () => {
    Some(approach_type(input, position))
  })
}

///|
pub fn snapping_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"snapping=") else { return false }
  guard snapping_type(input, position) is Some(snapping) else {
    raise @base.exception("expected snapping type")
  }
  params.snapping = snapping
  true
}

///|
pub fn exclude_item(input : BytesView, position : Ref[Int32]) -> String? {
  let start = position.val
  let end = scan_bytes(input, start, ascii_alphanumeric)
  guard end > start else { return None }
  position.val = end
  Some(@utf8.decode_lossy(input[start:end]))
}

///|
pub fn exclude_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"exclude=") else { return false }
  let exclude = []
  guard parse_separated(input, position, b',', exclude, () => {
    exclude_item(input, position)
  }) else {
    raise @base.exception("expected exclude item")
  }
  params.exclude = exclude
  true
}

///|
pub fn base_options(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
) -> Bool raise @base.Exception {
  radiuses_rule(input, position, params) ||
  hints_rule(input, position, params) ||
  bearings_rule(input, position, params) ||
  generate_hints_rule(input, position, params) ||
  skip_waypoints_rule(input, position, params) ||
  approach_rule(input, position, params) ||
  exclude_rule(input, position, params) ||
  snapping_rule(input, position, params)
}
