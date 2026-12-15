// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_lane_handler.hpp, src/guidance/turn_lane_handler.cpp
// Original copyright notice retained below.

///|
pub using @model {type LaneDataVector}

///|
priv enum TurnLaneScenario {
  Simple(@base.LaneDescriptionID, LaneDataVector)
  PartitionLocal(@base.LaneDescriptionID, LaneDataVector)
  SimplePrevious(@base.LaneDescriptionID, LaneDataVector)
  PartitionPrevious(@base.LaneDescriptionID, LaneDataVector)
  Sliproad(@base.LaneDescriptionID, LaneDataVector, @model.Intersection)
  Merge
  NoLanes
  Invalid
  Unknown
}

///|
pub struct TurnLaneHandler {
  priv node_based_graph : @model.NodeBasedDynamicGraph
  priv node_data_container : @model.EdgeBasedNodeDataContainer
  priv node_coordinates : Array[@geo.Coordinate]
  priv compressed_geometries : @model.CompressedEdgeContainer
  priv node_restriction_map : @restriction_graph.RestrictionMap
  priv obstacle_nodes : @osm_ext.ObstacleMap
  priv turn_lanes_data : @model.TurnLanesIndexedArray
  priv turn_lane_offsets : Array[UInt32]
  priv turn_lane_masks : Array[@model.Mask]
  priv intern_description : (Array[UInt16]) -> @base.LaneDescriptionID
  priv turn_analysis : TurnAnalysis
  priv intern_lane : (@model.LaneTupleIdPair) -> @base.LaneDataID
  priv mut count_handled : UInt64
  priv mut count_called : UInt64
  priv mut closed : Bool
}

///|
pub fn TurnLaneHandler::new(
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  node_restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  lane_description_map : @model.LaneDescriptionMap,
  turn_analysis : TurnAnalysis,
  id_map : @model.LaneDataIdMap,
) -> TurnLaneHandler {
  {
    node_based_graph,
    node_data_container,
    node_coordinates,
    compressed_geometries,
    node_restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    turn_lane_offsets: turn_lanes_data.offsets.copy(),
    turn_lane_masks: turn_lanes_data.masks.copy(),
    intern_description: masks => {
      lane_description_map.concurrent_find_or_add(masks).to_uint16()
    },
    turn_analysis,
    intern_lane: key => find_or_add_lane_data_id(id_map, key),
    count_handled: 0UL,
    count_called: 0UL,
    closed: false,
  }
}

///|
/// Emits the lane assignment summary once. Use with `defer` for a scoped handler.
pub fn TurnLaneHandler::close(self : TurnLaneHandler) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  let handled = self.count_handled
  let called = self.count_called
  let percent = (handled * 100UL).to_double() / called.to_double()
  @base.Log::new(@base.LogInfo)
  .write("Handled: \{handled} of \{called} lanes: \{percent} %.")
  .flush()
}

