// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/nearest.hpp, src/engine/plugins/nearest.cpp

///|
pub struct NearestPlugin {
  base : BasePlugin
  max_results : Int32
  max_locations_nearest : Int32
}

///|
pub fn NearestPlugin::new(
  max_results : Int32,
  max_locations_nearest : Int32,
  default_radius? : Double,
) -> NearestPlugin {
  {
    base: BasePlugin::new(default_radius?),
    max_results,
    max_locations_nearest,
  }
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] NearestPlugin::handle_request(
  self : NearestPlugin,
  algorithms : Algorithms,
  params : @engine_api.NearestParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let coordinates = params.base.coordinates
  if coordinates.is_empty() {
    return self.base.error("InvalidOptions", "Coordinates are invalid", result)
  }
  @base.assertion(params.is_valid(), "Invalid nearest parameters")
  if !self.base.check_algorithms(params.base, algorithms, result) {
    return Error
  }
  let facade = algorithms.get_facade()
  if self.max_results > 0 &&
    params.number_of_results > self.max_results.reinterpret_as_uint() {
    return self.base.error(
      "TooBig",
      "Number of results \{params.number_of_results} is higher than current maximum (\{self.max_results})",
      result,
    )
  }
  if !self.base.check_all_coordinates(coordinates) {
    return self.base.error("InvalidOptions", "Coordinates are invalid", result)
  }
  if self.max_locations_nearest > 0 &&
    coordinates.length() > self.max_locations_nearest {
    return self.base.error(
      "TooBig",
      "Number of coordinates \{coordinates.length()} is higher than current maximum (\{self.max_locations_nearest})",
      result,
    )
  }
  // The search counts results using signed array indices.
  let count = params.number_of_results.min(2147483647U).reinterpret_as_int()
  let phantom_nodes = self.base.get_phantom_nodes(facade, params.base, count)
  if phantom_nodes.length() == 1 && phantom_nodes[0].is_empty() {
    return self.base.error(
      "NoSegment", "Could not find a matching segment for coordinate", result,
    )
  }
  @engine_api.NearestAPI::new(facade, params).make_response(
    phantom_nodes,
    result.val,
  )
  Ok
}
