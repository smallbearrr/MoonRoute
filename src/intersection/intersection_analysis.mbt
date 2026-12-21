// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/intersection_analysis.hpp, src/extractor/intersection/intersection_analysis.cpp

///|
pub fn get_incoming_edges(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
) -> @model.IntersectionEdges {
  let result : @model.IntersectionEdges = []
  for outgoing in @model.get_adjacent_edge_range(graph, intersection).to_array() {
    let from = @model.get_target(graph, outgoing.reinterpret_as_uint())
    let incoming = @model.find_edge(graph, from, intersection)
    if incoming != @base.SPECIAL_EDGEID &&
      !@model.get_edge_data(graph, incoming).reversed {
      result.push({ node: from, edge: incoming, })
    }
  }
  result.sort()
  result
}

///|
pub fn get_outgoing_edges(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
) -> @model.IntersectionEdges {
  let result : @model.IntersectionEdges = []
  for outgoing in @model.get_adjacent_edge_range(graph, intersection).to_array() {
    result.push({ node: intersection, edge: outgoing.reinterpret_as_uint(), })
  }
  result.sort()
  result
}

///|
fn find_edge_geometry(
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  edge : @base.EdgeID,
) -> @model.IntersectionEdgeGeometry raise @base.Exception {
  for geometry in geometries {
    if geometry.eid == edge {
      return geometry
    }
  }
  raise @base.exception("intersection edge geometry is missing")
}

///|
pub fn find_edge_bearing(
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  edge : @base.EdgeID,
) -> Double raise @base.Exception {
  find_edge_geometry(geometries, edge).perceived_bearing
}

///|
pub fn find_edge_length(
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  edge : @base.EdgeID,
) -> Double raise @base.Exception {
  find_edge_geometry(geometries, edge).segment_length
}

///|
fn is_restricted_to(
  restrictions : Iter[@model.TurnRestriction],
  destination : @base.NodeID,
) -> Bool {
  for restriction in restrictions {
    if restriction.is_turn_restricted(destination) {
      return true
    }
  }
  false
}

///|
pub fn is_turn_allowed(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  from : @model.IntersectionEdge,
  to : @model.IntersectionEdge,
) -> Bool raise @base.Exception {
  is_turn_allowed_impl(
    graph,
    node_data_container,
    restriction_map,
    obstacle_nodes,
    geometries,
    turn_lanes_data,
    from,
    to,
    ([] : Array[@model.IntersectionEdge])[:],
    ([] : Array[@base.EdgeID])[:],
  )
}

///|
// Uses a reverse-edge table built for the current intersection. An empty table
// keeps the original lookup path for callers that do not already have one.
pub fn is_turn_allowed_with_reverse_edges(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  from : @model.IntersectionEdge,
  to : @model.IntersectionEdge,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
) -> Bool raise @base.Exception {
  is_turn_allowed_impl(
    graph, node_data_container, restriction_map, obstacle_nodes, geometries, turn_lanes_data,
    from, to, outgoing_edges, reverse_edges,
  )
}

///|
fn reverse_edge_for(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
  edge : @base.EdgeID,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
) -> @base.EdgeID {
  if reverse_edges.length() == 0 {
    return @model.find_edge(graph, @model.get_target(graph, edge), intersection)
  }
  for index, outgoing in outgoing_edges {
    if outgoing.edge == edge && index < reverse_edges.length() {
      return reverse_edges[index]
    }
  }
  @model.find_edge(graph, @model.get_target(graph, edge), intersection)
}

