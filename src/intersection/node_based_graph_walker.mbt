// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/node_based_graph_walker.hpp, src/extractor/intersection/node_based_graph_walker.cpp

///|
pub(open) trait RoadAccumulator {
  fn terminate(Self) -> Bool
  fn update(Self, @base.NodeID, @base.EdgeID, @base.NodeID) -> Unit raise @base.Exception
}

///|
pub(open) trait RoadSelector {
  fn select(
    Self,
    @base.NodeID,
    @base.EdgeID,
    @model.IntersectionView,
    @model.NodeBasedDynamicGraph,
    @model.EdgeBasedNodeDataContainer,
  ) -> @base.EdgeID?
}

///|
pub struct NodeBasedGraphWalker {
  priv graph : @model.NodeBasedDynamicGraph
  priv node_data_container : @model.EdgeBasedNodeDataContainer
  priv node_coordinates : Array[@geo.Coordinate]
  priv compressed_geometries : @model.CompressedEdgeContainer
  priv restriction_map : @restriction_graph.RestrictionMap
  priv obstacle_nodes : @osm_ext.ObstacleMap
  priv turn_lanes_data : @model.TurnLanesIndexedArray
}

///|
pub fn NodeBasedGraphWalker::new(
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
) -> NodeBasedGraphWalker {
  {
    graph,
    node_data_container,
    node_coordinates,
    compressed_geometries,
    restriction_map,
    obstacle_nodes,
    turn_lanes_data,
  }
}

///|
pub fn[A : RoadAccumulator, S : RoadSelector] NodeBasedGraphWalker::traverse_road(
  self : NodeBasedGraphWalker,
  starting_at_node_id : @base.NodeID,
  following_edge_id : @base.EdgeID,
  accumulator : A,
  selector : S,
) -> (@base.NodeID, @base.EdgeID)? raise @base.Exception {
  let mut current_node = starting_at_node_id
  let mut current_edge = following_edge_id
  let stop_node = starting_at_node_id
  for _ in 0..<1000 {
    let target = @model.get_target(self.graph, current_edge)
    RoadAccumulator::update(accumulator, current_node, current_edge, target)
    if target == stop_node {
      return None
    }
    let intersection = get_connected_roads(
      self.graph,
      self.node_data_container,
      self.node_coordinates[:],
      self.compressed_geometries,
      self.restriction_map,
      self.obstacle_nodes,
      self.turn_lanes_data,
      { node: current_node, edge: current_edge, },
      use_close_coordinate=true,
    )
    if intersection.length() <= 1 {
      return None
    }
    let next_edge = RoadSelector::select(
      selector,
      current_node,
      current_edge,
      intersection,
      self.graph,
      self.node_data_container,
    )
    match next_edge {
      None => return None
      Some(edge) => {
        if RoadAccumulator::terminate(accumulator) {
          return Some((current_node, current_edge))
        }
        current_node = target
        current_edge = edge
      }
    }
  }
  None
}

///|
pub struct LengthLimitedCoordinateAccumulator {
  mut accumulated_length : Double
  mut coordinates : Array[@geo.Coordinate]
  priv coordinate_extractor : CoordinateExtractor
  priv max_length : Double
}

///|
pub fn LengthLimitedCoordinateAccumulator::new(
  coordinate_extractor : CoordinateExtractor,
  max_length : Double,
) -> LengthLimitedCoordinateAccumulator {
  {
    accumulated_length: 0.0,
    coordinates: [],
    coordinate_extractor,
    max_length,
  }
}

///|
/// Replace the coordinate buffer with an independent copy.
pub fn LengthLimitedCoordinateAccumulator::set_coordinates(
  self : LengthLimitedCoordinateAccumulator,
  coordinates : Array[@geo.Coordinate],
) -> Unit {
  self.coordinates = coordinates.copy()
}

///|
pub fn LengthLimitedCoordinateAccumulator::set_accumulated_length(
  self : LengthLimitedCoordinateAccumulator,
  accumulated_length : Double,
) -> Unit {
  self.accumulated_length = accumulated_length
}

///|
pub impl RoadAccumulator for LengthLimitedCoordinateAccumulator with fn terminate(
  self,
) {
  self.accumulated_length >= self.max_length
}

///|
pub impl RoadAccumulator for LengthLimitedCoordinateAccumulator with fn update(
  self,
  from_node,
  via_edge,
  _to_node,
) {
  let mut current = self.coordinate_extractor.get_forward_coordinates_along_road(
    from_node, via_edge,
  )
  let length = @geo.get_length(current[:], @geo.great_circle_distance)
  if length + self.accumulated_length > self.max_length {
    current = self.coordinate_extractor.trim_coordinates_to_length(
      current[:],
      self.max_length - self.accumulated_length,
    )
  }
  for coordinate in current {
    self.coordinates.push(coordinate)
  }
  self.accumulated_length = (self.accumulated_length + length).min(
    self.max_length,
  )
}

