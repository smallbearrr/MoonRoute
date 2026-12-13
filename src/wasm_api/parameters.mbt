// Ported from osrm-backend v26.11.0 (BSD-2-Clause): docs/http.md, docs/nodejs/api.md

///|
fn read_json(input : String) -> Json raise @base.Exception {
  if input[:].trim().is_empty() {
    raise @base.exception("invalid JSON: The document is empty.")
  }
  @core_json.parse(input[:], preserve_number_repr=true) catch {
    error => raise @base.exception("invalid JSON: " + error.to_string())
  }
}

///|
fn request_object(input : String) -> Map[String, Json] raise @base.Exception {
  guard read_json(input) is Object(members) else {
    raise @base.exception("request body must be a JSON object")
  }
  members
}

///|
fn as_bool(value : Json, name : String) -> Bool raise @base.Exception {
  match value {
    True => true
    False => false
    _ => raise @base.exception(name + " must be a boolean")
  }
}

///|
fn as_number(value : Json, name : String) -> Double raise @base.Exception {
  guard value is Number(number, ..) && number.is_finite() else {
    raise @base.exception(name + " must be a number")
  }
  number
}

///|
fn as_array(
  value : Json,
  message : String,
) -> Array[Json] raise @base.Exception {
  guard value is Array(array) else { raise @base.exception(message) }
  array
}

///|
fn[T] enum_option(
  value : Json,
  name : String,
  choices : ArrayView[(String, T)],
) -> T raise @base.Exception {
  guard value is String(text) else {
    raise @base.exception(name + " must be a string")
  }
  for choice in choices {
    if text == choice.0 {
      return choice.1
    }
  }
  raise @base.exception("invalid " + name + " value")
}

///|
fn unsigned(value : Json) -> UInt64? {
  guard value is Number(_, repr=Some(text)) else { return None }
  if text == "-0" {
    return Some(0UL)
  }
  Some(@string.parse_uint64(text[:])) catch {
    _ => None
  }
}

///|
fn unsigned32(value : Json) -> UInt32? {
  guard unsigned(value) is Some(number) && number <= 0xffffffffUL else {
    return None
  }
  Some(number.to_uint())
}

///|
fn signed(value : Json) -> Int32? {
  guard value is Number(_, repr=Some(text)) else { return None }
  Some(@string.parse_int(text[:])) catch {
    _ => None
  }
}

///|
fn coordinates(value : Json) -> Array[@geo.Coordinate] raise @base.Exception {
  if value is String(text) {
    if text[:].strip_prefix("polyline6(") is Some(rest) &&
      rest.strip_suffix(")") is Some(encoded) {
      return @engine_types.decodePolyline(
        encoded.to_owned(),
        precision=1000000U,
      )
    }
    if text[:].strip_prefix("polyline(") is Some(rest) &&
      rest.strip_suffix(")") is Some(encoded) {
      return @engine_types.decodePolyline(encoded.to_owned())
    }
    raise @base.exception(
      "coordinates string must be of the form polyline(...) or polyline6(...)",
    )
  }
  let pairs = as_array(
    value, "coordinates must be an array of [longitude, latitude] pairs",
  )
  pairs.map(pair => {
    guard pair is Array([Number(lon, ..), Number(lat, ..)]) else {
      raise @base.exception(
        "each coordinate must be an array of two numbers [longitude, latitude]",
      )
    }
    guard lon.is_finite() && lat.is_finite() else {
      raise @base.exception("coordinate value out of range")
    }
    @geo.Coordinate::from_unsafe(
      @geo.UnsafeFloatLongitude(lon),
      @geo.UnsafeFloatLatitude(lat),
    ) catch {
      _ => raise @base.exception("coordinate value out of range")
    }
  })
}

///|
fn bearing(value : Json) -> @geo.Bearing? raise @base.Exception {
  if value is Null {
    return None
  }
  guard value is Array([direction, range]) &&
    signed(direction) is Some(direction) &&
    signed(range) is Some(range) else {
    raise @base.exception(
      "each bearing must be null or an array of two integers",
    )
  }
  guard direction >= -32768 &&
    direction <= 32767 &&
    range >= -32768 &&
    range <= 32767 else {
    raise @base.exception("each bearing value must fit in a 16-bit integer")
  }
  Some({ bearing: Int16::from_int(direction), range: Int16::from_int(range), })
}