///|
/// Assigns lanes to a copy of the intersection and its roads.
pub fn TurnLaneHandler::assign_turn_lanes(
  self : TurnLaneHandler,
  at : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> @model.Intersection raise @base.Exception {
  let intersection = intersection.map(road => { ..road, })
  if intersection.length() == 1 {
    return intersection
  }

  let scenario = self.deduce_scenario(at, via_edge, intersection)
  if scenario is NoLanes {
    return intersection
  }
  self.count_called += 1UL

  match scenario {
    Simple(id, lanes)
    | PartitionLocal(id, lanes)
    | SimplePrevious(id, lanes)
    | PartitionPrevious(id, lanes) =>
      self.simple_match_tuples_to_turns(
        intersection,
        handle_none_value_at_simple_turn(lanes, intersection),
        id,
      )
    Sliproad(id, lanes, previous) =>
      self.handle_sliproad_turn(intersection, id, lanes, previous)
    Merge | NoLanes | Invalid | Unknown => intersection
  }
}

///|
fn TurnLaneHandler::deduce_scenario(
  self : TurnLaneHandler,
  at : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> TurnLaneScenario raise @base.Exception {
  if self.node_based_graph.get_edge_data(via_edge).flags.roundabout ||
    intersection.any(road => @model.hasRoundaboutType(road.instruction)) ||
    intersection.length() == 1 {
    return NoLanes
  }

  let (lane_description_id, lane_data) = self.extract_lane_data(via_edge)
  // A short continuation can repeat the same lane description at the actual turn.
  if intersection.length() == 2 &&
    lane_description_id != @base.INVALID_LANE_DESCRIPTIONID &&
    lane_description_id == self.lane_description_id(intersection[1].eid) &&
    @geo.angular_deviation(intersection[1].angle, @model.STRAIGHT_ANGLE) <
    @model.FUZZY_ANGLE_DIFFERENCE {
    return NoLanes
  }
  if lane_description_id != @base.INVALID_LANE_DESCRIPTIONID {
    if lane_data.is_empty() {
      return Invalid
    }
    if lane_data.length() == 1 && lane_data[0].tag == @model.none {
      return NoLanes
    }
  }

  let previous = if find_previous_intersection(
      at,
      via_edge,
      intersection,
      self.node_based_graph,
      self.node_data_container,
      self.node_coordinates,
      self.compressed_geometries,
      self.node_restriction_map,
      self.obstacle_nodes,
      self.turn_lanes_data,
    )
    is Some((previous_node, previous_edge, previous_view)) {
    let (previous_id, previous_lanes) = self.extract_lane_data(previous_edge)
    let previous_intersection = self.turn_analysis.assign_turn_types(
      previous_node,
      previous_edge,
      previous_view[:],
    )
    for index, road in previous_intersection {
      if road.instruction.type_ == @model.Sliproad &&
        (
          via_edge == road.eid ||
          via_edge == sliproad_main_road(previous_intersection, index).eid
        ) {
        return Sliproad(lane_description_id, lane_data, previous_intersection)
      }
    }
    Some((previous_edge, previous_id, previous_lanes, previous_intersection))
  } else {
    None
  }

  let possible_entries = count_turns(intersection)
  let merge_tags = @model.merge_to_left | @model.merge_to_right
  if @model.hasTag(merge_tags, lane_data) {
    return Merge
  }

  let u_turn_allowed = intersection[0].entry_allowed
  if u_turn_allowed &&
    !@model.hasTag(
      @model.none | @model.left | @model.sharp_left | @model.uturn,
      lane_data,
    ) &&
    lane_data.length() + 1 == possible_entries {
    return Invalid
  }

  let missing_u_turn = if !@model.hasTag(@model.uturn, lane_data) &&
    u_turn_allowed {
    1
  } else {
    0
  }
  if !lane_data.is_empty() &&
    can_match_trivially(intersection, lane_data) &&
    lane_data.length() != missing_u_turn + possible_entries &&
    u_turn_allowed &&
    !@model.hasTag(@model.none, lane_data) {
    let last = lane_data[lane_data.length() - 1].to
    lane_data.push(@model.TurnLaneData::{
      tag: @model.uturn,
      from: last,
      to: last,
    })
  }

  if self.is_simple_intersection(lane_data, intersection) {
    return Simple(lane_description_id, lane_data)
  }

  if !lane_data.is_empty() {
    if lane_data.length() >= possible_entries {
      let (local_lanes, _) = self.partition_lane_data(
        self.node_based_graph.get_target(via_edge),
        lane_data,
        intersection,
      )
      if local_lanes.length() == possible_entries &&
        self.is_simple_intersection(local_lanes, intersection) {
        return PartitionLocal(lane_description_id, local_lanes)
      }
    }
    return Unknown
  }
  if lane_description_id != @base.INVALID_LANE_DESCRIPTIONID {
    return Unknown
  }

  guard previous
    is Some((previous_edge, previous_id, previous_lanes, previous_intersection)) else {
    return NoLanes
  }
  if previous_lanes.is_empty() {
    return NoLanes
  }
  if @model.hasTag(merge_tags, previous_lanes) {
    return Merge
  }
  if self.is_simple_intersection(previous_lanes, intersection) &&
    previous_intersection.length() == 2 {
    return SimplePrevious(previous_id, previous_lanes)
  }

  if previous_lanes.length() >= count_turns(previous_intersection) &&
    previous_intersection.length() != 2 {
    let (_, carried) = self.partition_lane_data(
      self.node_based_graph.get_target(previous_edge),
      previous_lanes,
      previous_intersection,
    )
    carried.sort_by(compare_handler_lane_data)
    if carried.length() == possible_entries &&
      self.is_simple_intersection(carried, intersection) {
      return PartitionPrevious(previous_id, carried)
    }
  }
  Unknown
}

///|
fn TurnLaneHandler::lane_description_id(
  self : TurnLaneHandler,
  edge : @base.EdgeID,
) -> @base.LaneDescriptionID {
  let annotation = self.node_based_graph.get_edge_data(edge).annotation_data
  self.node_data_container.get_annotation(annotation).lane_description_id
}

///|
fn TurnLaneHandler::lane_description(
  self : TurnLaneHandler,
  id : @base.LaneDescriptionID,
) -> ArrayView[@model.Mask] {
  let index = id.to_int()
  let start = self.turn_lane_offsets[index].reinterpret_as_int()
  let end = self.turn_lane_offsets[index + 1].reinterpret_as_int()
  self.turn_lane_masks[start:end]
}

///|
fn TurnLaneHandler::extract_lane_data(
  self : TurnLaneHandler,
  edge : @base.EdgeID,
) -> (@base.LaneDescriptionID, LaneDataVector) {
  let id = self.lane_description_id(edge)
  let lanes = if id == @base.INVALID_LANE_DESCRIPTIONID {
    []
  } else {
    @model.laneDataFromDescription(self.lane_description(id).to_owned())
  }
  (id, lanes)
}

///|
fn compare_handler_lane_data(
  left : @model.TurnLaneData,
  right : @model.TurnLaneData,
) -> Int32 {
  if left.less(right) {
    -1
  } else if right.less(left) {
    1
  } else {
    0
  }
}

///|
fn TurnLaneHandler::is_simple_intersection(
  self : TurnLaneHandler,
  lane_data : LaneDataVector,
  intersection : @model.Intersection,
) -> Bool {
  let lane_count = lane_data.length()
  if lane_count == 0 {
    return false
  }
  if intersection.length() == 2 {
    let merges = lane_data.count_if(data => {
      (data.tag & (@model.merge_to_left | @model.merge_to_right)) !=
      @model.empty
    })
    return merges + 1 >= lane_count
  }

  let last_tag = lane_data[lane_count - 1].tag
  let turn_count = count_turns(intersection)
  let turn_count = if turn_count < lane_count &&
    !intersection[0].entry_allowed &&
    last_tag == @model.uturn {
    turn_count + 1
  } else {
    turn_count
  }

  if turn_count + 2 <= lane_count {
    return false
  }
  if turn_count + 1 == lane_count &&
    lane_data[0].tag != @model.none &&
    last_tag != @model.none {
    return false
  }
  if turn_count > lane_count && !lane_data.any(data => data.tag == @model.none) {
    return false
  }
  if turn_count > lane_count &&
    intersection[0].entry_allowed &&
    !@model.hasTag(@model.uturn, lane_data) &&
    (last_tag == @model.left || last_tag == @model.sharp_left) {
    return false
  }

  let mut all_simple = true
  let mut has_none = false
  let matched_indices : @hashset.HashSet[Int32] = @hashset.HashSet([])
  for index, data in lane_data {
    if data.tag == @model.none {
      has_none = true
      continue
    }
    let match_index = if data.tag != @model.uturn || lane_count == 1 {
      find_best_match(data.tag, intersection)
    } else if index + 1 == lane_count {
      find_best_match_for_reverse(lane_data[index - 1].tag, intersection)
    } else if index == 0 {
      find_best_match_for_reverse(lane_data[index + 1].tag, intersection)
    } else {
      0
    }
    let best = intersection[match_index]
    let allowed = best.entry_allowed ||
      (
        (match_index == 0 || match_index + 1 == intersection.length()) &&
        !self.node_based_graph.get_edge_data(best.eid).reversed
      )
    let valid = is_valid_match(data.tag, best.instruction)
    if matched_indices.contains(match_index) || !allowed || !valid {
      all_simple = false
    }
    matched_indices.insert(match_index)
  }

  let matched_count = matched_indices.length()
  all_simple &&
  (matched_count == lane_count || (matched_count + 1 == lane_count && has_none))
}

///|
fn TurnLaneHandler::partition_lane_data(
  self : TurnLaneHandler,
  at : @base.NodeID,
  lane_data : LaneDataVector,
  intersection : @model.Intersection,
) -> (LaneDataVector, LaneDataVector) raise @base.Exception {
  let straightmost = @model.find_closest_turn(
    intersection[:],
    @model.STRAIGHT_ANGLE,
  ).unwrap()
  let continuing_road = intersection[straightmost]
  if !continuing_road.entry_allowed {
    return (lane_data, [])
  }

  let lane_count = lane_data.length()
  let matched_at_first = Array::make(lane_count, false)
  let matched_at_second = Array::make(lane_count, false)
  let next_view = @intersection.get_connected_roads(
    self.node_based_graph,
    self.node_data_container,
    self.node_coordinates[:],
    self.compressed_geometries,
    self.node_restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
    { node: at, edge: continuing_road.eid, },
    use_close_coordinate=false,
  )
  let next_intersection = self.turn_analysis.assign_turn_types(
    at,
    continuing_road.eid,
    next_view[:],
  )

  let mut straightmost_tag_index = lane_count
  for lane, data in lane_data {
    let tag = data.tag
    if (tag & (@model.none | @model.uturn)) != @model.empty {
      continue
    }

    let best_index = find_best_match(tag, intersection)
    let best = intersection[best_index]
    if best.entry_allowed && is_valid_match(tag, best.instruction) {
      matched_at_first[lane] = true
      if best_index == straightmost {
        straightmost_tag_index = lane
      }
    }

    let best_next = next_intersection[find_best_match(tag, next_intersection)]
    if best_next.entry_allowed &&
      is_valid_match(tag, best_next.instruction) &&
      (
        !matched_at_first[lane] ||
        tag == @model.straight ||
        get_matching_quality(tag, best) > get_matching_quality(tag, best_next)
      ) {
      if tag != @model.straight {
        matched_at_first[lane] = false
      }
      matched_at_second[lane] = true
    }

    if !matched_at_first[lane] && !matched_at_second[lane] {
      return (lane_data, [])
    }
  }

  if @model.findTag(@model.none, lane_data) is Some(none_index) {
    if straightmost_tag_index == lane_count {
      straightmost_tag_index = none_index
    }
    if matched_at_first.count_if(value => value) <= count_turns(intersection) {
      matched_at_first[none_index] = true
    }
    if matched_at_second.count_if(value => value) <=
      count_turns(next_intersection) {
      matched_at_second[none_index] = true
    }
  }

  let augment_entry = fn(data : @model.TurnLaneData) -> @model.TurnLaneData {
    let mut from = data.from
    let mut to = data.to
    for lane, next_data in lane_data {
      if matched_at_second[lane] {
        from = from.min(next_data.from)
        to = to.max(next_data.to)
      }
    }
    { ..data, from, to, }
  }

  let first : LaneDataVector = Array(capacity=lane_count)
  let second : LaneDataVector = Array(capacity=lane_count)
  for lane, data in lane_data {
    // The next intersection keeps the original lane range.
    if matched_at_second[lane] {
      second.push(data)
    }
    if matched_at_first[lane] {
      first.push(
        if lane == straightmost_tag_index {
          augment_entry(data)
        } else {
          data
        },
      )
    }
  }

  let next_turns = count_turns(next_intersection)
  if straightmost_tag_index == lane_count &&
    next_turns > 0 &&
    matched_at_second.count_if(value => value) == next_turns {
    first.push(augment_entry({ tag: @model.straight, from: 255, to: 0, }))
    first.sort_by(compare_handler_lane_data)
  }

  (first, second)
}

///|
fn TurnLaneHandler::simple_match_tuples_to_turns(
  self : TurnLaneHandler,
  intersection : @model.Intersection,
  lane_data : LaneDataVector,
  lane_description_id : @base.LaneDescriptionID,
) -> @model.Intersection {
  if lane_data.is_empty() || !can_match_trivially(intersection, lane_data) {
    return intersection
  }
  self.count_handled += 1UL
  match_lanes_to_turns(
    intersection,
    lane_data,
    self.node_based_graph,
    lane_description_id,
    self.intern_lane,
  )
}

///|
fn sliproad_main_road(
  previous : @model.Intersection,
  sliproad_index : Int32,
) -> @model.ConnectedRoad {
  if sliproad_index + 1 == previous.length() {
    return previous[sliproad_index - 1]
  }
  if sliproad_index == 1 {
    return previous[sliproad_index + 1]
  }
  let sliproad = previous[sliproad_index]
  let before = previous[sliproad_index - 1]
  let after = previous[sliproad_index + 1]
  if @geo.angular_deviation(sliproad.angle, before.angle) <
    @geo.angular_deviation(sliproad.angle, after.angle) {
    before
  } else {
    after
  }
}

///|
fn TurnLaneHandler::handle_sliproad_turn(
  self : TurnLaneHandler,
  intersection : @model.Intersection,
  lane_description_id : @base.LaneDescriptionID,
  lane_data : LaneDataVector,
  previous : @model.Intersection,
) -> @model.Intersection {
  let sliproad_index = for index in 0..<previous.length() {
    if previous[index].instruction.type_ == @model.Sliproad {
      break index
    }
  } nobreak {
    previous.length()
  }
  let sliproad = previous[sliproad_index]
  let main_road = sliproad_main_road(previous, sliproad_index)
  let main_id = self.lane_description_id(main_road.eid)
  let sliproad_id = self.lane_description_id(sliproad.eid)
  if main_id == @base.INVALID_LANE_DESCRIPTIONID ||
    sliproad_id == @base.INVALID_LANE_DESCRIPTIONID {
    return intersection
  }

  let (left_id, right_id) = if main_road.angle > sliproad.angle {
    (main_id, sliproad_id)
  } else {
    (sliproad_id, main_id)
  }
  let left = self.lane_description(left_id)
  let right = self.lane_description(right_id)
  let combined = Array(capacity=left.length() + right.length())
  for mask in left {
    combined.push(mask)
  }
  for mask in right {
    combined.push(mask)
  }

  let lanes = if left_id == lane_description_id {
    let offset = right.length().to_byte()
    [
      for data in lane_data => {
        { ..data, from: data.from + offset, to: data.to + offset, }
      }
    ]
  } else {
    lane_data
  }
  let combined_id = (self.intern_description)(combined)
  self.simple_match_tuples_to_turns(intersection, lanes, combined_id)
}
