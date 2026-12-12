// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/tile_service.hpp, src/server/service/tile_service.cpp

///|
pub struct TileService {
  priv base : BaseServiceData
}

///|
pub fn TileService::new(routing_machine : @osrm_api.OSRM) -> TileService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn TileService::get_version(_self : TileService) -> UInt32 {
  1
}

///|
pub fn TileService::run_query(
  self : TileService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let parsed : Result[@engine_api.TileParameters, String] = parse_service_query(
    prefix_length,
    query.val,
  )
  let params = match parsed {
    Ok(params) => params
    Err(message) =>
      return service_error(reset_service_json(result), "InvalidQuery", message)
  }
  if !params.is_valid() {
    return service_error(
      reset_service_json(result),
      "InvalidOptions",
      "Invalid coodinates. Only zoomlevel 12+ is supported",
    )
  }
  result.val = String(b"")
  self.base.routing_machine.tile_with_status(params, result)
}

///|
pub impl BaseService for TileService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for TileService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}