///|
fn base_options(
  options : Map[String, Json],
  params : @engine_api.BaseParameters,
  decode_hints~ : Bool = false,
) -> Unit raise @base.Exception {
  guard options.get("coordinates") is Some(value) else {
    raise @base.exception("missing required member: coordinates")
  }
  params.coordinates = coordinates(value)
  if options.get("bearings") is Some(value) {
    params.bearings = as_array(value, "bearings must be an array").map(bearing)
  }
  if options.get("radiuses") is Some(value) {
    params.radiuses = as_array(value, "radiuses must be an array").map(entry => {
      match entry {
        Null => None
        Number(number, ..) if number.is_finite() => Some(number)
        String("unlimited") => Some(@double.infinity)
        _ =>
          raise @base.exception(
            "each radius must be null, a number or \"unlimited\"",
          )
      }
    })
  }
  if options.get("hints") is Some(value) {
    params.hints = as_array(value, "hints must be an array").map(entry => {
      match entry {
        Null => None
        String(hint) if decode_hints => {
          guard !hint.is_empty() else {
            raise @base.exception("Hint cannot be an empty string")
          }
          Some(@engine_datafacade.Hint::from_base64(hint))
        }
        // The JSON services keep the slots for coordinate count validation.
        String(_) => None
        _ => raise @base.exception("each hint must be null or a base64 string")
      }
    })
  }
  if options.get("approaches") is Some(value) {
    params.approaches = as_array(value, "approaches must be an array").map(entry => {
      match entry {
        Null => None
        String("curb") => Some(@geo.CURB)
        String("opposite") => Some(@geo.OPPOSITE)
        String("unrestricted") => Some(@geo.UNRESTRICTED)
        String(_) => raise @base.exception("invalid approach value")
        _ => raise @base.exception("each approach must be null or a string")
      }
    })
  }
  if options.get("exclude") is Some(value) {
    params.exclude = as_array(value, "exclude must be an array of strings").map(entry => {
        guard entry is String(text) else {
          raise @base.exception("each exclude entry must be a string")
        }
        text
      },
    )
  }
  if options.get("generate_hints") is Some(value) {
    params.generate_hints = as_bool(value, "generate_hints")
  }
  if options.get("skip_waypoints") is Some(value) {
    params.skip_waypoints = as_bool(value, "skip_waypoints")
  }
  if options.get("snapping") is Some(value) {
    params.snapping = enum_option(value, "snapping", [
      ("default", Default),
      ("any", Any),
    ])
  }
  if options.get("format") is Some(value) {
    params.format = Some(
      enum_option(value, "format", [
        ("json", JSON),
        ("flatbuffers", FLATBUFFERS),
      ]),
    )
  }
}

///|
fn indices(value : Json, name : String) -> Array[Int32] raise @base.Exception {
  as_array(value, name + " must be an array of indices").map(entry => {
    guard unsigned(entry) is Some(index) else {
      raise @base.exception(name + " entries must be non-negative integers")
    }
    index.min(2147483647UL).to_int()
  })
}

