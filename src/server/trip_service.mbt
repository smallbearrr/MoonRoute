// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/trip_service.hpp, src/server/service/trip_service.cpp

///|
pub struct TripService {
  priv base : BaseServiceData
}

///|
pub fn TripService::new(routing_machine : @osrm_api.OSRM) -> TripService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn TripService::get_version(_self : TripService) -> UInt32 {
  1
}

///|
pub fn TripService::run_query(
  self : TripService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let parsed : Result[@engine_api.TripParameters, String] = parse_service_query(
    prefix_length,
    query.val,
  )
  let params = match parsed {
    Ok(params) => params
    Err(message) => return service_error(object, "InvalidQuery", message)
  }
  if !params.is_valid() {
    return service_error(
      object,
      "InvalidOptions",
      route_options_help(params.route.base),
    )
  }
  select_service_format(params.route.base.format, result)
  self.base.routing_machine.trip_with_status(params, result)
}

///|
pub impl BaseService for TripService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for TripService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}
