// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/server/service/match_service.cpp, src/server/service/nearest_service.cpp, src/server/service/route_service.cpp, src/server/service/table_service.cpp, src/server/service/tile_service.cpp, src/server/service/trip_service.cpp

///|
fn[T : Parameter] parse_service_query(
  prefix_length : Int32,
  query : String,
) -> Result[T, String] {
  let position = Ref(0)
  match parse_parameters_at(@utf8.encode(query)[:], position) {
    Some(params) => Ok(params)
    None =>
      Err(
        "Query string malformed close to position " +
        (prefix_length + position.val).to_string(),
      )
  }
}

///|
fn reset_service_json(result : Ref[@engine_api.ResultT]) -> @json.Object {
  let object : @json.Object = { values: Map([]), }
  result.val = JsonObject(object)
  object
}

///|
fn service_error(
  object : @json.Object,
  code : String,
  message : String,
) -> @base.Status {
  object.values["code"] = @json.Value::String({ value: code, })
  object.values["message"] = @json.Value::String({ value: message, })
  @base.Status::Error
}

///|
fn select_service_format(
  format : @engine_api.OutputFormatType?,
  result : Ref[@engine_api.ResultT],
) -> Unit {
  if format is Some(FLATBUFFERS) {
    result.val = FlatBufferBuilder(@flatbuffers.Builder::new_compact())
  }
}

///|
fn[T] coordinate_options_help(
  base : @engine_api.BaseParameters,
  last_name : String,
  last_option : ArrayView[T],
) -> String {
  let help = Ref("")
  let size = base.coordinates.length()
  if constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "hints",
      base.hints[:],
      size,
      help,
    ) ||
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "bearings",
      base.bearings[:],
      size,
      help,
    ) ||
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "radiuses",
      base.radiuses[:],
      size,
      help,
    ) ||
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      last_name,
      last_option,
      size,
      help,
    ) {
    return help.val
  }
  if size < 2 {
    "Number of coordinates needs to be at least two."
  } else {
    help.val
  }
}

///|
fn route_options_help(base : @engine_api.BaseParameters) -> String {
  coordinate_options_help(base, "approaches", base.approaches[:])
}