///|
fn[T : BitOr] annotations(
  value : Json,
  none : T,
  all : T,
  choices : ArrayView[(String, T)],
) -> T raise @base.Exception {
  match value {
    True => all
    False => none
    Array(entries) => {
      let mut mask = none
      for entry in entries {
        guard entry is String(_) else {
          raise @base.exception("annotation entries must be strings")
        }
        mask = mask | enum_option(entry, "annotation", choices)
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
fn route_options(
  options : Map[String, Json],
  params : @engine_api.RouteParameters,
  decode_hints~ : Bool = false,
) -> Unit raise @base.Exception {
  base_options(options, params.base, decode_hints~)
  if options.get("steps") is Some(value) {
    params.steps = as_bool(value, "steps")
  }
  if options.get("alternatives") is Some(value) {
    let count = match value {
      True => 1U
      False => 0U
      _ => {
        guard unsigned32(value) is Some(number) else {
          raise @base.exception(
            "alternatives must be a boolean or a non-negative integer",
          )
        }
        number
      }
    }
    params.alternatives = count > 0U
    params.number_of_alternatives = count
  }
  if options.get("continue_straight") is Some(value) {
    params.continue_straight = match value {
      True => Some(true)
      False => Some(false)
      Null | String("default") => None
      _ =>
        raise @base.exception(
          "continue_straight must be a boolean or \"default\"",
        )
    }
  }
  if options.get("geometries") is Some(value) {
    params.geometries = enum_option(value, "geometries", [
      ("polyline", Polyline),
      ("polyline6", Polyline6),
      ("geojson", GeoJSON),
    ])
  }
  if options.get("overview") is Some(value) {
    params.overview = if value is False {
      @engine_api.OverviewType::False
    } else {
      enum_option(value, "overview", [
        ("simplified", Simplified),
        ("full", Full),
        ("false", False),
        ("by_legs", ByLegs),
      ])
    }
  }
  if options.get("annotations") is Some(value) {
    params.annotations_type = annotations(
      value,
      @engine_api.RouteAnnotationsType::None,
      All,
      [
        ("duration", Duration),
        ("nodes", Nodes),
        ("distance", Distance),
        ("weight", Weight),
        ("datasources", Datasources),
        ("speed", Speed),
      ],
    )
    params.annotations = params.annotations_type !=
      @engine_api.RouteAnnotationsType::None
  }
  if options.get("waypoints") is Some(value) {
    params.waypoints = indices(value, "waypoints")
  }
}

///|
fn table_options(
  options : Map[String, Json],
) -> @engine_api.TableParameters raise @base.Exception {
  let params = @engine_api.TableParameters::new()
  base_options(options, params.base)
  if options.get("sources") is Some(value) {
    params.sources = indices(value, "sources")
  }
  if options.get("destinations") is Some(value) {
    params.destinations = indices(value, "destinations")
  }
  if options.get("annotations") is Some(value) {
    params.annotations = annotations(
      value,
      @engine_api.TableAnnotationsType::None,
      All,
      [("duration", Duration), ("distance", Distance)],
    )
  }
  if options.get("fallback_speed") is Some(value) {
    params.fallback_speed = as_number(value, "fallback_speed")
  }
  if options.get("fallback_coordinate") is Some(value) {
    params.fallback_coordinate_type = enum_option(
      value,
      "fallback_coordinate",
      [("input", Input), ("snapped", Snapped)],
    )
  }
  if options.get("scale_factor") is Some(value) {
    params.scale_factor = as_number(value, "scale_factor")
  }
  params
}

///|
fn nearest_options(
  options : Map[String, Json],
) -> @engine_api.NearestParameters raise @base.Exception {
  let params = @engine_api.NearestParameters::new()
  base_options(options, params.base)
  if options.get("number") is Some(value) {
    guard unsigned32(value) is Some(number) else {
      raise @base.exception("number must be a non-negative integer")
    }
    params.number_of_results = number
  }
  params
}

///|
fn match_options(
  options : Map[String, Json],
) -> @engine_api.MatchParameters raise @base.Exception {
  let params = @engine_api.MatchParameters::new()
  route_options(options, params.route)
  if options.get("timestamps") is Some(value) {
    params.timestamps = as_array(
      value, "timestamps must be an array of integers",
    ).map(entry => {
      guard unsigned32(entry) is Some(timestamp) else {
        raise @base.exception(
          "timestamps entries must be non-negative integers",
        )
      }
      timestamp
    })
  }
  if options.get("gaps") is Some(value) {
    params.gaps = enum_option(value, "gaps", [
      ("split", Split),
      ("ignore", Ignore),
    ])
  }
  if options.get("tidy") is Some(value) {
    params.tidy = as_bool(value, "tidy")
  }
  params
}

///|
fn trip_options(
  options : Map[String, Json],
) -> @engine_api.TripParameters raise @base.Exception {
  let params = @engine_api.TripParameters::new()
  route_options(options, params.route, decode_hints=true)
  if options.get("roundtrip") is Some(value) {
    params.roundtrip = as_bool(value, "roundtrip")
  }
  if options.get("source") is Some(value) {
    params.source = enum_option(value, "source", [
      ("any", Any),
      ("first", First),
    ])
  }
  if options.get("destination") is Some(value) {
    params.destination = enum_option(value, "destination", [
      ("any", Any),
      ("last", Last),
    ])
  }
  params
}
