// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_discovery.hpp, src/guidance/turn_discovery.cpp

///|
/// Find the incoming edge and intersection view at the start of a short road.
/// On success, the first item is the source node of the incoming edge.
/// Return `None` if the road exceeds 30 metres or the incoming edge cannot be verified.
pub fn find_previous_intersection(
  node_v : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
) -> (@base.NodeID, @base.EdgeID, @model.IntersectionView)? raise @base.Exception {
  let extractor = @intersection.CoordinateExtractor::new(
    node_based_graph, compressed_geometries, node_coordinates,
  )
  let coordinates = extractor.get_forward_coordinates_along_road(
    node_v, via_edge,
  )
  let via_edge_length = @geo.get_length(
    coordinates[:],
    @geo.great_circle_distance,
  )
  let combine_distance_cutoff = 30.0
  if via_edge_length > combine_distance_cutoff {
    return None
  }

  let node_w = @model.get_target(node_based_graph, via_edge)
  let u_turn_at_w = intersection[0].eid
  @base.assertion(
    @model.begin_edges(node_based_graph, node_w).reinterpret_as_uint() <=
    u_turn_at_w &&
    u_turn_at_w <=
    @model.end_edges(node_based_graph, node_w).reinterpret_as_uint(),
    "U-turn edge is outside the adjacency range",
  )
  if @model.get_target(node_based_graph, u_turn_at_w) != node_v {
    return None
  }

  // Walk back from W through V to U using the geometry nearest each turn.
  let reverse_at_v = @intersection.get_connected_roads(
    node_based_graph,
    node_data_container,
    node_coordinates[:],
    compressed_geometries,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    { node: node_w, edge: u_turn_at_w, },
    use_close_coordinate=true,
  )
  guard @model.find_closest_turn(reverse_at_v[:], @model.STRAIGHT_ANGLE)
    is Some(straightmost_index) else {
    return None
  }
  let straightmost = reverse_at_v[straightmost_index]
  if @geo.angular_deviation(straightmost.angle, @model.STRAIGHT_ANGLE) >
    @model.GROUP_ANGLE {
    return None
  }

  let node_u = @model.get_target(node_based_graph, straightmost.eid)
  let reverse_at_u = @intersection.get_connected_roads(
    node_based_graph,
    node_data_container,
    node_coordinates[:],
    compressed_geometries,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    { node: node_v, edge: straightmost.eid, },
    use_close_coordinate=true,
  )
  let previous_edge = reverse_at_u[0].eid
  if @model.get_target(node_based_graph, previous_edge) != node_v {
    return None
  }
  if @model.get_edge_data(node_based_graph, previous_edge).reversed {
    return None
  }

  let previous_intersection = @intersection.get_connected_roads(
    node_based_graph,
    node_data_container,
    node_coordinates[:],
    compressed_geometries,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    { node: node_u, edge: previous_edge, },
    use_close_coordinate=false,
  )
  if @model.find_eid(previous_intersection[:], via_edge) is None {
    return None
  }
  Some((node_u, previous_edge, previous_intersection))
}
