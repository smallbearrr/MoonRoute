// MoonRoute infrastructure, no OSRM source.

///|
fn response_error(code : String, message : String) -> String {
  Json::object({ "code": Json::string(code), "message": Json::string(message) }).stringify()
}

///|
fn engine_not_open() -> String {
  response_error("NotOpen", "Open a dataset before querying.")
}

///|
fn options_help(
  base : @engine_api.BaseParameters,
  extra~ : ArrayView[(String, Int32)] = [],
  nearest~ : Bool = false,
) -> String {
  let count = base.coordinates.length()
  let lengths = [
    ("hints", base.hints.length()),
    ("bearings", base.bearings.length()),
    ("radiuses", base.radiuses.length()),
  ]
  lengths.append(extra)
  // Keep the parameter priority used by the nearest service.
  if nearest {
    lengths.rev_in_place()
  }
  for entry in lengths {
    let (name, size) = entry
    if size > 0 && size != count {
      return "Number of elements in \{name} size \{size} does not match coordinate size \{count}"
    }
  }
  if !nearest && count < 2 {
    "Number of coordinates needs to be at least two."
  } else {
    ""
  }
}

///|
fn route_help(base : @engine_api.BaseParameters) -> String {
  options_help(base, extra=[("approaches", base.approaches.length())])
}

///|
fn table_help(params : @engine_api.TableParameters) -> String {
  if params.scale_factor <= 0.0 {
    "scale_factor must be > 0"
  } else if params.fallback_speed <= 0.0 {
    "fallback_speed must be > 0"
  } else {
    route_help(params.base)
  }
}

///|
fn[T] run_query(
  input : String,
  parse : (Map[String, Json]) -> T raise @base.Exception,
  validate : (T) -> String?,
  base_of : (T) -> @engine_api.BaseParameters,
  coordinate_error : (String, String),
  query : (@routing_api.OSRM, T) -> (@base.Status, @json.Object) raise,
) -> String {
  let params = parse(request_object(input)) catch {
    @base.Exception(message) => return response_error("InvalidQuery", message)
  }
  if validate(params) is Some(message) {
    return response_error("InvalidOptions", message)
  }
  let base = base_of(params)
  if base.format is Some(FLATBUFFERS) {
    return response_error("InvalidOptions", "Only JSON output is available.")
  }
  if base.coordinates.any(coordinate => !coordinate.is_valid()) {
    return response_error(coordinate_error.0, coordinate_error.1)
  }
  guard session.val is Some(current) else { return engine_not_open() }
  let (_, object) = query(current.engine, params) catch {
    _ => return response_error("InternalError", "Internal Server Error")
  }
  let output = StringBuilder()
  @json.render(output, object)
  output.to_string()
}

///|
pub fn route(input : String) -> String {
  run_query(
    input,
    options => {
      let params = @routing_api.RouteParameters::new()
      route_options(options, params)
      params
    },
    params => {
      if params.is_valid() {
        None
      } else {
        Some(route_help(params.base))
      }
    },
    params => params.base,
    ("InvalidValue", "Invalid coordinate value."),
    @routing_api.OSRM::route,
  )
}

///|
pub fn table(input : String) -> String {
  run_query(
    input,
    table_options,
    params => if params.is_valid() { None } else { Some(table_help(params)) },
    params => params.base,
    ("InvalidOptions", "Coordinates are invalid"),
    @routing_api.OSRM::table,
  )
}

///|
pub fn nearest(input : String) -> String {
  run_query(
    input,
    nearest_options,
    params => {
      if !params.is_valid() {
        Some(
          options_help(
            params.base,
            extra=[("approaches", params.base.approaches.length())],
            nearest=true,
          ),
        )
      } else if params.base.coordinates.is_empty() {
        Some("Coordinates are invalid")
      } else {
        None
      }
    },
    params => params.base,
    ("InvalidOptions", "Coordinates are invalid"),
    @routing_api.OSRM::nearest,
  )
}

///|
pub fn match_query(input : String) -> String {
  run_query(
    input,
    match_options,
    params => {
      if params.is_valid() {
        None
      } else {
        Some(
          options_help(params.route.base, extra=[
            ("timestamps", params.timestamps.length()),
          ]),
        )
      }
    },
    params => params.route.base,
    ("InvalidValue", "Invalid coordinate value."),
    @routing_api.OSRM::match_request,
  )
}

///|
pub fn trip(input : String) -> String {
  run_query(
    input,
    trip_options,
    params => {
      if params.is_valid() {
        None
      } else {
        Some(route_help(params.route.base))
      }
    },
    params => params.route.base,
    ("InvalidValue", "Invalid coordinate value."),
    @routing_api.OSRM::trip,
  )
}