///|
fn is_turn_allowed_impl(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  from : @model.IntersectionEdge,
  to : @model.IntersectionEdge,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
) -> Bool raise @base.Exception {
  if @model.get_edge_data(graph, from.edge).reversed ||
    @model.get_edge_data(graph, to.edge).reversed {
    return false
  }
  let intersection = to.node
  let destination = @model.get_target(graph, to.edge)
  let restrictions = restriction_map.restrictions(from.node, intersection)
  if is_restricted_to(restrictions, destination) {
    return false
  }
  let reverse_from = @geo.reverse(find_edge_bearing(geometries, from.edge))
  let mut allowed_exits = 0
  let mut bidirectional_edges = 0
  let mut roundabout_from : @base.EdgeID? = None
  let mut roundabout_to : @base.EdgeID? = None
  let mut roundabout_from_angle = 0.0
  let mut roundabout_to_angle = 0.0
  for
    edge_index in @model.get_adjacent_edge_range(graph, intersection).to_array() {
    let edge = edge_index.reinterpret_as_uint()
    let data = @model.get_edge_data(graph, edge)
    let target = @model.get_target(graph, edge)
    let reverse_edge = reverse_edge_for(
      graph, intersection, edge, outgoing_edges, reverse_edges,
    )
    let reverse_data = @model.get_edge_data(graph, reverse_edge)
    if !data.reversed &&
      !is_restricted_to(
        restriction_map.restrictions(from.node, intersection),
        target,
      ) {
      allowed_exits += 1
    }
    if !reverse_data.reversed {
      bidirectional_edges += 1
    }
    if data.flags.roundabout || data.flags.circular {
      if data.reversed {
        let angle = @geo.angle_between(
          find_edge_bearing(geometries, reverse_edge),
          reverse_from,
        )
        if angle > roundabout_from_angle {
          roundabout_from = Some(reverse_edge)
          roundabout_from_angle = angle
        }
      } else {
        let angle = @geo.angle_between(
          reverse_from,
          find_edge_bearing(geometries, edge),
        )
        if angle > roundabout_to_angle {
          roundabout_to = Some(edge)
          roundabout_to_angle = angle
        }
      }
    }
  }
  let is_barrier = obstacle_nodes.any_for(
    @base.SPECIAL_NODEID,
    intersection,
    type_filter=@osm_ext.Type::Barrier,
  )
  let is_turning = obstacle_nodes.any_for(
    @base.SPECIAL_NODEID,
    intersection,
    type_filter=@osm_ext.Type::Turning,
  )
  if from.node == destination {
    if is_barrier || is_turning {
      return true
    }
    if @model.get_adjacent_edge_range(graph, intersection).size() == 1 ||
      allowed_exits == 1 ||
      bidirectional_edges <= 1 {
      return true
    }
    let lane_id = node_data_container.get_annotation(
        @model.get_edge_data(graph, from.edge).annotation_data,
      ).lane_description_id
    if lane_id != @base.INVALID_LANE_DESCRIPTIONID &&
      lane_id.to_int() + 1 < turn_lanes_data.offsets.length() {
      let start = turn_lanes_data.offsets[lane_id.to_int()].reinterpret_as_int()
      let end = turn_lanes_data.offsets[lane_id.to_int() + 1].reinterpret_as_int()
      for index in start..<end {
        if (turn_lanes_data.masks[index] & @model.uturn) == @model.uturn {
          return true
        }
      }
    }
    return false
  }
  if is_barrier {
    return false
  }
  match (roundabout_from, roundabout_to) {
    (Some(from_edge), Some(to_edge)) => {
      let circle_from = find_edge_bearing(geometries, from_edge)
      let circle_to = find_edge_bearing(geometries, to_edge)
      let to_bearing = find_edge_bearing(geometries, to.edge)
      let circle_angle = @geo.angle_between(circle_from, circle_to)
      let from_angle = @geo.angle_between(circle_from, reverse_from)
      let to_angle = @geo.angle_between(circle_from, to_bearing)
      if (from_angle < circle_angle && to_angle < from_angle) ||
        (from_angle > circle_angle && to_angle > from_angle) {
        return false
      }
    }
    _ => ()
  }
  true
}

///|
pub fn convert_to_intersection_view(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  edge_geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  incoming_edge : @model.IntersectionEdge,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  merged_edges : ArrayView[@base.EdgeID],
) -> @model.IntersectionView raise @base.Exception {
  convert_to_intersection_view_impl(
    graph,
    node_data_container,
    restriction_map,
    obstacle_nodes,
    edge_geometries,
    turn_lanes_data,
    incoming_edge,
    outgoing_edges,
    merged_edges,
    ([] : Array[@base.EdgeID])[:],
  )
}

///|
pub fn convert_to_intersection_view_with_reverse_edges(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  edge_geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  incoming_edge : @model.IntersectionEdge,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  merged_edges : ArrayView[@base.EdgeID],
  reverse_edges : ArrayView[@base.EdgeID],
) -> @model.IntersectionView raise @base.Exception {
  convert_to_intersection_view_impl(
    graph, node_data_container, restriction_map, obstacle_nodes, edge_geometries,
    turn_lanes_data, incoming_edge, outgoing_edges, merged_edges, reverse_edges,
  )
}

