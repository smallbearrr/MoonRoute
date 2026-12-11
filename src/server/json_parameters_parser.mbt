// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/json_parameters_parser.hpp, src/server/api/json_parameters_parser.cpp

///|
priv struct RequestJsonReader {
  input : StringView
  mut offset : Int32
}

///|
priv enum RequestJsonState {
  FirstArrayElement
  ArrayElement
  ArraySeparator
  FirstObjectMember
  ObjectMember
  ObjectValue(String)
  ObjectSeparator
}

///|
priv struct RequestJsonFrame {
  value : Json?
  mut state : RequestJsonState
}

///|
fn[T] invalid_request_json(message : String) -> T raise @base.Exception {
  raise @base.exception("invalid JSON: \{message}")
}

///|
fn RequestJsonReader::peek(self : RequestJsonReader) -> UInt16 {
  self.input.get(self.offset).unwrap_or(0)
}

///|
fn RequestJsonReader::take(self : RequestJsonReader, code : UInt16) -> Bool {
  if self.peek() == code {
    self.offset += 1
    true
  } else {
    false
  }
}

///|
fn RequestJsonReader::skip_whitespace(self : RequestJsonReader) -> Unit {
  while self.peek() is (' ' | '\t' | '\r' | '\n') {
    self.offset += 1
  }
}

///|
fn RequestJsonReader::read_hex_escape(
  self : RequestJsonReader,
) -> Int32 raise @base.Exception {
  let mut value = 0
  for _ in 0..<4 {
    let code = self.peek().to_int()
    let digit = match code {
      '0'..<='9' => code - '0'
      'a'..<='f' => code - 'a' + 10
      'A'..<='F' => code - 'A' + 10
      _ =>
        return invalid_request_json(
          "Incorrect hex digit after \\u escape in string.",
        )
    }
    self.offset += 1
    value = value * 16 + digit
  }
  value
}

///|
fn RequestJsonReader::read_string(
  self : RequestJsonReader,
) -> String raise @base.Exception {
  self.offset += 1
  let mut start = self.offset
  let output = StringBuilder()
  for ;; {
    match self.peek() {
      '"' => {
        output.write_view(self.input[start:self.offset])
        self.offset += 1
        return output.to_string()
      }
      '\\' => {
        output.write_view(self.input[start:self.offset])
        self.offset += 1
        let escape = self.peek().to_int()
        self.offset += 1
        let code = match escape {
          '"' | '\\' | '/' => escape
          'b' => 8
          'f' => 12
          'n' => 10
          'r' => 13
          't' => 9
          'u' => {
            let code = self.read_hex_escape()
            if code >= 0xd800 && code <= 0xdbff {
              guard self.take('\\') && self.take('u') else {
                return invalid_request_json(
                  "The surrogate pair in string is invalid.",
                )
              }
              let low = self.read_hex_escape()
              if low < 0xdc00 || low > 0xdfff {
                return invalid_request_json(
                  "The surrogate pair in string is invalid.",
                )
              }
              0x10000 + ((code - 0xd800) << 10) + low - 0xdc00
            } else {
              code
            }
          }
          _ =>
            return invalid_request_json("Invalid escape character in string.")
        }
        output.write_char(code.unsafe_to_char())
        start = self.offset
      }
      0 =>
        return invalid_request_json(
          "Missing a closing quotation mark in string.",
        )
      1..<=31 =>
        return invalid_request_json("Invalid escape character in string.")
      _ => self.offset += 1
    }
  }
}

///|
fn RequestJsonReader::skip_digits(self : RequestJsonReader) -> Unit {
  while self.peek() is ('0'..<='9') {
    self.offset += 1
  }
}

///|
fn RequestJsonReader::read_number(
  self : RequestJsonReader,
) -> Json raise @base.Exception {
  let start = self.offset
  ignore(self.take('-'))
  if !self.take('0') {
    guard self.peek() is ('1'..<='9') else {
      return invalid_request_json("Invalid value.")
    }
    self.skip_digits()
  }
  if self.take('.') {
    guard self.peek() is ('0'..<='9') else {
      return invalid_request_json("Miss fraction part in number.")
    }
    self.skip_digits()
  }
  if self.take('e') || self.take('E') {
    ignore(self.take('+') || self.take('-'))
    guard self.peek() is ('0'..<='9') else {
      return invalid_request_json("Miss exponent in number.")
    }
    self.skip_digits()
  }
  let token = self.input[start:self.offset]
  let value = @string.parse_double(token) catch {
    _ => return invalid_request_json("Number too big to be stored in double.")
  }
  guard value.is_finite() else {
    return invalid_request_json("Number too big to be stored in double.")
  }
  Json::number(value, repr=token.to_owned())
}

