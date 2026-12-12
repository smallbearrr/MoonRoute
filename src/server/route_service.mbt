// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/route_service.hpp, src/server/service/route_service.cpp

///|
pub struct RouteService {
  priv base : BaseServiceData
}

///|
pub fn RouteService::new(routing_machine : @osrm_api.OSRM) -> RouteService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn RouteService::get_version(_self : RouteService) -> UInt32 {
  1
}

///|
pub fn RouteService::run_query(
  self : RouteService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let parsed : Result[@engine_api.RouteParameters, String] = parse_service_query(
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
pub fn RouteService::run_json_query(
  self : RouteService,
  json_body : String,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let error = Ref("")
  match parse_json_route_parameters(json_body, error) {
    Some(params) => self.run_parameters(params, object, result)
    None => service_error(object, "InvalidQuery", error.val)
  }
}

///|
fn RouteService::run_parameters(
  self : RouteService,
  params : @engine_api.RouteParameters,
  object : @json.Object,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !params.is_valid() {
    return service_error(
      object,
      "InvalidOptions",
      route_options_help(params.base),
    )
  }
  select_service_format(params.base.format, result)
  self.base.routing_machine.route_with_status(params, result)
}

///|
pub impl BaseService for RouteService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for RouteService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}

///|
pub impl BaseService for RouteService with fn run_json_query(
  self,
  json_body,
  result,
) {
  self.run_json_query(json_body, result)
}