///|
fn convert_to_intersection_view_impl(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  edge_geometries : ArrayView[@model.IntersectionEdgeGeometry],
  turn_lanes_data : @model.TurnLanesIndexedArray,
  incoming_edge : @model.IntersectionEdge,
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  merged_edges : ArrayView[@base.EdgeID],
  reverse_edges : ArrayView[@base.EdgeID],
) -> @model.IntersectionView raise @base.Exception {
  let incoming = find_edge_geometry(edge_geometries, incoming_edge.edge)
  let pending : Array[(@model.IntersectionViewData, Double)] = []
  let mut uturn : @model.IntersectionViewData = {
    eid: @base.SPECIAL_EDGEID,
    initial_bearing: 0.0,
    perceived_bearing: 0.0,
    segment_length: 0.0,
    entry_allowed: false,
    angle: 0.0,
  }
  let mut allowed_uturns = 0
  for outgoing in outgoing_edges {
    let geometry = find_edge_geometry(edge_geometries, outgoing.edge)
    let merged = merged_edges.contains(outgoing.edge)
    let allowed = is_turn_allowed_impl(
      graph, node_data_container, restriction_map, obstacle_nodes, edge_geometries,
      turn_lanes_data, incoming_edge, outgoing, outgoing_edges, reverse_edges,
    )
    let mut angle = @geo.angle_between(
      incoming.perceived_bearing,
      geometry.perceived_bearing,
    )
    angle = (angle * 100_000_000.0).round() / 100_000_000.0
    angle = angle % 360.0
    let mut initial_angle = @geo.angle_between(
      incoming.initial_bearing,
      geometry.initial_bearing,
    )
    if allowed &&
      (
        (angle < 15.0 && initial_angle > 180.0) ||
        (angle > 345.0 && initial_angle < 180.0)
      ) {
      angle = 0.0
      initial_angle = 0.0
    }
    let is_uturn = angle.abs() < 2.220446049250313e-16
    let road = @model.IntersectionViewData::new(geometry, allowed, angle)
    if @model.get_target(graph, outgoing.edge) == incoming_edge.node {
      uturn = road
    } else if allowed || (!merged && !is_uturn) {
      if is_uturn {
        allowed_uturns += 1
      }
      let adjusted_initial = if initial_angle.abs() < 2.220446049250313e-16 {
        if angle > 180.0 {
          360.0
        } else {
          0.0
        }
      } else if (angle > 270.0 && initial_angle < 90.0) ||
        (angle < 90.0 && initial_angle > 270.0) {
        angle
      } else {
        initial_angle
      }
      pending.push((road, adjusted_initial))
    }
  }
  if uturn.eid == @base.SPECIAL_EDGEID {
    raise @base.exception("intersection is missing its reverse edge")
  }
  if uturn.entry_allowed || allowed_uturns == 0 {
    pending.insert(0, (uturn, 0.0))
  }
  pending
  .mut_view()
  .stable_sort_by((lhs, rhs) => {
    if lhs.1 == rhs.1 {
      lhs.0.angle.compare(rhs.0.angle)
    } else {
      lhs.1.compare(rhs.1)
    }
  })
  for index in 1..<pending.length() {
    let current = pending[index - 1].0.angle
    let next = pending[index].0.angle
    if next < current {
      let adjustment = 0.5.min(
        @geo.restrict_angle_to_valid_range(360.0 - current) / 2.0,
      )
      let road = pending[index].0
      pending[index] = (
        {
          ..road,
          angle: @geo.restrict_angle_to_valid_range(current + adjustment),
        },
        pending[index].1,
      )
    }
  }
  let has_uturn = pending.any(entry => {
    entry.0.angle.abs() < 2.220446049250313e-16
  })
  if !has_uturn {
    pending.insert(0, (uturn, 0.0))
  }
  pending.map(entry => entry.0)
}