///|
fn RequestJsonReader::read_literal(
  self : RequestJsonReader,
  literal : StringView,
  value : Json,
) -> Json raise @base.Exception {
  guard self.input[self.offset:].has_prefix(literal) else {
    return invalid_request_json("Invalid value.")
  }
  self.offset += literal.length()
  value
}

///|
fn RequestJsonReader::read_value(
  self : RequestJsonReader,
  frames : Array[RequestJsonFrame],
) -> Json? raise @base.Exception {
  match self.peek() {
    '[' => {
      // Only the root, option arrays and coordinate/bearing pairs are inspected.
      // Keep parsing deeper containers without retaining a recursive tree.
      let value = if frames.length() < 3 { Some(Json::array([])) } else { None }
      frames.push({ state: FirstArrayElement, value, })
      self.offset += 1
      None
    }
    '{' => {
      let value = if frames.length() < 3 {
        Some(Json::empty_object())
      } else {
        None
      }
      frames.push({ state: FirstObjectMember, value, })
      self.offset += 1
      None
    }
    '"' => Some(Json::string(self.read_string()))
    't' => Some(self.read_literal("true", Json::boolean(true)))
    'f' => Some(self.read_literal("false", Json::boolean(false)))
    'n' => Some(self.read_literal("null", Json::null()))
    '-' | '0'..<='9' => Some(self.read_number())
    _ => invalid_request_json("Invalid value.")
  }
}

///|
fn RequestJsonFrame::append(self : RequestJsonFrame, value : Json) -> Unit {
  if self.state is ObjectValue(key) {
    // Member lookup uses the first occurrence of a decoded name.
    if self.value is Some(Object(members)) && !members.contains(key) {
      members[key] = value
    }
    self.state = ObjectSeparator
  } else {
    if self.value is Some(Array(elements)) {
      elements.push(value)
    }
    self.state = ArraySeparator
  }
}

///|
fn read_request_json(json_body : String) -> Json raise @base.Exception {
  let reader : RequestJsonReader = { input: json_body[:], offset: 0, }
  let frames : Array[RequestJsonFrame] = []
  reader.skip_whitespace()
  if reader.peek() == 0 {
    return invalid_request_json("The document is empty.")
  }
  let mut completed = reader.read_value(frames)
  while frames.last() is Some(frame) {
    if completed is Some(value) {
      frame.append(value)
      completed = None
      continue
    }
    reader.skip_whitespace()
    match frame.state {
      FirstArrayElement if reader.take(']') => ()
      FirstObjectMember if reader.take('}') => ()
      FirstArrayElement | ArrayElement | ObjectValue(_) => {
        completed = reader.read_value(frames)
        continue
      }
      FirstObjectMember | ObjectMember => {
        guard reader.peek() == '"' else {
          return invalid_request_json("Missing a name for object member.")
        }
        let key = reader.read_string()
        reader.skip_whitespace()
        guard reader.take(':') else {
          return invalid_request_json(
            "Missing a colon after a name of object member.",
          )
        }
        frame.state = ObjectValue(key)
        continue
      }
      ArraySeparator => {
        if reader.take(',') {
          frame.state = ArrayElement
          continue
        }
        guard reader.take(']') else {
          return invalid_request_json(
            "Missing a comma or ']' after an array element.",
          )
        }
      }
      ObjectSeparator => {
        if reader.take(',') {
          frame.state = ObjectMember
          continue
        }
        guard reader.take('}') else {
          return invalid_request_json(
            "Missing a comma or '}' after an object member.",
          )
        }
      }
    }
    ignore(frames.pop())
    completed = Some(frame.value.unwrap_or(Json::null()))
  }
  reader.skip_whitespace()
  guard reader.peek() == 0 else {
    return invalid_request_json(
      "The document root must not be followed by other values.",
    )
  }
  guard completed is Some(document) else {
    return invalid_request_json("Invalid value.")
  }
  document
}

///|
fn[T] parse_json_request(
  json_body : String,
  error : Ref[String],
  parse : (Map[String, Json]) -> T raise @base.Exception,
) -> T? {
  try {
    guard read_request_json(json_body) is Object(members) else {
      raise @base.exception("request body must be a JSON object")
    }
    Some(parse(members))
  } catch {
    @base.Exception(message) => {
      error.val = message
      None
    }
  }
}