///|
pub struct SelectRoadByNameOnlyChoiceAndStraightness {
  priv desired_name_id : @base.StringViewID
  priv requires_entry : Bool
}

///|
pub fn SelectRoadByNameOnlyChoiceAndStraightness::new(
  desired_name_id : @base.StringViewID,
  requires_entry : Bool,
) -> SelectRoadByNameOnlyChoiceAndStraightness {
  { desired_name_id, requires_entry, }
}

///|
pub impl RoadSelector for SelectRoadByNameOnlyChoiceAndStraightness with fn select(
  self,
  _nid,
  _via_edge_id,
  intersection,
  graph,
  node_data_container,
) {
  if intersection.length() <= 1 {
    return None
  }
  let mut best = 1
  let mut best_score = road_selection_score(
    intersection[1],
    self.desired_name_id,
    self.requires_entry,
    graph,
    node_data_container,
  )
  for index in 2..<intersection.length() {
    let score = road_selection_score(
      intersection[index],
      self.desired_name_id,
      self.requires_entry,
      graph,
      node_data_container,
    )
    if score < best_score {
      best = index
      best_score = score
    }
  }
  if self.requires_entry && !intersection[best].entry_allowed {
    None
  } else {
    Some(intersection[best].eid)
  }
}

///|
pub struct SelectStraightmostRoadByNameAndOnlyChoice {
  priv desired_name_id : @base.StringViewID
  priv initial_bearing : Double
  priv requires_entry : Bool
  priv stop_on_ambiguous_turns : Bool
}

///|
pub fn SelectStraightmostRoadByNameAndOnlyChoice::new(
  desired_name_id : @base.StringViewID,
  initial_bearing : Double,
  requires_entry : Bool,
  stop_on_ambiguous_turns : Bool,
) -> SelectStraightmostRoadByNameAndOnlyChoice {
  { desired_name_id, initial_bearing, requires_entry, stop_on_ambiguous_turns, }
}

///|
pub impl RoadSelector for SelectStraightmostRoadByNameAndOnlyChoice with fn select(
  self,
  _nid,
  _via_edge_id,
  intersection,
  graph,
  node_data_container,
) {
  if intersection.length() <= 1 {
    return None
  }
  let mut desired_count = 0
  for road in intersection {
    if road_name_id(road, graph, node_data_container) == self.desired_name_id {
      desired_count += 1
    }
  }
  if desired_count > 2 {
    return None
  }
  let mut best = 1
  let mut best_score = road_selection_score(
    intersection[1],
    self.desired_name_id,
    self.requires_entry,
    graph,
    node_data_container,
  )
  for index in 2..<intersection.length() {
    let score = road_selection_score(
      intersection[index],
      self.desired_name_id,
      self.requires_entry,
      graph,
      node_data_container,
    )
    if score < best_score {
      best = index
      best_score = score
    }
  }
  let road = intersection[best]
  if self.requires_entry && !road.entry_allowed {
    return None
  }
  let straight = @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE)
  let valid_angle = (
      intersection.length() == 2 ||
      best == closest_turn_index(intersection, @model.STRAIGHT_ANGLE)
    ) &&
    straight < @model.NARROW_TURN_ANGLE &&
    @geo.angular_deviation(self.initial_bearing, road.perceived_bearing) <
    @model.NARROW_TURN_ANGLE
  if valid_angle {
    return Some(road.eid)
  }
  let same_name_only_choice = desired_count <= 2 &&
    road_name_id(road, graph, node_data_container) == self.desired_name_id &&
    @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE) < 100.0
  if self.stop_on_ambiguous_turns && straight > @model.GROUP_ANGLE {
    let opposite = closest_turn_index(
      intersection,
      @geo.restrict_angle_to_valid_range(road.angle + @model.STRAIGHT_ANGLE),
    )
    let opposite_deviation = @geo.angular_deviation(
      road.angle,
      intersection[opposite].angle,
    )
    if opposite_deviation > 180.0 - @model.FUZZY_ANGLE_DIFFERENCE {
      return None
    }
    let closest_straight = closest_turn_index(
      intersection,
      @model.STRAIGHT_ANGLE,
    )
    if @geo.angular_deviation(
        intersection[closest_straight].angle,
        @model.STRAIGHT_ANGLE,
      ) <
      @model.FUZZY_ANGLE_DIFFERENCE {
      return None
    }
  }
  if same_name_only_choice {
    Some(road.eid)
  } else {
    None
  }
}

///|
fn road_name_id(
  road : @model.IntersectionViewData,
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
) -> @base.StringViewID {
  node_data_container.get_annotation(
    @model.get_edge_data(graph, road.eid).annotation_data,
  ).string_view_id
}

