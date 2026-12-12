// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/nearest_service.hpp, src/server/service/nearest_service.cpp

///|
pub struct NearestService {
  priv base : BaseServiceData
}

///|
pub fn NearestService::new(routing_machine : @osrm_api.OSRM) -> NearestService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn NearestService::get_version(_self : NearestService) -> UInt32 {
  1
}

///|
pub fn NearestService::run_query(
  self : NearestService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let parsed : Result[@engine_api.NearestParameters, String] = parse_service_query(
    prefix_length,
    query.val,
  )
  let params = match parsed {
    Ok(params) => params
    Err(message) => return service_error(object, "InvalidQuery", message)
  }
  self.run_parameters(params, object, result)
}

///|
pub fn NearestService::run_json_query(
  self : NearestService,
  json_body : String,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let error = Ref("")
  match parse_json_nearest_parameters(json_body, error) {
    Some(params) => self.run_parameters(params, object, result)
    None => service_error(object, "InvalidQuery", error.val)
  }
}

///|
fn NearestService::run_parameters(
  self : NearestService,
  params : @engine_api.NearestParameters,
  object : @json.Object,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !params.is_valid() {
    return service_error(
      object,
      "InvalidOptions",
      nearest_options_help(params.base),
    )
  }
  select_service_format(params.base.format, result)
  self.base.routing_machine.nearest_with_status(params, result)
}

///|
pub impl BaseService for NearestService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for NearestService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}

///|
pub impl BaseService for NearestService with fn run_json_query(
  self,
  json_body,
  result,
) {
  self.run_json_query(json_body, result)
}

///|
fn nearest_options_help(base : @engine_api.BaseParameters) -> String {
  let help = Ref("")
  let size = base.coordinates.length()
  ignore(
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "hints",
      base.hints[:],
      size,
      help,
    ),
  )
  ignore(
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "bearings",
      base.bearings[:],
      size,
      help,
    ),
  )
  ignore(
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "radiuses",
      base.radiuses[:],
      size,
      help,
    ),
  )
  ignore(
    constrainParamSize(
      PARAMETER_SIZE_MISMATCH_MSG,
      "approaches",
      base.approaches[:],
      size,
      help,
    ),
  )
  help.val
}
