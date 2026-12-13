// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service_handler.hpp, src/server/service_handler.cpp

///|
pub using @engine_api {type ResultT}

///|
pub(open) trait ServiceHandlerInterface {
  fn run_query(Self, ParsedURL, @ref.Ref[ResultT]) -> @base.Status raise
  fn run_json_query(Self, ParsedURL, String, @ref.Ref[ResultT]) -> @base.Status raise
}

///|
pub struct ServiceHandler {
  priv service_map : Map[String, &BaseService]
  priv routing_machine : @osrm_api.OSRM
}

///|
pub fn ServiceHandler::new(
  config : @osrm_api.EngineConfig,
) -> ServiceHandler raise {
  let routing_machine = @osrm_api.OSRM::new(config)
  let service_map : Map[String, &BaseService] = {
    "route": RouteService::new(routing_machine),
    "table": TableService::new(routing_machine),
    "nearest": NearestService::new(routing_machine),
    "trip": TripService::new(routing_machine),
    "match": MatchService::new(routing_machine),
    "tile": TileService::new(routing_machine),
  }
  { service_map, routing_machine, }
}

///|
/// Releases the routing engine after requests have finished. Repeated calls are safe.
pub fn ServiceHandler::close(self : ServiceHandler) -> Unit raise {
  self.routing_machine.close()
}

///|
fn ServiceHandler::resolve_service(
  self : ServiceHandler,
  parsed_url : ParsedURL,
  result : @ref.Ref[ResultT],
) -> &BaseService? {
  let code = match self.service_map.get(parsed_url.service) {
    None => "InvalidService"
    Some(service) if service.get_version() == parsed_url.version =>
      return Some(service)
    Some(_) => "InvalidVersion"
  }
  let _ = service_error(
    reset_service_json(result),
    code,
    "Service " + parsed_url.service + " not found!",
  )
  None
}

///|
pub fn ServiceHandler::run_query(
  self : ServiceHandler,
  parsed_url : ParsedURL,
  result : @ref.Ref[ResultT],
) -> @base.Status raise {
  guard self.resolve_service(parsed_url, result) is Some(service) else {
    return @base.Status::Error
  }
  service.run_query(
    parsed_url.prefix_length,
    @ref.Ref(parsed_url.query),
    result,
  )
}

///|
pub fn ServiceHandler::run_json_query(
  self : ServiceHandler,
  parsed_url : ParsedURL,
  json_body : String,
  result : @ref.Ref[ResultT],
) -> @base.Status raise {
  guard self.resolve_service(parsed_url, result) is Some(service) else {
    return @base.Status::Error
  }
  service.run_json_query(json_body, result)
}

///|
pub impl ServiceHandlerInterface for ServiceHandler with fn run_query(
  self,
  parsed_url,
  result,
) {
  self.run_query(parsed_url, result)
}

///|
pub impl ServiceHandlerInterface for ServiceHandler with fn run_json_query(
  self,
  parsed_url,
  json_body,
  result,
) {
  self.run_json_query(parsed_url, json_body, result)
}