///|
pub fn get_connected_roads_for_edge_geometries(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  incoming_edge : @model.IntersectionEdge,
  edge_geometries : ArrayView[@model.IntersectionEdgeGeometry],
  merged_edge_ids : ArrayView[@base.EdgeID],
) -> @model.IntersectionView raise @base.Exception {
  let intersection = @model.get_target(graph, incoming_edge.edge)
  let geometries = edge_geometries.to_owned()
  let outgoing = get_outgoing_edges(graph, intersection)
  for geometry in edge_geometries {
    let remote = @model.get_target(graph, geometry.eid)
    let incoming = @model.find_edge(graph, remote, intersection)
    geometries.push({
      eid: incoming,
      initial_bearing: @geo.reverse(geometry.initial_bearing),
      perceived_bearing: @geo.reverse(geometry.perceived_bearing),
      segment_length: geometry.segment_length,
    })
  }
  geometries.sort_by((lhs, rhs) => lhs.eid.compare(rhs.eid))
  convert_to_intersection_view(
    graph,
    node_data_container,
    restriction_map,
    obstacle_nodes,
    geometries[:],
    turn_lanes_data,
    incoming_edge,
    outgoing[:],
    merged_edge_ids,
  )
}

///|
fn get_intersection_outgoing_geometries(
  graph : @model.NodeBasedDynamicGraph,
  compressed_geometries : @model.CompressedEdgeContainer,
  node_coordinates : ArrayView[@geo.Coordinate],
  intersection : @base.NodeID,
  use_close_coordinate : Bool,
) -> Array[@model.IntersectionEdgeGeometry] raise @base.Exception {
  let extractor = CoordinateExtractor::new_from_view(
    graph, compressed_geometries, node_coordinates,
  )
  let mut max_lanes : Byte = 0
  let adjacent = @model.get_adjacent_edge_range(graph, intersection).to_array()
  for edge_index in adjacent {
    let lanes = @model.get_edge_data(graph, edge_index.reinterpret_as_uint()).flags.road_classification.get_number_of_lanes()
    if lanes > max_lanes {
      max_lanes = lanes
    }
  }
  let result : Array[@model.IntersectionEdgeGeometry] = []
  for edge_index in adjacent {
    let edge = edge_index.reinterpret_as_uint()
    let target = @model.get_target(graph, edge)
    let coordinates = extractor.get_coordinates_along_road(
      intersection, edge, false, target,
    )
    let close = extractor.extract_coordinate_at_length(2.0, coordinates[:])
    let initial_bearing = @geo.bearing(coordinates[0], close)
    let perceived = if use_close_coordinate || adjacent.length() <= 2 {
      extractor.get_coordinate_close_to_turn(intersection, edge, false, target)
    } else {
      extractor.get_coordinate_along_road(
        intersection, edge, false, target, max_lanes,
      )
    }
    result.push({
      eid: edge,
      initial_bearing,
      perceived_bearing: @geo.bearing(coordinates[0], perceived),
      segment_length: @geo.get_length(
        coordinates[:],
        @geo.great_circle_distance,
      ),
    })
  }
  result.sort_by((lhs, rhs) => {
    lhs.perceived_bearing.compare(rhs.perceived_bearing)
  })
  result
}