///|
fn json_option_bool(value : Json, name : String) -> Bool raise @base.Exception {
  match value {
    True => true
    False => false
    _ => raise @base.exception("\{name} must be a boolean")
  }
}

///|
fn json_option_number(
  value : Json,
  name : String,
) -> Double raise @base.Exception {
  guard value is Number(number, ..) else {
    raise @base.exception("\{name} must be a number")
  }
  number
}

///|
fn json_option_array(
  value : Json,
  message : String,
) -> Array[Json] raise @base.Exception {
  guard value is Array(elements) else { raise @base.exception(message) }
  elements
}

///|
fn[T] json_enum_value(
  value : String,
  rule : (BytesView, Ref[Int32]) -> T?,
  invalid_message : String,
) -> T raise @base.Exception {
  let input = @utf8.encode(value)
  let position = Ref(0)
  guard rule(input[:], position) is Some(parsed) &&
    position.val == input.length() else {
    raise @base.exception(invalid_message)
  }
  parsed
}

///|
fn[T] json_option_enum(
  value : Json,
  name : String,
  rule : (BytesView, Ref[Int32]) -> T?,
) -> T raise @base.Exception {
  guard value is String(text) else {
    raise @base.exception("\{name} must be a string")
  }
  json_enum_value(text, rule, "invalid \{name} value")
}

///|
fn json_integer_token(value : Json) -> String? {
  guard value is Number(_, repr=Some(token)) else { return None }
  guard !token.contains(".") && !token.contains("e") && !token.contains("E") else {
    return None
  }
  Some(token)
}

///|
fn json_int32(value : Json) -> Int32? {
  guard json_integer_token(value) is Some(token) else { return None }
  Some(@string.parse_int(token)) catch {
    _ => None
  }
}

///|
fn json_uint64(value : Json) -> UInt64? {
  guard json_integer_token(value) is Some(token) else { return None }
  if token == "-0" {
    return Some(0UL)
  }
  let input = @utf8.encode(token)
  let position = Ref(0)
  guard size_t_(input[:], position) is Some(number) &&
    position.val == input.length() else {
    return None
  }
  Some(number)
}

///|
fn json_uint32(value : Json) -> UInt32? {
  guard json_uint64(value) is Some(number) && number <= 0xffffffffUL else {
    return None
  }
  Some(number.to_uint())
}

///|
fn json_c_string(value : String) -> StringView {
  match value[:].find_code_unit(0) {
    Some(end) => value[:end]
    None => value[:]
  }
}

///|
fn decode_json_polyline(
  content : StringView,
  precision : UInt32,
) -> Array[@geo.Coordinate] {
  // Polyline deltas are decoded from bytes. Preserve that interpretation for
  // strings containing non-ASCII characters as well.
  let bytes = @utf8.encode(content)
  if bytes.length() == content.length() {
    return @engine_types.decodePolyline(content.to_owned(), precision~)
  }
  let code_units = StringBuilder()
  for byte in bytes {
    code_units.write_char(byte.to_int().unsafe_to_char())
  }
  @engine_types.decodePolyline(code_units.to_string(), precision~)
}

///|
fn parse_json_coordinates(
  value : Json,
) -> Array[@geo.Coordinate] raise @base.Exception {
  if value is String(text) {
    if text[:].strip_prefix("polyline6(") is Some(rest) &&
      rest.strip_suffix(")") is Some(content) {
      return decode_json_polyline(content, 1000000U)
    }
    if text[:].strip_prefix("polyline(") is Some(rest) &&
      rest.strip_suffix(")") is Some(content) {
      return decode_json_polyline(content, 100000U)
    }
    raise @base.exception(
      "coordinates string must be of the form polyline(...) or polyline6(...)",
    )
  }
  let elements = json_option_array(
    value, "coordinates must be an array of [longitude, latitude] pairs",
  )
  let coordinates = Array(capacity=elements.length())
  for element in elements {
    guard element is Array([Number(lon, ..), Number(lat, ..)]) else {
      raise @base.exception(
        "each coordinate must be an array of two numbers [longitude, latitude]",
      )
    }
    let coordinate = @geo.Coordinate::from_unsafe(
      @geo.UnsafeFloatLongitude(lon),
      @geo.UnsafeFloatLatitude(lat),
    ) catch {
      @base.Exception(_) =>
        raise @base.exception("coordinate value out of range")
    }
    coordinates.push(coordinate)
  }
  coordinates
}

