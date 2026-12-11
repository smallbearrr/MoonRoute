// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/mergable_road_detector.hpp, src/extractor/intersection/mergable_road_detector.cpp

///|
pub type MergableRoadData = @model.IntersectionEdgeGeometry

///|
pub struct MergableRoadDetector {
  priv graph : @model.NodeBasedDynamicGraph
  priv node_data_container : @model.EdgeBasedNodeDataContainer
  priv node_coordinates : Array[@geo.Coordinate]
  priv compressed_geometries : @model.CompressedEdgeContainer
  priv restriction_map : @restriction_graph.RestrictionMap
  priv obstacle_nodes : @osm_ext.ObstacleMap
  priv turn_lanes_data : @model.TurnLanesIndexedArray
  priv string_table : @model.StringTable
  priv suffix_table : @model.SuffixTable
  priv coordinate_extractor : CoordinateExtractor
}

///|
pub fn MergableRoadDetector::new(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  string_table : @model.StringTable,
  suffix_table : @model.SuffixTable,
) -> MergableRoadDetector {
  {
    graph,
    node_data_container,
    node_coordinates,
    compressed_geometries,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    string_table,
    suffix_table,
    coordinate_extractor: CoordinateExtractor::new(
      graph, compressed_geometries, node_coordinates,
    ),
  }
}

///|
pub fn MergableRoadDetector::is_distinct_from(
  self : MergableRoadDetector,
  lhs : MergableRoadData,
  rhs : MergableRoadData,
) -> Bool {
  if @geo.angular_deviation(lhs.perceived_bearing, rhs.perceived_bearing) >
    @model.MERGABLE_ANGLE_DIFFERENCE {
    return true
  }
  let lhs_name = self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, lhs.eid).annotation_data,
    ).string_view_id
  let rhs_name = self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, rhs.eid).annotation_data,
    ).string_view_id
  !have_identical_names(
    lhs_name,
    rhs_name,
    self.string_table,
    self.suffix_table,
  )
}

///|
pub fn MergableRoadDetector::can_merge_road(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  lhs : MergableRoadData,
  rhs : MergableRoadData,
) -> Bool raise @base.Exception {
  if @geo.angular_deviation(lhs.perceived_bearing, rhs.perceived_bearing) >
    @model.MERGABLE_ANGLE_DIFFERENCE {
    return false
  }
  let lhs_edge = @model.get_edge_data(self.graph, lhs.eid)
  let rhs_edge = @model.get_edge_data(self.graph, rhs.eid)
  let lhs_annotation = self.node_data_container.get_annotation(
    lhs_edge.annotation_data,
  )
  let rhs_annotation = self.node_data_container.get_annotation(
    rhs_edge.annotation_data,
  )
  if lhs_edge.reversed == rhs_edge.reversed ||
    lhs_edge.flags.roundabout ||
    rhs_edge.flags.roundabout ||
    lhs_edge.flags.road_classification != rhs_edge.flags.road_classification ||
    lhs_annotation.travel_mode != rhs_annotation.travel_mode ||
    !have_identical_names(
      lhs_annotation.string_view_id,
      rhs_annotation.string_view_id,
      self.string_table,
      self.suffix_table,
    ) {
    return false
  }
  let lhs_target = @model.get_target(self.graph, lhs.eid)
  let rhs_target = @model.get_target(self.graph, rhs.eid)
  if lhs_target == intersection_node || rhs_target == intersection_node {
    return false
  }
  let lhs_end = skip_degree_two_nodes(self.graph, {
    node: intersection_node,
    edge: lhs.eid,
  })
  let rhs_end = skip_degree_two_nodes(self.graph, {
    node: intersection_node,
    edge: rhs.eid,
  })
  if @model.get_target(self.graph, lhs_end.edge) == intersection_node ||
    @model.get_target(self.graph, rhs_end.edge) == intersection_node {
    return false
  }
  if self.is_traffic_island(intersection_node, lhs, rhs) {
    return true
  }
  if self.is_link_road(intersection_node, lhs) ||
    self.is_link_road(intersection_node, rhs) {
    return false
  }
  if self.is_narrow_triangle(intersection_node, lhs, rhs) {
    return true
  }
  let (lhs_length, lhs_coordinates) = self.get_coordinates_along_way(
    intersection_node,
    lhs,
    lhs.perceived_bearing,
    stop_on_ambiguous_turns=true,
  )
  if lhs_length <= 40.0 {
    return false
  }
  let (rhs_length, rhs_coordinates) = self.get_coordinates_along_way(
    intersection_node,
    rhs,
    lhs.perceived_bearing,
    stop_on_ambiguous_turns=true,
  )
  if rhs_length <= 40.0 {
    return false
  }
  let connect_again = lhs_coordinates[lhs_coordinates.length() - 1] ==
    rhs_coordinates[rhs_coordinates.length() - 1]
  let mut lhs_samples = self.coordinate_extractor.sample_coordinates(
    lhs_coordinates[:],
    120.0,
    5.0,
  )
  let mut rhs_samples = self.coordinate_extractor.sample_coordinates(
    rhs_coordinates[:],
    120.0,
    5.0,
  )
  if !connect_again {
    lhs_samples = lhs_samples[lhs_samples.length() / 3:].to_owned()
    rhs_samples = rhs_samples[rhs_samples.length() / 3:].to_owned()
  }
  if !@geo.are_parallel(lhs_samples[:], rhs_samples[:]) {
    return false
  }
  let distance_lhs_to_rhs = @geo.find_closest_distance_to_coordinates(
    lhs_samples[lhs_samples.length() / 2],
    rhs_samples[:],
  )
  let distance_rhs_to_lhs = @geo.find_closest_distance_to_coordinates(
    rhs_samples[rhs_samples.length() / 2],
    lhs_samples[:],
  )
  let distance_between_roads = distance_lhs_to_rhs.min(distance_rhs_to_lhs)
  let lhs_lanes = lhs_edge.flags.road_classification
    .get_number_of_lanes()
    .to_int()
    .max(1)
  let rhs_lanes = rhs_edge.flags.road_classification
    .get_number_of_lanes()
    .to_int()
    .max(1)
  distance_between_roads <=
  0.5 * (lhs_lanes + rhs_lanes).to_double() * @model.ASSUMED_LANE_WIDTH + 12.0 &&
  !self.is_circular_shape(intersection_node, lhs, rhs)
}

