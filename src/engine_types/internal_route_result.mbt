// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/internal_route_result.hpp

///|
pub(all) struct PathData {
  from_edge_based_node : @base.NodeID
  turn_via_node : @base.NodeID
  weight_until_turn : @base.EdgeWeight
  weight_of_turn : @base.EdgeWeight
  duration_until_turn : @base.EdgeDuration
  duration_of_turn : @base.EdgeDuration
  datasource_id : @base.DatasourceID
  turn_edge : @base.EdgeID?
  mut coordinate : @geo.Coordinate
}

///|
pub fn PathData::new(
  from_edge_based_node : @base.NodeID,
  turn_via_node : @base.NodeID,
  weight_until_turn : @base.EdgeWeight,
  weight_of_turn : @base.EdgeWeight,
  duration_until_turn : @base.EdgeDuration,
  duration_of_turn : @base.EdgeDuration,
  datasource_id : @base.DatasourceID,
  turn_edge : @base.EdgeID?,
) -> PathData {
  {
    from_edge_based_node,
    turn_via_node,
    weight_until_turn,
    weight_of_turn,
    duration_until_turn,
    duration_of_turn,
    datasource_id,
    turn_edge,
    coordinate: @geo.Coordinate::new(
      @geo.FixedLongitude(-2147483648),
      @geo.FixedLatitude(-2147483648),
    ),
  }
}

///|
pub(open) trait CoordinateLookup {
  fn get_coordinate_of_node(Self, @base.NodeID) -> @geo.Coordinate
}

///|
pub fn[T : CoordinateLookup] coordinate_of(
  facade : T,
  point : PathData,
) -> @geo.Coordinate {
  if point.coordinate.is_valid() {
    point.coordinate
  } else {
    CoordinateLookup::get_coordinate_of_node(facade, point.turn_via_node)
  }
}

///|
pub(all) struct InternalRouteResult {
  mut unpacked_path_segments : Array[Array[PathData]]
  mut leg_endpoints : Array[PhantomEndpoints]
  mut source_traversed_in_reverse : Array[Bool]
  mut target_traversed_in_reverse : Array[Bool]
  mut shortest_path_weight : @base.EdgeWeight
}

///|
pub fn InternalRouteResult::new() -> InternalRouteResult {
  {
    unpacked_path_segments: [],
    leg_endpoints: [],
    source_traversed_in_reverse: [],
    target_traversed_in_reverse: [],
    shortest_path_weight: @base.invalid_edge_weight,
  }
}

///|
pub fn InternalRouteResult::is_valid(self : InternalRouteResult) -> Bool {
  self.shortest_path_weight != @base.invalid_edge_weight
}

///|
pub fn InternalRouteResult::is_via_leg(
  self : InternalRouteResult,
  leg : Int32,
) -> Bool {
  leg != self.unpacked_path_segments.length() - 1
}

///|
pub fn InternalRouteResult::duration(
  self : InternalRouteResult,
) -> @base.EdgeDuration {
  let mut total = @base.to_alias(0)
  for leg in self.unpacked_path_segments {
    for segment in leg {
      total = total + segment.duration_until_turn
    }
  }
  total
}

///|
fn copy_internal_route_result(
  route : InternalRouteResult,
) -> InternalRouteResult {
  let copied = InternalRouteResult::new()
  copied.shortest_path_weight = route.shortest_path_weight
  for leg in route.unpacked_path_segments {
    let copied_leg : Array[PathData] = []
    for path_data in leg {
      copied_leg.push({ ..path_data, })
    }
    copied.unpacked_path_segments.push(copied_leg)
  }
  for endpoints in route.leg_endpoints {
    copied.leg_endpoints.push({
      source_phantom: { ..endpoints.source_phantom, },
      target_phantom: { ..endpoints.target_phantom, },
    })
  }
  for traversed in route.source_traversed_in_reverse {
    copied.source_traversed_in_reverse.push(traversed)
  }
  for traversed in route.target_traversed_in_reverse {
    copied.target_traversed_in_reverse.push(traversed)
  }
  copied
}

///|
pub(all) struct InternalManyRoutesResult {
  routes : Array[InternalRouteResult]
}

///|
pub fn InternalManyRoutesResult::new() -> InternalManyRoutesResult {
  { routes: [], }
}

///|
pub fn InternalManyRoutesResult::from_route(
  route : InternalRouteResult,
) -> InternalManyRoutesResult {
  { routes: [copy_internal_route_result(route)], }
}

///|
pub fn InternalManyRoutesResult::from_routes(
  routes : Array[InternalRouteResult],
) -> InternalManyRoutesResult {
  let copied_routes : Array[InternalRouteResult] = []
  for route in routes {
    copied_routes.push(copy_internal_route_result(route))
  }
  { routes: copied_routes, }
}

///|
pub fn collapse_internal_route_result(
  leggy_result : InternalRouteResult,
  is_waypoint : ArrayView[Bool],
) -> InternalRouteResult {
  if leggy_result.unpacked_path_segments.length() == 1 {
    return copy_internal_route_result(leggy_result)
  }
  let collapsed = InternalRouteResult::new()
  collapsed.shortest_path_weight = leggy_result.shortest_path_weight
  for i in 0..<leggy_result.unpacked_path_segments.length() {
    if is_waypoint[i] {
      collapsed.unpacked_path_segments.push(
        leggy_result.unpacked_path_segments[i].copy(),
      )
      let endpoints = leggy_result.leg_endpoints[i]
      collapsed.leg_endpoints.push({
        source_phantom: { ..endpoints.source_phantom, },
        target_phantom: { ..endpoints.target_phantom, },
      })
      collapsed.source_traversed_in_reverse.push(
        leggy_result.source_traversed_in_reverse[i],
      )
      collapsed.target_traversed_in_reverse.push(
        leggy_result.target_traversed_in_reverse[i],
      )
    } else {
      let last_index = collapsed.unpacked_path_segments.length() - 1
      let old_leg = collapsed.unpacked_path_segments[last_index]
      let endpoints = collapsed.leg_endpoints[last_index]
      collapsed.leg_endpoints[last_index] = {
        source_phantom: endpoints.source_phantom,
        target_phantom: { ..leggy_result.leg_endpoints[i].target_phantom, },
      }
      collapsed.target_traversed_in_reverse[last_index] = leggy_result.target_traversed_in_reverse[i]
      let next_leg = leggy_result.unpacked_path_segments[i]
      if !next_leg.is_empty() {
        let old_size = old_leg.length()
        for path_data in next_leg {
          old_leg.push(path_data)
        }
        let path_data = old_leg[old_size]
        let source = leggy_result.leg_endpoints[i].source_phantom
        let source_weight = if leggy_result.source_traversed_in_reverse[i] {
          source.reverse_weight
        } else {
          source.forward_weight
        }
        let source_duration = if leggy_result.source_traversed_in_reverse[i] {
          source.reverse_duration
        } else {
          source.forward_duration
        }
        old_leg[old_size] = {
          ..path_data,
          weight_until_turn: path_data.weight_until_turn + source_weight,
          duration_until_turn: path_data.duration_until_turn + source_duration,
        }
      }
    }
  }
  collapsed
}