///|
fn parse_json_bearing(value : Json) -> @geo.Bearing? raise @base.Exception {
  if value is Null {
    return None
  }
  guard value is Array([bearing, range]) &&
    json_int32(bearing) is Some(bearing) &&
    json_int32(range) is Some(range) else {
    raise @base.exception(
      "each bearing must be null or an array of two integers",
    )
  }
  guard bearing >= -32768 &&
    bearing <= 32767 &&
    range >= -32768 &&
    range <= 32767 else {
    raise @base.exception("each bearing value must fit in a 16-bit integer")
  }
  Some({ bearing: Int16::from_int(bearing), range: Int16::from_int(range), })
}

///|
fn parse_json_base_options(
  members : Map[String, Json],
  params : @engine_api.BaseParameters,
) -> Unit raise @base.Exception {
  guard members.get("coordinates") is Some(value) else {
    raise @base.exception("missing required member: coordinates")
  }
  params.coordinates = parse_json_coordinates(value)
  if members.get("bearings") is Some(value) {
    for bearing in json_option_array(value, "bearings must be an array") {
      params.bearings.push(parse_json_bearing(bearing))
    }
  }
  if members.get("radiuses") is Some(value) {
    for radius in json_option_array(value, "radiuses must be an array") {
      params.radiuses.push(
        match radius {
          Null => None
          Number(number, ..) => Some(number)
          String(text) if json_c_string(text) == "unlimited" =>
            Some(@double.infinity)
          _ =>
            raise @base.exception(
              "each radius must be null, a number or \"unlimited\"",
            )
        },
      )
    }
  }
  if members.get("hints") is Some(value) {
    for hint in json_option_array(value, "hints must be an array") {
      guard hint is (Null | String(_)) else {
        raise @base.exception("each hint must be null or a base64 string")
      }
      // Hints are deprecated, but validation still needs the entry count.
      params.hints.push(None)
    }
  }
  if members.get("approaches") is Some(value) {
    for approach in json_option_array(value, "approaches must be an array") {
      params.approaches.push(
        match approach {
          Null => None
          String(text) =>
            Some(json_enum_value(text, approach_type, "invalid approach value"))
          _ => raise @base.exception("each approach must be null or a string")
        },
      )
    }
  }
  if members.get("exclude") is Some(value) {
    for entry in json_option_array(value, "exclude must be an array of strings") {
      guard entry is String(text) else {
        raise @base.exception("each exclude entry must be a string")
      }
      params.exclude.push(text)
    }
  }
  if members.get("generate_hints") is Some(value) {
    params.generate_hints = json_option_bool(value, "generate_hints")
  }
  if members.get("skip_waypoints") is Some(value) {
    params.skip_waypoints = json_option_bool(value, "skip_waypoints")
  }
  if members.get("snapping") is Some(value) {
    params.snapping = json_option_enum(value, "snapping", snapping_type)
  }
  if members.get("format") is Some(value) {
    guard value is String(text) else {
      raise @base.exception("format must be a string")
    }
    params.format = Some(
      json_enum_value("." + text, format_type, "invalid format value"),
    )
  }
}

///|
/// Parses UInt64 indices and saturates values above Int32's maximum so that
/// parameter validation can reject them as out of range for the coordinates.
fn parse_json_indices(
  value : Json,
  name : String,
) -> Array[Int32] raise @base.Exception {
  let entries = json_option_array(value, "\{name} must be an array of indices")
  let indices = Array(capacity=entries.length())
  for entry in entries {
    guard json_uint64(entry) is Some(index) else {
      raise @base.exception("\{name} entries must be non-negative integers")
    }
    indices.push(if index > 2147483647UL { 2147483647 } else { index.to_int() })
  }
  indices
}

///|
fn[T : BitOr] parse_json_annotations(
  value : Json,
  none : T,
  all : T,
  rule : (BytesView, Ref[Int32]) -> T?,
) -> T raise @base.Exception {
  match value {
    True => all
    False => none
    Array(entries) => {
      let mut mask = none
      for entry in entries {
        guard entry is String(text) else {
          raise @base.exception("annotation entries must be strings")
        }
        mask = mask | json_enum_value(text, rule, "invalid annotation value")
      }
      mask
    }
    _ =>
      raise @base.exception(
        "annotations must be a boolean or an array of strings",
      )
  }
}