///|
fn MergableRoadDetector::get_coordinates_along_way(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  road : MergableRoadData,
  initial_bearing : Double,
  stop_on_ambiguous_turns~ : Bool,
) -> (Double, Array[@geo.Coordinate]) raise @base.Exception {
  let walker = NodeBasedGraphWalker::new(
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  let accumulator = LengthLimitedCoordinateAccumulator::new(
    self.coordinate_extractor,
    120.0,
  )
  let selector = SelectStraightmostRoadByNameAndOnlyChoice::new(
    self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, road.eid).annotation_data,
    ).string_view_id,
    initial_bearing,
    false,
    stop_on_ambiguous_turns,
  )
  ignore(
    walker.traverse_road(intersection_node, road.eid, accumulator, selector),
  )
  (accumulator.accumulated_length, accumulator.coordinates)
}

///|
fn MergableRoadDetector::is_narrow_triangle(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  lhs : MergableRoadData,
  rhs : MergableRoadData,
) -> Bool raise @base.Exception {
  let walker = NodeBasedGraphWalker::new(
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  let left = IntersectionFinderAccumulator::new(
    5,
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  let right = IntersectionFinderAccumulator::new(
    5,
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  let desired_name = self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, lhs.eid).annotation_data,
    ).string_view_id
  let selector = SelectStraightmostRoadByNameAndOnlyChoice::new(
    desired_name,
    lhs.perceived_bearing,
    false,
    false,
  )
  ignore(walker.traverse_road(intersection_node, lhs.eid, left, selector))
  if !left.intersection.is_empty() &&
    @geo.angular_deviation(
      left.intersection[closest_turn_index(
        left.intersection,
        @model.ORTHOGONAL_ANGLE,
      )].angle,
      @model.ORTHOGONAL_ANGLE,
    ) >
    @model.NARROW_TURN_ANGLE {
    let straight_index = closest_turn_index(
      left.intersection,
      @model.STRAIGHT_ANGLE,
    )
    ignore(
      walker.traverse_road(
        @model.get_target(self.graph, left.via_edge_id),
        left.intersection[straight_index].eid,
        left,
        selector,
      ),
    )
  }
  let left_target = @model.get_target(self.graph, left.via_edge_id)
  let distance_to_triangle = @geo.great_circle_distance(
    self.node_coordinates[intersection_node.reinterpret_as_int()],
    self.node_coordinates[left_target.reinterpret_as_int()],
  )
  if distance_to_triangle > 80.0 {
    return false
  }
  ignore(walker.traverse_road(intersection_node, rhs.eid, right, selector))
  if !right.intersection.is_empty() &&
    @geo.angular_deviation(
      right.intersection[closest_turn_index(right.intersection, 270.0)].angle,
      270.0,
    ) >
    @model.NARROW_TURN_ANGLE {
    let straight_index = closest_turn_index(
      right.intersection,
      @model.STRAIGHT_ANGLE,
    )
    ignore(
      walker.traverse_road(
        @model.get_target(self.graph, right.via_edge_id),
        right.intersection[straight_index].eid,
        right,
        selector,
      ),
    )
  }
  if left.intersection.is_empty() || right.intersection.is_empty() {
    return false
  }
  let connector_index = closest_turn_index(
    left.intersection,
    @model.ORTHOGONAL_ANGLE,
  )
  let connector = left.intersection[connector_index]
  if @geo.angular_deviation(connector.angle, @model.ORTHOGONAL_ANGLE) >
    @model.NARROW_TURN_ANGLE {
    return false
  }
  let lhs_lanes = @model.get_edge_data(self.graph, lhs.eid).flags.road_classification
    .get_number_of_lanes()
    .to_int()
    .max(1)
  let rhs_lanes = @model.get_edge_data(self.graph, rhs.eid).flags.road_classification
    .get_number_of_lanes()
    .to_int()
    .max(1)
  let assumed_width = (lhs_lanes + rhs_lanes).to_double() *
    @model.ASSUMED_LANE_WIDTH
  let right_target = @model.get_target(self.graph, right.via_edge_id)
  let corner_distance = @geo.great_circle_distance(
    self.node_coordinates[left_target.reinterpret_as_int()],
    self.node_coordinates[right_target.reinterpret_as_int()],
  )
  if corner_distance > assumed_width + 10.0 {
    return false
  }
  let connect = IntersectionFinderAccumulator::new(
    5,
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  ignore(walker.traverse_road(left_target, connector.eid, connect, selector))
  @model.get_target(self.graph, connect.via_edge_id) == right_target
}

///|
fn MergableRoadDetector::is_traffic_island(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  lhs : MergableRoadData,
  rhs : MergableRoadData,
) -> Bool {
  let left_connection = skip_degree_two_nodes(self.graph, {
    node: intersection_node,
    edge: lhs.eid,
  })
  let right_connection = skip_degree_two_nodes(self.graph, {
    node: intersection_node,
    edge: rhs.eid,
  })
  let candidate = @model.get_target(self.graph, left_connection.edge)
  if candidate != @model.get_target(self.graph, right_connection.edge) ||
    candidate == intersection_node {
    return false
  }
  let source_is_three = self.all_same_name_and_degree_three(intersection_node)
  let target_is_three = self.all_same_name_and_degree_three(candidate)
  if !source_is_three && !target_is_three {
    return false
  }
  let distance = @geo.great_circle_distance(
    self.node_coordinates[intersection_node.reinterpret_as_int()],
    self.node_coordinates[candidate.reinterpret_as_int()],
  )
  if source_is_three && target_is_three {
    distance < 30.0
  } else {
    distance < 15.0
  }
}

///|
fn MergableRoadDetector::all_same_name_and_degree_three(
  self : MergableRoadDetector,
  node : @base.NodeID,
) -> Bool {
  if @model.get_out_degree(self.graph, node) != 3 {
    return false
  }
  let adjacent = @model.get_adjacent_edge_range(self.graph, node).to_array()
  let first_name = self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, adjacent[0].reinterpret_as_uint()).annotation_data,
    ).string_view_id
  for edge_index in adjacent {
    let name = self.node_data_container.get_annotation(
        @model.get_edge_data(self.graph, edge_index.reinterpret_as_uint()).annotation_data,
      ).string_view_id
    if !self.names_compatible_for_traffic_island(first_name, name) {
      return false
    }
  }
  true
}