///|
pub fn get_connected_roads(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : ArrayView[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  incoming_edge : @model.IntersectionEdge,
  use_close_coordinate~ : Bool = false,
) -> @model.IntersectionView raise @base.Exception {
  let intersection = @model.get_target(graph, incoming_edge.edge)
  let geometries = get_intersection_outgoing_geometries(
    graph, compressed_geometries, node_coordinates, intersection, use_close_coordinate,
  )
  get_connected_roads_for_edge_geometries(
    graph,
    node_data_container,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    incoming_edge,
    geometries[:],
    ([] : Array[@base.EdgeID])[:],
  )
}

///|
pub fn get_intersection_geometries(
  graph : @model.NodeBasedDynamicGraph,
  compressed_geometries : @model.CompressedEdgeContainer,
  node_coordinates : ArrayView[@geo.Coordinate],
  detector : MergableRoadDetector,
  intersection : @base.NodeID,
) -> (Array[@model.IntersectionEdgeGeometry], Array[@base.EdgeID]) raise @base.Exception {
  let geometries = get_intersection_outgoing_geometries(
    graph, compressed_geometries, node_coordinates, intersection, false,
  )
  let merged_ids : Array[@base.EdgeID] = []
  let merged_flags = Array::make(geometries.length(), false)
  if geometries.length() >= 3 {
    for index in 0..<geometries.length() {
      let next = (index + 1) % geometries.length()
      let previous = (index + geometries.length() - 1) % geometries.length()
      let after_next = (index + 2) % geometries.length()
      let lhs = geometries[index]
      let rhs = geometries[next]
      if detector.is_distinct_from(geometries[previous], lhs) &&
        detector.can_merge_road(intersection, lhs, rhs) &&
        detector.is_distinct_from(rhs, geometries[after_next]) {
        let (_, bearing) = find_merged_bearing(
          graph,
          geometries[:],
          index,
          next,
          false,
        )
        merged_flags[index] = true
        merged_flags[next] = true
        geometries[index] = {
          ..lhs,
          initial_bearing: bearing,
          perceived_bearing: bearing,
        }
        geometries[next] = {
          ..rhs,
          initial_bearing: bearing,
          perceived_bearing: bearing,
        }
        let merged_edge = if @model.get_edge_data(graph, lhs.eid).reversed {
          lhs.eid
        } else {
          rhs.eid
        }
        if !merged_ids.contains(merged_edge) {
          merged_ids.push(merged_edge)
        }
      }
    }
  }
  if geometries.length() >= 2 {
    for index in 0..<geometries.length() {
      let geometry = geometries[index]
      if merged_flags[index] || geometry.segment_length > 30.0 {
        continue
      }
      let neighbor = @model.get_target(graph, geometry.eid)
      let neighbor_geometries = get_intersection_outgoing_geometries(
        graph, compressed_geometries, node_coordinates, neighbor, false,
      )
      let neighbor_count = neighbor_geometries.length()
      if neighbor_count <= 1 {
        continue
      }
      let mut current_index = -1
      for candidate_index in 0..<neighbor_count {
        if @model.get_target(graph, neighbor_geometries[candidate_index].eid) ==
          intersection {
          current_index = candidate_index
          break
        }
      }
      if current_index < 0 {
        continue
      }
      let previous_index = (current_index + neighbor_count - 1) % neighbor_count
      let next_index = (current_index + 1) % neighbor_count
      let previous_mergeable = roads_pair_mergeable(
        detector,
        neighbor_geometries[:],
        neighbor,
        previous_index,
      )
      let current_mergeable = roads_pair_mergeable(
        detector,
        neighbor_geometries[:],
        neighbor,
        current_index,
      )
      if previous_mergeable && !current_mergeable {
        let (use_merged, bearing) = find_merged_bearing(
          graph,
          neighbor_geometries[:],
          previous_index,
          current_index,
          true,
        )
        if use_merged {
          let offset = @geo.angular_deviation(
            bearing,
            neighbor_geometries[current_index].perceived_bearing,
          )
          let adjusted = (geometry.perceived_bearing + 360.0 - offset) % 360.0
          geometries[index] = {
            ..geometry,
            initial_bearing: adjusted,
            perceived_bearing: adjusted,
          }
        }
      } else if current_mergeable && !previous_mergeable {
        let (use_merged, bearing) = find_merged_bearing(
          graph,
          neighbor_geometries[:],
          current_index,
          next_index,
          true,
        )
        if use_merged {
          let offset = @geo.angular_deviation(
            bearing,
            neighbor_geometries[current_index].perceived_bearing,
          )
          let adjusted = (geometry.perceived_bearing + offset) % 360.0
          geometries[index] = {
            ..geometry,
            initial_bearing: adjusted,
            perceived_bearing: adjusted,
          }
        }
      }
    }
  }
  let outgoing_count = geometries.length()
  for index in 0..<outgoing_count {
    let geometry = geometries[index]
    let remote_node = @model.get_target(graph, geometry.eid)
    let incoming = @model.find_edge(graph, remote_node, intersection)
    geometries.push({
      eid: incoming,
      initial_bearing: @geo.reverse(geometry.initial_bearing),
      perceived_bearing: @geo.reverse(geometry.perceived_bearing),
      segment_length: geometry.segment_length,
    })
  }
  geometries.sort_by((lhs, rhs) => lhs.eid.compare(rhs.eid))
  (geometries, merged_ids)
}

///|
fn roads_pair_mergeable(
  detector : MergableRoadDetector,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  intersection : @base.NodeID,
  index : Int32,
) -> Bool raise @base.Exception {
  let count = geometries.length()
  let previous = (index + count - 1) % count
  let next = (index + 1) % count
  let after_next = (index + 2) % count
  detector.is_distinct_from(geometries[previous], geometries[index]) &&
  detector.can_merge_road(intersection, geometries[index], geometries[next]) &&
  detector.is_distinct_from(geometries[next], geometries[after_next])
}

///|
fn find_merged_bearing(
  graph : @model.NodeBasedDynamicGraph,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  lhs_index : Int32,
  rhs_index : Int32,
  neighbor_intersection : Bool,
) -> (Bool, Double) {
  let lhs = geometries[lhs_index]
  let rhs = geometries[rhs_index]
  let lhs_reversed = @model.get_edge_data(graph, lhs.eid).reversed
  let entry = if lhs_reversed { rhs } else { lhs }
  let opposite = closest_opposite_bearing(geometries, entry.perceived_bearing)
  let merged = find_angle_bisector(rhs.perceived_bearing, lhs.perceived_bearing)
  let opposite_angle = @geo.angle_between(opposite, entry.perceived_bearing)
  if @geo.angular_deviation(opposite_angle, @model.STRAIGHT_ANGLE) <
    @model.MAXIMAL_ALLOWED_NO_TURN_DEVIATION {
    return (false, entry.perceived_bearing)
  }
  if neighbor_intersection {
    let lhs_angle = @geo.angle_between(opposite, lhs.perceived_bearing)
    let rhs_angle = @geo.angle_between(opposite, rhs.perceived_bearing)
    let merged_angle = @geo.angle_between(opposite, merged)
    if @geo.angular_deviation(lhs_angle, @model.STRAIGHT_ANGLE) <
      @geo.angular_deviation(merged_angle, @model.STRAIGHT_ANGLE) ||
      @geo.angular_deviation(rhs_angle, @model.STRAIGHT_ANGLE) <
      @geo.angular_deviation(merged_angle, @model.STRAIGHT_ANGLE) {
      return (false, opposite)
    }
  }
  (true, merged)
}

///|
fn closest_opposite_bearing(
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  bearing : Double,
) -> Double {
  let desired = @geo.reverse(bearing)
  let mut closest = geometries[0].perceived_bearing
  let mut closest_distance = @geo.angular_deviation(closest, desired)
  for geometry in geometries {
    let distance = @geo.angular_deviation(geometry.perceived_bearing, desired)
    if distance < closest_distance {
      closest = geometry.perceived_bearing
      closest_distance = distance
    }
  }
  @geo.reverse(closest)
}

///|
fn find_angle_bisector(alpha : Double, beta : Double) -> Double {
  let alpha = alpha * (@math.PI / 180.0)
  let beta = beta * (@math.PI / 180.0)
  let average = 180.0 *
    @math.atan2(
      @math.sin(alpha) + @math.sin(beta),
      @math.cos(alpha) + @math.cos(beta),
    ) *
    (1.0 / @math.PI)
  (average + 360.0) % 360.0
}

///|
fn next_edge_across_degree_two_node(
  graph : @model.NodeBasedDynamicGraph,
  node : @base.NodeID,
  previous_node : @base.NodeID,
) -> @base.EdgeID? {
  let adjacent = @model.get_adjacent_edge_range(graph, node).to_array()
  if adjacent.length() != 2 {
    return None
  }
  let next = if @model.get_target(graph, adjacent[0].reinterpret_as_uint()) ==
    previous_node {
    adjacent[1].reinterpret_as_uint()
  } else if @model.get_target(graph, adjacent[1].reinterpret_as_uint()) ==
    previous_node {
    adjacent[0].reinterpret_as_uint()
  } else {
    return None
  }
  Some(next)
}

///|
pub fn skip_degree_two_nodes(
  graph : @model.NodeBasedDynamicGraph,
  road : @model.IntersectionEdge,
) -> @model.IntersectionEdge {
  let mut current = road
  let starting_node = road.node
  while true {
    let target = @model.get_target(graph, current.edge)
    if target == starting_node {
      return current
    }
    match next_edge_across_degree_two_node(graph, target, current.node) {
      Some(next) => current = { node: target, edge: next, }
      None => return current
    }
  }
  current
}