///|
fn parse_json_route_options(
  members : Map[String, Json],
  params : @engine_api.RouteParameters,
) -> Unit raise @base.Exception {
  parse_json_base_options(members, params.base)
  if members.get("steps") is Some(value) {
    params.steps = json_option_bool(value, "steps")
  }
  if members.get("alternatives") is Some(value) {
    let count = match value {
      True => 1U
      False => 0U
      _ =>
        match json_uint32(value) {
          Some(count) => count
          None =>
            raise @base.exception(
              "alternatives must be a boolean or a non-negative integer",
            )
        }
    }
    params.number_of_alternatives = count
    params.alternatives = count > 0U
  }
  if members.get("continue_straight") is Some(value) {
    match value {
      True => params.continue_straight = Some(true)
      False => params.continue_straight = Some(false)
      String(text) if json_c_string(text) == "default" => ()
      _ =>
        raise @base.exception(
          "continue_straight must be a boolean or \"default\"",
        )
    }
  }
  if members.get("geometries") is Some(value) {
    params.geometries = json_option_enum(value, "geometries", geometries_type)
  }
  if members.get("overview") is Some(value) {
    params.overview = json_option_enum(value, "overview", overview_type)
  }
  if members.get("annotations") is Some(value) {
    add_annotation(
      params,
      parse_json_annotations(value, None, All, annotations_type),
    )
  }
  if members.get("waypoints") is Some(value) {
    params.waypoints = parse_json_indices(value, "waypoints")
  }
}

///|
/// Parses a route request body as the parseJSONParameters<RouteParameters> specialization.
/// On failure, returns None and writes the diagnostic to error.val.
pub fn parse_json_route_parameters(
  json_body : String,
  error : Ref[String],
) -> @engine_api.RouteParameters? {
  parse_json_request(json_body, error, members => {
    let params = @engine_api.RouteParameters::new()
    parse_json_route_options(members, params)
    params
  })
}

///|
/// Parses a match request body as the parseJSONParameters<MatchParameters> specialization.
/// On failure, returns None and writes the diagnostic to error.val.
pub fn parse_json_match_parameters(
  json_body : String,
  error : Ref[String],
) -> @engine_api.MatchParameters? {
  parse_json_request(json_body, error, members => {
    let params = @engine_api.MatchParameters::new()
    parse_json_route_options(members, params.route)
    if members.get("timestamps") is Some(value) {
      for
        entry in json_option_array(
          value, "timestamps must be an array of integers",
        ) {
        guard json_uint32(entry) is Some(timestamp) else {
          raise @base.exception(
            "timestamps entries must be non-negative integers",
          )
        }
        params.timestamps.push(timestamp)
      }
    }
    if members.get("gaps") is Some(value) {
      params.gaps = json_option_enum(value, "gaps", gaps_type)
    }
    if members.get("tidy") is Some(value) {
      params.tidy = json_option_bool(value, "tidy")
    }
    params
  })
}

///|
/// Parses a table request body as the parseJSONParameters<TableParameters> specialization.
/// On failure, returns None and writes the diagnostic to error.val.
pub fn parse_json_table_parameters(
  json_body : String,
  error : Ref[String],
) -> @engine_api.TableParameters? {
  parse_json_request(json_body, error, members => {
    let params = @engine_api.TableParameters::new()
    parse_json_base_options(members, params.base)
    if members.get("sources") is Some(value) {
      params.sources = parse_json_indices(value, "sources")
    }
    if members.get("destinations") is Some(value) {
      params.destinations = parse_json_indices(value, "destinations")
    }
    if members.get("annotations") is Some(value) {
      params.annotations = parse_json_annotations(
        value,
        None,
        All,
        annotations_sym,
      )
    }
    if members.get("fallback_speed") is Some(value) {
      params.fallback_speed = json_option_number(value, "fallback_speed")
    }
    if members.get("fallback_coordinate") is Some(value) {
      params.fallback_coordinate_type = json_option_enum(
        value, "fallback_coordinate", fallback_coordinate_type,
      )
    }
    if members.get("scale_factor") is Some(value) {
      params.scale_factor = json_option_number(value, "scale_factor")
    }
    params
  })
}

///|
/// Parses a nearest request body as the parseJSONParameters<NearestParameters> specialization.
/// On failure, returns None and writes the diagnostic to error.val.
pub fn parse_json_nearest_parameters(
  json_body : String,
  error : Ref[String],
) -> @engine_api.NearestParameters? {
  parse_json_request(json_body, error, members => {
    let params = @engine_api.NearestParameters::new()
    parse_json_base_options(members, params.base)
    if members.get("number") is Some(value) {
      guard json_uint32(value) is Some(number) else {
        raise @base.exception("number must be a non-negative integer")
      }
      params.number_of_results = number
    }
    params
  })
}
