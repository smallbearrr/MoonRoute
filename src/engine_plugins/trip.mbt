// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/trip.hpp, src/engine/plugins/trip.cpp

///|
pub struct TripPlugin {
  priv base : BasePlugin
  priv max_locations_trip : Int32
}

///|
pub fn TripPlugin::new(
  max_locations_trip : Int32,
  default_radius? : Double,
) -> TripPlugin {
  { base: BasePlugin::new(default_radius?), max_locations_trip, }
}

///|
fn[Algorithms : @routing.RoutingAlgorithmsInterface] compute_trip_route(
  algorithms : Algorithms,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  trip : ArrayView[@base.NodeID],
  roundtrip : Bool,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  let ordered_waypoints = trip.map(node => {
    waypoint_candidates[node.reinterpret_as_int()]
  })
  if roundtrip {
    ordered_waypoints.push(ordered_waypoints[0])
  }
  // The search receives copies, and the area correction updates the reported waypoints.
  let search_candidates = ordered_waypoints.map(candidates => {
    candidates.map(phantom => { ..phantom, })
  })
  let route = algorithms.shortest_path_search(search_candidates, Some(false))
  // The chosen tour is expected to be routable.
  let facade = algorithms.get_facade()
  @engine_area.use_geodesic_where_shorter(
    facade,
    route,
    ordered_waypoints.map(candidates => Some(candidates)),
  )
  route
}

///|
fn constrain_trip_table(
  table : @ds.DistTableWrapper[@base.EdgeDuration],
  fixed_start : Bool,
  fixed_end : Bool,
  roundtrip : Bool,
) -> Unit {
  let count = table.get_number_of_nodes()
  let destination = (count - 1).reinterpret_as_uint()
  let zero : @base.EdgeDuration = @base.to_alias(0)
  if fixed_start && fixed_end {
    // Closing the tour from the destination to the source costs nothing.
    // The other transitions into the source and out of the destination are forbidden.
    for node in 1..<count {
      table.set_value(
        node.reinterpret_as_uint(),
        0U,
        @base.invalid_edge_duration,
      )
    }
    for node in 0..<(count - 1) {
      table.set_value(
        destination,
        node.reinterpret_as_uint(),
        @base.invalid_edge_duration,
      )
    }
    table.set_value(destination, 0U, zero)
    table.set_value(0U, destination, @base.invalid_edge_duration)
  } else if !roundtrip && fixed_start {
    for node in 0..<count {
      table.set_value(node.reinterpret_as_uint(), 0U, zero)
    }
  } else if !roundtrip && fixed_end {
    for node in 0..<count {
      table.set_value(destination, node.reinterpret_as_uint(), zero)
    }
  }
}

///|
const DP_MAX_FEASIBLE : Int32 = 15

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] TripPlugin::handle_request(
  self : TripPlugin,
  algorithms : Algorithms,
  parameters : @engine_api.TripParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !algorithms.has_shortest_path_search() {
    return self.base.error(
      "NotImplemented", "Shortest path search is not implemented for the chosen search algorithm.",
      result,
    )
  }
  if !algorithms.has_many_to_many_search() {
    return self.base.error(
      "NotImplemented", "Many to many search is not implemented for the chosen search algorithm.",
      result,
    )
  }

  // The caller supplies valid trip parameters.
  let base_parameters = parameters.route.base
  let coordinates = base_parameters.coordinates
  let count = coordinates.length()
  let location_count = count.to_uint64()
  let source = if parameters.source is First {
    0UL
  } else {
    @base.INVALID_INDEX
  }
  let destination = if parameters.destination is Last {
    location_count - 1UL
  } else {
    @base.INVALID_INDEX
  }
  let fixed_start = source == 0UL
  let fixed_end = destination == location_count - 1UL
  if !(parameters.roundtrip || fixed_start || fixed_end) {
    return self.base.error(
      "NotImplemented", "This request is not supported", result,
    )
  }
  if self.max_locations_trip > 0 && count > self.max_locations_trip {
    return self.base.error("TooBig", "Too many trip coordinates", result)
  }
  if !self.base.check_all_coordinates(coordinates) {
    return self.base.error("InvalidValue", "Invalid coordinate value.", result)
  }
  if !self.base.check_algorithms(base_parameters, algorithms, result) {
    return Error
  }

  let facade = algorithms.get_facade()
  let phantom_pairs = self.base.get_phantom_nodes_with_alternatives(
    facade, base_parameters,
  )
  if phantom_pairs.length() != count {
    return self.base.error(
      "NoSegment",
      self.base.missing_phantom_error_message(phantom_pairs, coordinates),
      result,
    )
  }
  if fixed_start &&
    fixed_end &&
    (source >= location_count || destination >= location_count) {
    return self.base.error(
      "InvalidValue", "Invalid source or destination value.", result,
    )
  }
  let snapped_phantoms = self.base.snap_phantom_nodes(phantom_pairs)
  let (durations, _) = algorithms.many_to_many_search(
    snapped_phantoms,
    [],
    [],
    false,
  )
  @engine_area.use_geodesic_in_table(facade, coordinates, [], [], durations, [])
  let table = @ds.DistTableWrapper::new(durations, count)
  if table.size() == 0 {
    return Error
  }
  // A nonempty table has one duration for every ordered pair.
  if table.iter().any(duration => duration == @base.invalid_edge_duration) {
    return self.base.error(
      "NoTrips", "No trip visiting all destinations possible.", result,
    )
  }

  constrain_trip_table(table, fixed_start, fixed_end, parameters.roundtrip)
  let tour = if count <= DP_MAX_FEASIBLE {
    @trip.dynamic_programming_trip(count, table)
  } else {
    @trip.two_opt_trip(@trip.farthest_insertion_trip(count, table), table)
  }
  let anchor = if fixed_end && !fixed_start {
    (count - 1).reinterpret_as_uint()
  } else {
    0U
  }
  let anchor_index = tour.find_index(node => node == anchor).unwrap()
  // An open trip ending at the last coordinate starts just after it in the cycle.
  let start_index = if fixed_end && !fixed_start && !parameters.roundtrip {
    (anchor_index + 1) % tour.length()
  } else {
    anchor_index
  }
  let trip = Array::makei(tour.length(), i => {
    tour[(start_index + i) % tour.length()]
  })
  let route = compute_trip_route(
    algorithms,
    snapped_phantoms,
    trip,
    parameters.roundtrip,
  )
  @engine_api.TripAPI::new(facade, parameters).make_response(
    [trip],
    [route],
    snapped_phantoms,
    result.val,
  )
  Ok
}
