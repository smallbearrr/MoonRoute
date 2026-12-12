// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/match_service.hpp, src/server/service/match_service.cpp

///|
pub struct MatchService {
  priv base : BaseServiceData
}

///|
pub fn MatchService::new(routing_machine : @osrm_api.OSRM) -> MatchService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn MatchService::get_version(_self : MatchService) -> UInt32 {
  1
}

///|
pub fn MatchService::run_query(
  self : MatchService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let parsed : Result[@engine_api.MatchParameters, String] = parse_service_query(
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
pub fn MatchService::run_json_query(
  self : MatchService,
  json_body : String,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let error = Ref("")
  match parse_json_match_parameters(json_body, error) {
    Some(params) => self.run_parameters(params, object, result)
    None => service_error(object, "InvalidQuery", error.val)
  }
}

///|
fn MatchService::run_parameters(
  self : MatchService,
  params : @engine_api.MatchParameters,
  object : @json.Object,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !params.is_valid() {
    return service_error(
      object,
      "InvalidOptions",
      coordinate_options_help(
        params.route.base,
        "timestamps",
        params.timestamps[:],
      ),
    )
  }
  select_service_format(params.route.base.format, result)
  self.base.routing_machine.match_with_status(params, result)
}

///|
pub impl BaseService for MatchService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for MatchService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}

///|
pub impl BaseService for MatchService with fn run_json_query(
  self,
  json_body,
  result,
) {
  self.run_json_query(json_body, result)
}