///|
fn MergableRoadDetector::names_compatible_for_traffic_island(
  self : MergableRoadDetector,
  lhs : @base.StringViewID,
  rhs : @base.StringViewID,
) -> Bool {
  if self.string_table.get_name_for_id(lhs).is_empty() &&
    self.string_table.get_name_for_id(rhs).is_empty() {
    return false
  }
  !@model.requires_name_announced_for_ids(
    lhs,
    rhs,
    self.string_table,
    self.suffix_table,
  ) ||
  !@model.requires_name_announced_for_ids(
    rhs,
    lhs,
    self.string_table,
    self.suffix_table,
  )
}

///|
fn MergableRoadDetector::is_link_road(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  road : MergableRoadData,
) -> Bool raise @base.Exception {
  let next_road = skip_degree_two_nodes(self.graph, {
    node: intersection_node,
    edge: road.eid,
  })
  let intersection = get_connected_roads(
    self.graph,
    self.node_data_container,
    self.node_coordinates[:],
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
    next_road,
    use_close_coordinate=false,
  )
  let desired_name = self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, road.eid).annotation_data,
    ).string_view_id
  if self.string_table.get_name_for_id(desired_name).is_empty() {
    return false
  }
  let continuing_index = @model.find_closest_turn_filtered(
    intersection[:],
    @model.STRAIGHT_ANGLE,
    candidate => {
      let candidate_name = self.node_data_container.get_annotation(
          @model.get_edge_data(self.graph, candidate.eid).annotation_data,
        ).string_view_id
      self.string_table.get_name_for_id(candidate_name).is_empty() ||
      @model.requires_name_announced_for_ids(
        desired_name,
        candidate_name,
        self.string_table,
        self.suffix_table,
      ) ||
      @model.requires_name_announced_for_ids(
        candidate_name,
        desired_name,
        self.string_table,
        self.suffix_table,
      )
    },
  )
  let index = match continuing_index {
    Some(index) => index
    None => return false
  }
  let continuing = intersection[index]
  let opposite_index = closest_turn_index(
    intersection,
    @geo.restrict_angle_to_valid_range(continuing.angle + @model.STRAIGHT_ANGLE),
  )
  let opposite = intersection[opposite_index]
  if @model.get_target(self.graph, opposite.eid) == next_road.node {
    return false
  }
  if @geo.angular_deviation(
      @geo.angular_deviation(continuing.angle, @model.STRAIGHT_ANGLE),
      @geo.angular_deviation(opposite.angle, 0.0),
    ) <
    @model.FUZZY_ANGLE_DIFFERENCE {
    return false
  }
  let same_side = @geo.angular_deviation(opposite.angle, continuing.angle) >=
    @model.STRAIGHT_ANGLE - @model.FUZZY_ANGLE_DIFFERENCE
  let continuing_data = @model.get_edge_data(self.graph, continuing.eid)
  let opposite_data = @model.get_edge_data(self.graph, opposite.eid)
  same_side &&
  continuing_data.reversed == opposite_data.reversed &&
  self.edge_data_supports_merge(continuing_data, opposite_data)
}

