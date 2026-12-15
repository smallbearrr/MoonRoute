// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/match.hpp, src/engine/plugins/match.cpp

///|
pub using @routing {type CandidateLists, type SubMatchingList}

///|
pub using @map_matching {type SubMatching}

///|
pub const RADIUS_MULTIPLIER : Double = 3.0

///|
pub struct MatchPlugin {
  base : BasePlugin
  max_locations_map_matching : Int32
  max_radius_map_matching : Double
}

///|
pub fn MatchPlugin::new(
  max_locations_map_matching : Int32,
  max_radius_map_matching : Double,
  default_radius? : Double,
) -> MatchPlugin {
  {
    base: BasePlugin::new(default_radius?),
    max_locations_map_matching,
    max_radius_map_matching,
  }
}

///|
fn filter_candidates(
  coordinates : ArrayView[@geo.Coordinate],
  candidates_lists : CandidateLists,
) -> Unit {
  for i, candidates in candidates_lists {
    if candidates.is_empty() {
      continue
    }
    let allow_uturn = if i > 0 && i + 1 < coordinates.length() {
      let angle = @geo.compute_angle(
        coordinates[i - 1],
        coordinates[i],
        coordinates[i + 1],
      )
      angle <= 45.0 || angle >= 315.0
    } else {
      false
    }
    @base.std_sort(candidates, fn(lhs, rhs) {
      let a = lhs.phantom_node
      let b = rhs.phantom_node
      if a.forward_segment_id.id != b.forward_segment_id.id {
        a.forward_segment_id.id < b.forward_segment_id.id
      } else if a.reverse_segment_id.id != b.reverse_segment_id.id {
        a.reverse_segment_id.id < b.reverse_segment_id.id
      } else {
        lhs.distance < rhs.distance
      }
    })
    let unique : @routing.CandidateList = []
    for candidate in candidates {
      let node = candidate.phantom_node
      if unique.last() is Some(previous) &&
        previous.phantom_node.forward_segment_id.id ==
        node.forward_segment_id.id &&
        previous.phantom_node.reverse_segment_id.id ==
        node.reverse_segment_id.id {
        continue
      }
      unique.push(candidate)
    }
    if !allow_uturn {
      let compact_size = unique.length()
      for j in 0..<compact_size {
        let candidate = unique[j]
        let node = candidate.phantom_node
        if node.forward_segment_id.enabled && node.reverse_segment_id.enabled {
          let reverse = {
            ..node,
            forward_segment_id: @base.SegmentID::new(
              node.forward_segment_id.id,
              false,
            ),
          }
          unique.push({ phantom_node: reverse, distance: candidate.distance, })
          let forward = {
            ..node,
            reverse_segment_id: @base.SegmentID::new(
              node.reverse_segment_id.id,
              false,
            ),
          }
          unique[j] = { phantom_node: forward, distance: candidate.distance, }
        }
      }
    }
    @base.std_sort(unique, (lhs, rhs) => lhs.distance < rhs.distance)
    candidates_lists[i] = unique
  }
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] MatchPlugin::handle_request(
  self : MatchPlugin,
  algorithms : Algorithms,
  parameters : @engine_api.MatchParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !algorithms.has_map_matching() {
    return self.base.error(
      "NotImplemented", "Map matching is not implemented for the chosen search algorithm.",
      result,
    )
  }
  let base_params = parameters.route.base
  if !self.base.check_algorithms(base_params, algorithms, result) {
    return Error
  }
  let facade = algorithms.get_facade()
  @base.assertion(parameters.is_valid(), "Invalid match parameters")
  if self.max_locations_map_matching > 0 &&
    base_params.coordinates.length() > self.max_locations_map_matching {
    return self.base.error("TooBig", "Too many trace coordinates", result)
  }
  if !self.base.check_all_coordinates(base_params.coordinates) {
    return self.base.error("InvalidValue", "Invalid coordinate value.", result)
  }
  if self.max_radius_map_matching > 0.0 &&
    base_params.radiuses.any(radius => {
      radius is Some(value) && value > self.max_radius_map_matching
    }) {
    return self.base.error(
      "TooBig", "Radius search size is too large for map matching.", result,
    )
  }
  let timestamps = parameters.timestamps
  for i in 1..<timestamps.length() {
    if timestamps[i] < timestamps[i - 1] {
      return self.base.error(
        "InvalidValue", "Timestamps need to be monotonically increasing.", result,
      )
    }
  }
  let tidied = if parameters.tidy {
    @engine_api.tidy(parameters)
  } else {
    @engine_api.keep_all(parameters)
  }
  let trace = tidied.parameters.route.base
  let waypoints = tidied.parameters.route.waypoints
  let collapse_legs = !parameters.route.waypoints.is_empty()
  if collapse_legs &&
    (
      waypoints.get(0) != Some(0) ||
      waypoints.last() != Some(trace.coordinates.length() - 1)
    ) {
    return self.base.error(
      "InvalidValue", "First and last coordinates must be specified as waypoints.",
      result,
    )
  }
  let default_radius = match self.base.default_radius {
    Some(radius) if radius != -1.0 => radius
    _ => @routing.DEFAULT_GPS_PRECISION * RADIUS_MULTIPLIER
  }
  let search_radiuses = Array::makei(trace.coordinates.length(), i => {
    match parameter_at(trace.radiuses, i, None) {
      Some(radius) => radius * RADIUS_MULTIPLIER
      None => default_radius
    }
  })
  let candidates = self.base.get_phantom_nodes_in_range(
    facade,
    trace,
    search_radiuses,
    use_all_edges=true,
  )
  filter_candidates(trace.coordinates, candidates)
  if candidates.all(group => group.is_empty()) {
    return self.base.error(
      "NoSegment", "Could not find a matching segment for any coordinate.", result,
    )
  }
  let sub_matchings = algorithms.map_matching(
    candidates,
    trace.coordinates,
    tidied.parameters.timestamps,
    trace.radiuses,
    parameters.gaps is Split,
  )
  if sub_matchings.is_empty() {
    return self.base.error("NoMatch", "Could not match the trace.", result)
  }
  if collapse_legs && sub_matchings.length() > 1 {
    return self.base.error(
      "NoMatch", "Could not match the trace with the given waypoints.", result,
    )
  }
  let waypoint_indices = waypoints.map(index => index.reinterpret_as_uint())
  if collapse_legs {
    let unmatched = Set(waypoint_indices[:])
    for sub_matching in sub_matchings {
      for index in sub_matching.indices {
        unmatched.remove(index)
      }
    }
    if !unmatched.is_empty() {
      return self.base.error(
        "NoMatch", "Requested waypoint parameter could not be matched.", result,
      )
    }
  }
  let sub_routes = []
  for sub_matching in sub_matchings {
    let nodes = sub_matching.nodes
    @base.assertion(
      nodes.length() > 1,
      "A submatching needs at least two nodes",
    )
    for i in 1..<nodes.length() {
      @base.assertion(
        nodes[i - 1].is_valid() && nodes[i].is_valid(),
        "Invalid matched endpoints",
      )
    }
    // Recover the route geometry with U-turns enabled at the matched points.
    let waypoint_candidates : Array[@engine_types.PhantomNodeCandidates] = nodes.map(node => {
        [node]
      },
    )
    let route = algorithms.shortest_path_search(
      waypoint_candidates,
      Some(false),
    )
    @base.assertion(
      route.shortest_path_weight != @base.invalid_edge_weight,
      "Invalid matched route",
    )
    sub_routes.push(
      if collapse_legs {
        let mut waypoint = 0
        let waypoint_legs = sub_matching.indices.map(index => {
          if waypoint_indices.get(waypoint) == Some(index) {
            waypoint += 1
            true
          } else {
            false
          }
        })
        @engine_types.collapse_internal_route_result(route, waypoint_legs)
      } else {
        route
      },
    )
  }
  @engine_api.MatchAPI::new(facade, parameters, tidied).make_response(
    sub_matchings,
    sub_routes,
    result.val,
  )
  Ok
}
