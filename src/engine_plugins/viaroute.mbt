// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/viaroute.hpp, src/engine/plugins/viaroute.cpp

///|
pub struct ViaRoutePlugin {
  priv base : BasePlugin
  priv max_locations_viaroute : Int32
  priv max_alternatives : Int32
}

///|
pub fn ViaRoutePlugin::new(
  max_locations_viaroute : Int32,
  max_alternatives : Int32,
  default_radius? : Double,
) -> ViaRoutePlugin {
  {
    base: BasePlugin::new(default_radius?),
    max_locations_viaroute,
    max_alternatives,
  }
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] ViaRoutePlugin::handle_request(
  self : ViaRoutePlugin,
  algorithms : Algorithms,
  parameters : @engine_api.RouteParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  // The caller supplies valid route parameters.
  let coordinates = parameters.base.coordinates
  let count = coordinates.length()
  if !algorithms.has_shortest_path_search() && count > 2 {
    return self.base.error(
      "NotImplemented", "Shortest path search is not implemented for the chosen search algorithm. Only two coordinates supported.",
      result,
    )
  }
  if !algorithms.has_direct_shortest_path_search() &&
    !algorithms.has_shortest_path_search() {
    return self.base.error(
      "NotImplemented", "Direct shortest path search is not implemented for the chosen search algorithm.",
      result,
    )
  }
  if self.max_locations_viaroute > 0 && count > self.max_locations_viaroute {
    return self.base.error(
      "TooBig",
      "Number of entries \{count} is higher than current maximum (\{self.max_locations_viaroute})",
      result,
    )
  }
  if parameters.number_of_alternatives >
    self.max_alternatives.reinterpret_as_uint() ||
    (parameters.alternatives && self.max_alternatives == 0) {
    return self.base.error(
      "TooBig",
      "Requested number of alternatives is higher than current maximum (\{self.max_alternatives})",
      result,
    )
  }
  if !self.base.check_all_coordinates(coordinates) {
    return self.base.error("InvalidValue", "Invalid coordinate value.", result)
  }
  let waypoints = parameters.waypoints
  if !waypoints.is_empty() &&
    (waypoints[0] != 0 || waypoints[waypoints.length() - 1] != count - 1) {
    return self.base.error(
      "InvalidValue", "First and last coordinates must be specified as waypoints.",
      result,
    )
  }
  if !self.base.check_algorithms(parameters.base, algorithms, result) {
    return Error
  }

  let facade = algorithms.get_facade()
  let phantom_pairs = self.base.get_phantom_nodes_with_alternatives(
    facade,
    parameters.base,
  )
  if phantom_pairs.length() != count {
    return self.base.error(
      "NoSegment",
      self.base.missing_phantom_error_message(phantom_pairs, coordinates),
      result,
    )
  }
  let snapped_phantoms = self.base.snap_phantom_nodes(phantom_pairs)
  let route_api = @engine_api.RouteAPI::new(facade, parameters)

  // Both the boolean flag and the explicit count can request alternatives.
  let wants_alternatives = self.max_alternatives > 0 &&
    (parameters.alternatives || parameters.number_of_alternatives > 0U)
  let number_of_alternatives = parameters.number_of_alternatives.max(1U)
  let routes = if snapped_phantoms.length() == 2 &&
    algorithms.has_alternative_path_search() &&
    wants_alternatives {
    algorithms.alternative_path_search(
      {
        source_phantoms: snapped_phantoms[0],
        target_phantoms: snapped_phantoms[1],
      },
      number_of_alternatives,
    )
  } else if snapped_phantoms.length() == 2 &&
    algorithms.has_direct_shortest_path_search() {
    @engine_types.InternalManyRoutesResult::from_route(
      algorithms.direct_shortest_path_search({
        source_phantoms: snapped_phantoms[0],
        target_phantoms: snapped_phantoms[1],
      }),
    )
  } else {
    @engine_types.InternalManyRoutesResult::from_route(
      algorithms.shortest_path_search(
        snapped_phantoms,
        parameters.continue_straight,
      ),
    )
  }
  // Every search returns at least one route, which may have an invalid weight.
  if !routes.routes[0].is_valid() {
    // Component membership only distinguishes the errors after a search fails.
    let common_component = snapped_phantoms[0].any(phantom => {
      snapped_phantoms[1:].all(candidates => {
        @engine_types.candidatesHaveComponent(candidates, phantom.component.id)
      })
    })
    let message = if common_component {
      "No route found between points"
    } else {
      "Impossible route between points"
    }
    return self.base.error("NoRoute", message, result)
  }

  // Apply the geodesic correction while each leg still matches an input pair.
  let reported_waypoints = snapped_phantoms.map(candidates => Some(candidates))
  for route in routes.routes {
    if route.is_valid() {
      @engine_area.use_geodesic_where_shorter(facade, route, reported_waypoints)
    }
  }
  if !waypoints.is_empty() {
    let waypoint_legs = Array::make(count, false)
    for waypoint in waypoints {
      waypoint_legs[waypoint] = true
    }
    for i, route in routes.routes {
      routes.routes[i] = @engine_types.collapse_internal_route_result(
        route, waypoint_legs,
      )
    }
  }
  route_api.make_response(routes, snapped_phantoms, result.val)
  Ok
}