///|
fn MergableRoadDetector::edge_data_supports_merge(
  self : MergableRoadDetector,
  lhs : @model.NodeBasedEdgeData,
  rhs : @model.NodeBasedEdgeData,
) -> Bool {
  if lhs.flags.roundabout ||
    rhs.flags.roundabout ||
    lhs.flags.road_classification != rhs.flags.road_classification {
    return false
  }
  let lhs_annotation = self.node_data_container.get_annotation(
    lhs.annotation_data,
  )
  let rhs_annotation = self.node_data_container.get_annotation(
    rhs.annotation_data,
  )
  lhs_annotation.travel_mode == rhs_annotation.travel_mode &&
  have_identical_names(
    lhs_annotation.string_view_id,
    rhs_annotation.string_view_id,
    self.string_table,
    self.suffix_table,
  )
}

///|
fn MergableRoadDetector::is_circular_shape(
  self : MergableRoadDetector,
  intersection_node : @base.NodeID,
  lhs : MergableRoadData,
  rhs : MergableRoadData,
) -> Bool raise @base.Exception {
  let walker = NodeBasedGraphWalker::new(
    self.graph,
    self.node_data_container,
    self.node_coordinates,
    self.compressed_geometries,
    self.restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
  )
  let left_accumulator = LengthLimitedCoordinateAccumulator::new(
    self.coordinate_extractor,
    120.0,
  )
  let right_accumulator = LengthLimitedCoordinateAccumulator::new(
    self.coordinate_extractor,
    120.0,
  )
  let left_selector = SelectStraightmostRoadByNameAndOnlyChoice::new(
    self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, lhs.eid).annotation_data,
    ).string_view_id,
    lhs.perceived_bearing,
    false,
    false,
  )
  let right_selector = SelectStraightmostRoadByNameAndOnlyChoice::new(
    self.node_data_container.get_annotation(
      @model.get_edge_data(self.graph, rhs.eid).annotation_data,
    ).string_view_id,
    lhs.perceived_bearing,
    false,
    false,
  )
  ignore(
    walker.traverse_road(
      intersection_node,
      lhs.eid,
      left_accumulator,
      left_selector,
    ),
  )
  ignore(
    walker.traverse_road(
      intersection_node,
      rhs.eid,
      right_accumulator,
      right_selector,
    ),
  )
  let left = left_accumulator.coordinates
  let right = right_accumulator.coordinates
  if left.is_empty() ||
    right.is_empty() ||
    left[left.length() - 1] != right[right.length() - 1] ||
    left[0] != left[left.length() - 1] {
    return false
  }
  let perimeter = left_accumulator.accumulated_length
  if perimeter == 0.0 {
    return false
  }
  let ratio = @geo.compute_area(left[:]).abs() / (perimeter * perimeter)
  ratio >= 0.85 / (4.0 * @math.PI)
}