///|
fn road_selection_score(
  road : @model.IntersectionViewData,
  desired_name_id : @base.StringViewID,
  requires_entry : Bool,
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
) -> Double {
  let entry_penalty = if requires_entry && !road.entry_allowed {
    360.0
  } else {
    0.0
  }
  let name_penalty = if road_name_id(road, graph, node_data_container) !=
    desired_name_id {
    180.0
  } else {
    0.0
  }
  entry_penalty +
  name_penalty +
  @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE)
}

///|
fn closest_turn_index(
  intersection : Array[@model.IntersectionViewData],
  angle : Double,
) -> Int32 {
  let mut best = 0
  let mut best_deviation = @geo.angular_deviation(intersection[0].angle, angle)
  for index in 1..<intersection.length() {
    let deviation = @geo.angular_deviation(intersection[index].angle, angle)
    if deviation < best_deviation {
      best = index
      best_deviation = deviation
    }
  }
  best
}

///|
pub(all) struct SkipObstacleRoadSelector {}

///|
pub impl RoadSelector for SkipObstacleRoadSelector with fn select(
  _,
  _nid,
  _via_edge_id,
  intersection,
  _graph,
  _node_data_container,
) {
  if intersection.length() == 2 {
    Some(intersection[1].eid)
  } else {
    None
  }
}

///|
pub struct IntersectionFinderAccumulator {
  mut hops : Byte
  hop_limit : Byte
  mut nid : @base.NodeID
  mut via_edge_id : @base.EdgeID
  mut intersection : @model.IntersectionView
  priv walker : NodeBasedGraphWalker
}

///|
pub fn IntersectionFinderAccumulator::new(
  hop_limit : Byte,
  graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
) -> IntersectionFinderAccumulator {
  {
    hops: 0,
    hop_limit,
    nid: 0,
    via_edge_id: 0,
    intersection: [],
    walker: NodeBasedGraphWalker::new(
      graph, node_data_container, node_coordinates, compressed_geometries, restriction_map,
      obstacle_nodes, turn_lanes_data,
    ),
  }
}

///|
pub fn IntersectionFinderAccumulator::set_hops(
  self : IntersectionFinderAccumulator,
  hops : Byte,
) -> Unit {
  self.hops = hops
}

///|
pub fn IntersectionFinderAccumulator::set_nid(
  self : IntersectionFinderAccumulator,
  nid : @base.NodeID,
) -> Unit {
  self.nid = nid
}

///|
pub fn IntersectionFinderAccumulator::set_via_edge_id(
  self : IntersectionFinderAccumulator,
  via_edge_id : @base.EdgeID,
) -> Unit {
  self.via_edge_id = via_edge_id
}

///|
/// Replace the stored intersection with an independent copy.
pub fn IntersectionFinderAccumulator::set_intersection(
  self : IntersectionFinderAccumulator,
  intersection : @model.IntersectionView,
) -> Unit {
  self.intersection = intersection.copy()
}

///|
pub impl RoadAccumulator for IntersectionFinderAccumulator with fn terminate(
  self,
) {
  if self.intersection.length() > 2 || self.hops == self.hop_limit {
    self.hops = 0
    true
  } else {
    false
  }
}

///|
pub impl RoadAccumulator for IntersectionFinderAccumulator with fn update(
  self,
  from_node,
  via_edge,
  _to_node,
) {
  self.hops += 1
  self.nid = from_node
  self.via_edge_id = via_edge
  self.intersection = get_connected_roads(
    self.walker.graph,
    self.walker.node_data_container,
    self.walker.node_coordinates[:],
    self.walker.compressed_geometries,
    self.walker.restriction_map,
    self.walker.obstacle_nodes,
    self.walker.turn_lanes_data,
    { node: from_node, edge: via_edge, },
    use_close_coordinate=true,
  )
}

///|
pub(all) struct DistanceToNextIntersectionAccumulator {
  extractor : CoordinateExtractor
  graph : @model.NodeBasedDynamicGraph
  threshold : Double
  mut too_far_away : Bool
  mut distance : Double
}

///|
pub fn DistanceToNextIntersectionAccumulator::new(
  extractor : CoordinateExtractor,
  graph : @model.NodeBasedDynamicGraph,
  threshold : Double,
) -> DistanceToNextIntersectionAccumulator {
  { extractor, graph, threshold, too_far_away: false, distance: 0.0, }
}

///|
pub impl RoadAccumulator for DistanceToNextIntersectionAccumulator with fn terminate(
  self,
) {
  if self.distance > self.threshold {
    self.too_far_away = true
    true
  } else {
    false
  }
}

///|
pub impl RoadAccumulator for DistanceToNextIntersectionAccumulator with fn update(
  self,
  from_node,
  via_edge,
  _to_node,
) {
  let coordinates = self.extractor.get_forward_coordinates_along_road(
    from_node, via_edge,
  )
  self.distance += @geo.get_length(coordinates[:], @geo.great_circle_distance)
}
