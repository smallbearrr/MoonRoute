// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/intersection_handler.hpp, src/guidance/intersection_handler.cpp

///|
pub(open) trait IntersectionHandler {
  fn can_process(
    Self,
    @base.NodeID,
    @base.EdgeID,
    ArrayView[@model.ConnectedRoad],
  ) -> Bool raise @base.Exception
  // Implementations receive an owned copy when called through process.
  fn process_owned(Self, @base.NodeID, @base.EdgeID, @model.Intersection) -> @model.Intersection raise @base.Exception
}

///|
/// Processes a copy of the intersection and its roads.
pub fn process(
  handler : &IntersectionHandler,
  node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> @model.Intersection raise @base.Exception {
  handler.process_owned(node, via_edge, intersection.map(road => { ..road, }))
}

///|
/// Shared graph and guidance data held by intersection handlers.
pub struct IntersectionHandlerContext {
  node_based_graph : @model.NodeBasedDynamicGraph
  node_data_container : @model.EdgeBasedNodeDataContainer
  node_coordinates : Array[@geo.Coordinate]
  compressed_geometries : @model.CompressedEdgeContainer
  node_restriction_map : @restriction_graph.RestrictionMap
  obstacle_nodes : @osm_ext.ObstacleMap
  turn_lanes_data : @model.TurnLanesIndexedArray
  string_table : @model.StringTable
  street_name_suffix_table : @model.SuffixTable
  graph_walker : @intersection.NodeBasedGraphWalker
}

///|
pub fn IntersectionHandlerContext::new(
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  node_restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  string_table : @model.StringTable,
  street_name_suffix_table : @model.SuffixTable,
) -> IntersectionHandlerContext {
  {
    node_based_graph,
    node_data_container,
    node_coordinates,
    compressed_geometries,
    node_restriction_map,
    obstacle_nodes,
    turn_lanes_data,
    string_table,
    street_name_suffix_table,
    graph_walker: @intersection.NodeBasedGraphWalker::new(
      node_based_graph, node_data_container, node_coordinates, compressed_geometries,
      node_restriction_map, obstacle_nodes, turn_lanes_data,
    ),
  }
}

///|
pub(all) struct IntersectionViewAndNode {
  intersection : @model.IntersectionView
  node : @base.NodeID
}

///|
fn IntersectionHandlerContext::edge_data(
  self : IntersectionHandlerContext,
  edge : @base.EdgeID,
) -> @model.NodeBasedEdgeData {
  @model.get_edge_data(self.node_based_graph, edge)
}

///|
fn IntersectionHandlerContext::annotation(
  self : IntersectionHandlerContext,
  data : @model.NodeBasedEdgeData,
) -> @model.NodeBasedEdgeAnnotation {
  self.node_data_container.get_annotation(data.annotation_data)
}

///|
fn IntersectionHandlerContext::name_changes(
  self : IntersectionHandlerContext,
  from : @base.StringViewID,
  to : @base.StringViewID,
) -> Bool {
  @model.requires_name_announced_for_ids(
    from,
    to,
    self.string_table,
    self.street_name_suffix_table,
  )
}

///|
fn road_has_lower_class(
  from_data : @model.NodeBasedEdgeData,
  to_data : @model.NodeBasedEdgeData,
  compare_data : @model.NodeBasedEdgeData,
) -> Bool {
  let from_class = from_data.flags.road_classification
  let to_class = to_data.flags.road_classification
  let compare_class = compare_data.flags.road_classification
  let from_lanes = from_class.get_number_of_lanes().to_int()
  let compare_lanes = compare_class.get_number_of_lanes().to_int()
  let reduced_lanes = compare_lanes > 0 && compare_lanes + 1 < from_lanes
  (
    @model.strictlyLess(compare_class, from_class) &&
    @model.strictlyLess(compare_class, to_class) &&
    reduced_lanes
  ) ||
  (
    @model.isLinkTo(compare_class, from_class) &&
    @model.isLinkTo(compare_class, to_class)
  )
}

///|
pub fn[Road : @model.EnableIntersectionOps] IntersectionHandlerContext::is_distinct_narrow_turn(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  candidate_index : Int32,
  intersection : ArrayView[Road],
) -> Bool {
  let candidate = intersection[candidate_index].view_data()
  let via_data = self.edge_data(via_edge)
  let via_name = self.annotation(via_data).string_view_id
  let candidate_data = self.edge_data(candidate.eid)
  let candidate_name = self.annotation(candidate_data).string_view_id
  let candidate_deviation = @geo.angular_deviation(
    candidate.angle,
    @model.STRAIGHT_ANGLE,
  )
  let same_candidate_name = !self.name_changes(via_name, candidate_name)
  let via_class = via_data.flags.road_classification
  let candidate_class = candidate_data.flags.road_classification
  let via_lanes = via_class.get_number_of_lanes().to_int()
  let candidate_lanes = candidate_class.get_number_of_lanes().to_int()
  let same_priority = via_class.get_priority() == candidate_class.get_priority()

  for index in 1..<intersection.length() {
    let road = intersection[index].view_data()
    if road.eid == candidate.eid {
      continue
    }
    if candidate_deviation < @model.NARROW_TURN_ANGLE && !road.entry_allowed {
      continue
    }

    let compare_deviation = @geo.angular_deviation(
      road.angle,
      @model.STRAIGHT_ANGLE,
    )
    let compare_data = self.edge_data(road.eid)
    let compare_name = self.annotation(compare_data).string_view_id
    let compare_class = compare_data.flags.road_classification
    let compare_lanes = compare_class.get_number_of_lanes().to_int()
    let lane_fork = compare_lanes > 0 &&
      candidate_lanes == compare_lanes &&
      via_lanes == candidate_lanes + compare_lanes &&
      @geo.angular_deviation(candidate.angle, road.angle) < @model.GROUP_ANGLE
    let distinct_deviation = compare_deviation >
      @model.DISTINCTION_RATIO * candidate_deviation &&
      (compare_deviation - candidate_deviation).abs() >
      @model.FUZZY_ANGLE_DIFFERENCE / 2.0
    let slightly_distinct = compare_deviation >
      0.7 * @model.DISTINCTION_RATIO * candidate_deviation

    if !via_data.flags.restricted &&
      !candidate_data.flags.restricted &&
      compare_data.flags.restricted &&
      distinct_deviation {
      continue
    }
    if via_data.flags.roundabout == candidate_data.flags.roundabout &&
      via_data.flags.roundabout != compare_data.flags.roundabout &&
      candidate_deviation < compare_deviation {
      continue
    }

    let compare_name_changes = self.name_changes(via_name, compare_name)
    if (same_candidate_name || compare_name_changes) &&
      !lane_fork &&
      distinct_deviation {
      continue
    }

    // A competing road can be a continuation across the intersection.
    let opposing_index = @model.find_closest_bearing(
      intersection,
      @geo.reverse(road.perceived_bearing),
    ).unwrap()
    let opposing = intersection[opposing_index].view_data()
    let opposing_name = self.annotation(self.edge_data(opposing.eid)).string_view_id
    let four_or_more_roads = intersection.length() >= 4
    let same_opposing_name = !self.name_changes(opposing_name, compare_name)
    let opposing_angle = @geo.angular_deviation(road.angle, opposing.angle)
    let distinct_opposing_road = same_opposing_name ||
      opposing_angle > @model.STRAIGHT_ANGLE - @model.NARROW_TURN_ANGLE
    if four_or_more_roads && distinct_opposing_road && distinct_deviation {
      continue
    }
    if four_or_more_roads &&
      same_candidate_name &&
      compare_name_changes &&
      slightly_distinct &&
      same_opposing_name &&
      opposing_angle > @model.STRAIGHT_ANGLE - @model.FUZZY_ANGLE_DIFFERENCE {
      continue
    }
    if !four_or_more_roads &&
      same_candidate_name &&
      compare_name_changes &&
      distinct_deviation &&
      !lane_fork &&
      opposing_angle > @model.STRAIGHT_ANGLE - @model.GROUP_ANGLE {
      continue
    }

    if via_class.get_priority() > @model.SECONDARY && distinct_deviation {
      continue
    }
    if candidate_lanes > 0 &&
      candidate_lanes == via_lanes &&
      candidate_deviation < @model.FUZZY_ANGLE_DIFFERENCE &&
      distinct_deviation {
      continue
    }

    let candidate_priority = candidate_class.get_priority().to_int()
    let compare_priority = compare_class.get_priority().to_int()
    if same_priority &&
      (
        candidate_priority < compare_priority ||
        candidate_priority > compare_priority + 4
      ) &&
      same_candidate_name &&
      slightly_distinct {
      continue
    }
    if road_has_lower_class(via_data, candidate_data, compare_data) {
      continue
    }
    let lower_priority_group = @model.getRoadGroup(via_class) <
      @model.getRoadGroup(compare_class)
    let candidate_and_compare_names_differ = self.name_changes(
      candidate_name, compare_name,
    )
    if same_priority &&
      lower_priority_group &&
      candidate_and_compare_names_differ &&
      compare_name_changes {
      continue
    }
    if same_priority && compare_class.is_link_class() {
      continue
    }

    return false
  }
  true
}

///|
pub fn[Road : @model.EnableIntersectionOps] IntersectionHandlerContext::is_distinct_wide_turn(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  candidate_index : Int32,
  intersection : ArrayView[Road],
) -> Bool {
  let candidate = intersection[candidate_index].view_data()
  let via_data = self.edge_data(via_edge)
  let candidate_data = self.edge_data(candidate.eid)
  let candidate_deviation = @geo.angular_deviation(
    candidate.angle,
    @model.STRAIGHT_ANGLE,
  )
  for index in 1..<intersection.length() {
    let road = intersection[index].view_data()
    if road.eid == candidate.eid {
      continue
    }
    let compare_data = self.edge_data(road.eid)
    let compare_deviation = @geo.angular_deviation(
      road.angle,
      @model.STRAIGHT_ANGLE,
    )
    if @model.getTurnDirection(road.angle) != @model.Straight &&
      road_has_lower_class(via_data, candidate_data, compare_data) {
      continue
    }
    if compare_deviation > @model.DISTINCTION_RATIO * candidate_deviation {
      continue
    }

    let incoming = intersection[0].view_data()
    if @geo.angular_deviation(
        incoming.initial_bearing,
        incoming.perceived_bearing,
      ) >
      @model.FUZZY_ANGLE_DIFFERENCE {
      let via_initial_bearing = @geo.reverse(incoming.initial_bearing)
      let candidate_initial_deviation = @geo.angular_deviation(
        @geo.angle_between(via_initial_bearing, candidate.initial_bearing),
        @model.STRAIGHT_ANGLE,
      )
      let road_initial_deviation = @geo.angular_deviation(
        @geo.angle_between(via_initial_bearing, road.initial_bearing),
        @model.STRAIGHT_ANGLE,
      )
      let road_to_candidate_angle = @geo.angle_between(
        @geo.reverse(road.initial_bearing),
        candidate.initial_bearing,
      )
      if @model.getTurnDirection(road_to_candidate_angle) != @model.Straight &&
        road_initial_deviation >
        @model.DISTINCTION_RATIO * candidate_initial_deviation {
        continue
      }
    }

    return false
  }
  true
}

///|
pub fn[Road : @model.EnableIntersectionOps] IntersectionHandlerContext::is_distinct_turn(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  candidate_index : Int32,
  intersection : ArrayView[Road],
) -> Bool {
  let candidate = intersection[candidate_index].view_data()
  if @geo.angular_deviation(candidate.angle, @model.STRAIGHT_ANGLE) <
    @model.GROUP_ANGLE {
    self.is_distinct_narrow_turn(via_edge, candidate_index, intersection)
  } else {
    self.is_distinct_wide_turn(via_edge, candidate_index, intersection)
  }
}

///|
/// Finds the index of the most obvious turn in either kind of intersection.
pub fn[Road : @model.EnableIntersectionOps] IntersectionHandlerContext::find_obvious_turn(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  intersection : ArrayView[Road],
) -> Int32? {
  if intersection.length() <= 1 {
    return None
  }
  if intersection.length() == 2 {
    return Some(1)
  }

  let via_data = self.edge_data(via_edge)
  let via_name = self.annotation(via_data).string_view_id
  let via_class = via_data.flags.road_classification
  let via_name_empty = via_name == @base.EMPTY_STRINGVIEWID
  let to_index_if_valid = (index : Int32) => {
    let to_data = self.edge_data(intersection[index].view_data().eid)
    if via_data.flags.roundabout != to_data.flags.roundabout || index == 0 {
      None
    } else {
      Some(index)
    }
  }

  let continuing = @model.find_closest_turn_filtered(
    intersection,
    @model.STRAIGHT_ANGLE,
    road => {
      let road = road.view_data()
      if !road.entry_allowed ||
        (via_name_empty && !via_class.is_low_priority_road_class()) {
        return true
      }
      let road_data = self.edge_data(road.eid)
      let road_name = self.annotation(road_data).string_view_id
      let road_class = road_data.flags.road_classification
      let road_name_empty = road_name == @base.EMPTY_STRINGVIEWID
      if (road_name_empty && !road_class.is_low_priority_road_class()) ||
        via_name_empty != road_name_empty ||
        @model.strictlyLess(road_class, via_class) ||
        @model.isLinkTo(road_class, via_class) {
        return true
      }
      self.name_changes(via_name, road_name)
    },
  )
  if continuing is Some(index) &&
    self.is_distinct_turn(via_edge, index, intersection) {
    return to_index_if_valid(index)
  }

  let straightmost_turn = @model.find_closest_turn_filtered(
    intersection,
    @model.STRAIGHT_ANGLE,
    road => {
      let road = road.view_data()
      if !road.entry_allowed {
        return true
      }
      let road_class = self.edge_data(road.eid).flags.road_classification
      @model.strictlyLess(road_class, via_class) ||
      @model.isLinkTo(road_class, via_class)
    },
  )
  if straightmost_turn is Some(index) &&
    self.is_distinct_turn(via_edge, index, intersection) {
    return to_index_if_valid(index)
  }

  guard @model.find_closest_turn_filtered(intersection, @model.STRAIGHT_ANGLE, road => {
      !road.view_data().entry_allowed
    })
    is Some(straightmost_valid) else {
    return None
  }
  let road = intersection[straightmost_valid].view_data()
  let non_sharp_turns = @model.count(intersection, road => {
    @geo.angular_deviation(road.view_data().angle, @model.STRAIGHT_ANGLE) <=
    90.0
  })
  let deviation = @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE)
  let only_non_sharp = deviation <= 90.0 && non_sharp_turns == 1
  let road_class = self.edge_data(road.eid).flags.road_classification
  if Some(straightmost_valid) != straightmost_turn &&
    (
      @geo.angular_deviation(@model.STRAIGHT_ANGLE, road.angle) <=
      @model.GROUP_ANGLE ||
      only_non_sharp
    ) &&
    !road_class.is_low_priority_road_class() &&
    self.is_distinct_turn(via_edge, straightmost_valid, intersection) {
    return to_index_if_valid(straightmost_valid)
  }

  if road_class.is_motorway_class() &&
    deviation <= @model.GROUP_ANGLE &&
    @model.count_enterable(intersection) == 1 {
    return to_index_if_valid(straightmost_valid)
  }

  let all_roads_have_same_name = intersection.all(road => {
    let road_name = self.annotation(self.edge_data(road.view_data().eid)).string_view_id
    road_name != @base.EMPTY_STRINGVIEWID && road_name == via_name
  })
  if intersection.length() == 3 &&
    all_roads_have_same_name &&
    @model.count_enterable(intersection) == 1 &&
    (
      @geo.angular_deviation(intersection[1].view_data().angle, 90.0) >
      @model.NARROW_TURN_ANGLE ||
      @geo.angular_deviation(intersection[2].view_data().angle, 270.0) >
      @model.NARROW_TURN_ANGLE
    ) {
    return to_index_if_valid(straightmost_valid)
  }
  None
}

///|
pub fn IntersectionHandlerContext::find_basic_turn_type(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  road : @model.ConnectedRoad,
) -> @model.TurnTypeEnum {
  let incoming = self.edge_data(via_edge)
  let outgoing = self.edge_data(road.eid)
  if !incoming.flags.road_classification.is_ramp_class() &&
    outgoing.flags.road_classification.is_ramp_class() {
    return @model.OnRamp
  }

  let in_name = self.annotation(incoming).string_view_id
  let out_name = self.annotation(outgoing).string_view_id
  let in_name_empty = self.string_table.get_name_for_id(in_name).is_empty()
  let out_name_empty = self.string_table.get_name_for_id(out_name).is_empty()
  let same_name = !self.name_changes(in_name, out_name)
  if !in_name_empty && !out_name_empty && same_name {
    @model.Continue
  } else {
    @model.Turn
  }
}

///|
/// Returns 1 when the annotations have the same classes and 0 otherwise.
pub fn IntersectionHandlerContext::are_same_classes(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  road : @model.ConnectedRoad,
) -> @model.TurnTypeEnum {
  let in_classes = self.annotation(self.edge_data(via_edge)).classes
  let out_classes = self.annotation(self.edge_data(road.eid)).classes
  if in_classes == out_classes {
    1
  } else {
    0
  }
}

///|
pub fn IntersectionHandlerContext::get_instruction_for_obvious(
  self : IntersectionHandlerContext,
  num_roads : Int32,
  via_edge : @base.EdgeID,
  through_street : Bool,
  road : @model.ConnectedRoad,
) -> @model.TurnInstruction {
  let turn_type = self.find_basic_turn_type(via_edge, road)
  let direction = @model.getTurnDirection(road.angle)
  if turn_type == @model.OnRamp {
    return @model.TurnInstruction::new(@model.OnRamp, direction)
  }
  if @geo.angular_deviation(road.angle, 0.0) < 0.01 {
    return @model.TurnInstruction::new(@model.Continue, @model.UTurn)
  }

  let incoming = self.edge_data(via_edge)
  let outgoing = self.edge_data(road.eid)
  let in_data = self.annotation(incoming)
  let out_data = self.annotation(outgoing)
  let needs_notification = in_data.travel_mode != out_data.travel_mode
  if turn_type == @model.Turn {
    if self.name_changes(in_data.string_view_id, out_data.string_view_id) {
      if through_street {
        let out_class = outgoing.flags.road_classification
        if out_class.is_motorway_class() {
          let merge_direction = if road.angle > @model.STRAIGHT_ANGLE {
            @model.SlightRight
          } else {
            @model.SlightLeft
          }
          return @model.TurnInstruction::new(@model.Merge, merge_direction)
        }
        if incoming.flags.road_classification.is_ramp_class() &&
          out_class.is_ramp_class() {
          let turn_type = if needs_notification {
            @model.Notification
          } else {
            @model.Suppressed
          }
          return @model.TurnInstruction::new(turn_type, direction)
        }

        // Use the distance to the outgoing edge's endpoint to widen the straight angle.
        let via_target = @model.get_target(self.node_based_graph, via_edge)
        let road_target = @model.get_target(self.node_based_graph, road.eid)
        let distance = @geo.great_circle_distance(
          self.node_coordinates[via_target.reinterpret_as_int()],
          self.node_coordinates[road_target.reinterpret_as_int()],
        )
        let direction = if @geo.angular_deviation(
            road.angle,
            @model.STRAIGHT_ANGLE,
          ) <
          @model.NARROW_TURN_ANGLE &&
          distance > 60.0 {
          @model.Straight
        } else {
          direction
        }
        return @model.TurnInstruction::new(@model.Turn, direction)
      }
      let turn_type = if needs_notification {
        @model.Notification
      } else {
        @model.NewName
      }
      return @model.TurnInstruction::new(turn_type, direction)
    }
    if needs_notification {
      return @model.TurnInstruction::new(@model.Notification, direction)
    }
    let turn_type = if num_roads == 2 &&
      self.are_same_classes(via_edge, road) != 0 {
      @model.NoTurn
    } else {
      @model.Suppressed
    }
    return @model.TurnInstruction::new(turn_type, direction)
  }

  if needs_notification {
    return @model.TurnInstruction::new(@model.Notification, direction)
  }
  let turn_type = if num_roads > 2 || self.are_same_classes(via_edge, road) == 0 {
    @model.Suppressed
  } else {
    @model.NoTurn
  }
  @model.TurnInstruction::new(turn_type, direction)
}

///|
fn IntersectionHandlerContext::requires_announcement(
  self : IntersectionHandlerContext,
  from : @base.EdgeID,
  to : @base.EdgeID,
) -> Bool {
  let from_edge = self.edge_data(from)
  let to_edge = self.edge_data(to)
  from_edge.reversed != to_edge.reversed ||
  from_edge.flags != to_edge.flags ||
  !self.annotation(from_edge).can_combine_with(self.annotation(to_edge))
}

///|
/// Assigns instructions to the left and right branches of a fork.
pub fn IntersectionHandlerContext::assign_fork(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  left : @model.ConnectedRoad,
  right : @model.ConnectedRoad,
) -> Unit {
  let in_data = self.annotation(self.edge_data(via_edge))
  let left_edge = self.edge_data(left.eid)
  let left_data = self.annotation(left_edge)
  let right_edge = self.edge_data(right.eid)
  let right_data = self.annotation(right_edge)
  let low_priority_left = left_edge.flags.road_classification.is_low_priority_road_class()
  let low_priority_right = right_edge.flags.road_classification.is_low_priority_road_class()
  let suppressed_left = if in_data.travel_mode == left_data.travel_mode {
    @model.Suppressed
  } else {
    @model.Notification
  }
  let suppressed_right = if in_data.travel_mode == right_data.travel_mode {
    @model.Suppressed
  } else {
    @model.Notification
  }
  let left_deviation = @geo.angular_deviation(left.angle, @model.STRAIGHT_ANGLE)
  let right_deviation = @geo.angular_deviation(
    right.angle,
    @model.STRAIGHT_ANGLE,
  )
  if left_deviation < @model.MAXIMAL_ALLOWED_NO_TURN_DEVIATION &&
    right_deviation > @model.FUZZY_ANGLE_DIFFERENCE {
    if self.requires_announcement(via_edge, left.eid) {
      if low_priority_right && !low_priority_left {
        left.instruction = self.get_instruction_for_obvious(
          3, via_edge, false, left,
        )
        right.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, right),
          @model.SlightRight,
        )
      } else if low_priority_left && !low_priority_right {
        left.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, left),
          @model.SlightLeft,
        )
        right.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, right),
          @model.SlightRight,
        )
      } else {
        left.instruction = @model.TurnInstruction::new(
          @model.Fork,
          @model.SlightLeft,
        )
        right.instruction = @model.TurnInstruction::new(
          @model.Fork,
          @model.SlightRight,
        )
      }
    } else {
      left.instruction = @model.TurnInstruction::new(
        suppressed_left,
        @model.Straight,
      )
      right.instruction = @model.TurnInstruction::new(
        self.find_basic_turn_type(via_edge, right),
        @model.SlightRight,
      )
    }
  } else if right_deviation < @model.MAXIMAL_ALLOWED_NO_TURN_DEVIATION &&
    left_deviation > @model.FUZZY_ANGLE_DIFFERENCE {
    if self.requires_announcement(via_edge, right.eid) {
      if low_priority_left && !low_priority_right {
        left.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, left),
          @model.SlightLeft,
        )
        right.instruction = self.get_instruction_for_obvious(
          3, via_edge, false, right,
        )
      } else if low_priority_right && !low_priority_left {
        left.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, left),
          @model.SlightLeft,
        )
        right.instruction = @model.TurnInstruction::new(
          self.find_basic_turn_type(via_edge, right),
          @model.SlightRight,
        )
      } else {
        right.instruction = @model.TurnInstruction::new(
          @model.Fork,
          @model.SlightRight,
        )
        left.instruction = @model.TurnInstruction::new(
          @model.Fork,
          @model.SlightLeft,
        )
      }
    } else {
      right.instruction = @model.TurnInstruction::new(
        suppressed_right,
        @model.Straight,
      )
      left.instruction = @model.TurnInstruction::new(
        self.find_basic_turn_type(via_edge, left),
        @model.SlightLeft,
      )
    }
  }

  // The final classification applies even when one branch was straight.
  let left_type = if low_priority_right && !low_priority_left {
    suppressed_left
  } else if low_priority_left && !low_priority_right {
    @model.Turn
  } else {
    @model.Fork
  }
  left.instruction = @model.TurnInstruction::new(left_type, @model.SlightLeft)

  let right_type = if low_priority_left && !low_priority_right {
    suppressed_right
  } else if low_priority_right && !low_priority_left {
    @model.Turn
  } else {
    @model.Fork
  }
  right.instruction = @model.TurnInstruction::new(
    right_type,
    @model.SlightRight,
  )
}

///|
/// Assigns instructions to the enterable branches of a three-way fork.
pub fn IntersectionHandlerContext::assign_fork_three_way(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  left : @model.ConnectedRoad,
  center : @model.ConnectedRoad,
  right : @model.ConnectedRoad,
) -> Unit {
  match (left.entry_allowed, center.entry_allowed, right.entry_allowed) {
    (true, true, true) => {
      left.instruction = @model.TurnInstruction::new(
        @model.Fork,
        @model.SlightLeft,
      )
      let center_type = if @geo.angular_deviation(
          center.angle,
          @model.STRAIGHT_ANGLE,
        ) <
        @model.MAXIMAL_ALLOWED_NO_TURN_DEVIATION &&
        !self.requires_announcement(via_edge, center.eid) {
        let in_mode = self.annotation(self.edge_data(via_edge)).travel_mode
        let out_mode = self.annotation(self.edge_data(center.eid)).travel_mode
        if in_mode == out_mode {
          @model.Suppressed
        } else {
          @model.Notification
        }
      } else {
        @model.Fork
      }
      center.instruction = @model.TurnInstruction::new(
        center_type,
        @model.Straight,
      )
      right.instruction = @model.TurnInstruction::new(
        @model.Fork,
        @model.SlightRight,
      )
    }
    (true, false, true) => self.assign_fork(via_edge, left, right)
    (true, true, false) => self.assign_fork(via_edge, left, center)
    (false, true, true) => self.assign_fork(via_edge, center, right)
    (true, false, false) => self.assign_trivial_turn(via_edge, left)
    (false, true, false) => self.assign_trivial_turn(via_edge, center)
    (false, false, true) => self.assign_trivial_turn(via_edge, right)
    (false, false, false) => ()
  }
}

///|
fn IntersectionHandlerContext::assign_trivial_turn(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  road : @model.ConnectedRoad,
) -> Unit {
  road.instruction = @model.TurnInstruction::new(
    self.find_basic_turn_type(via_edge, road),
    @model.getTurnDirection(road.angle),
  )
}

///|
pub fn IntersectionHandlerContext::assign_trivial_turns(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
  begin : Int32,
  end : Int32,
) -> Unit {
  for index in begin..<end {
    let road = intersection[index]
    if road.entry_allowed {
      self.assign_trivial_turn(via_edge, road)
    }
  }
}

///|
/// Skips degree-two nodes and returns the next intersection with a choice of roads.
pub fn IntersectionHandlerContext::get_next_intersection(
  self : IntersectionHandlerContext,
  at : @base.NodeID,
  via : @base.EdgeID,
) -> IntersectionViewAndNode? raise @base.Exception {
  let incoming = @intersection.skip_degree_two_nodes(self.node_based_graph, {
    node: at,
    edge: via,
  })
  if incoming.node == @base.SPECIAL_NODEID ||
    incoming.edge == @base.SPECIAL_EDGEID {
    return None
  }
  let intersection = @intersection.get_connected_roads(
    self.node_based_graph,
    self.node_data_container,
    self.node_coordinates[:],
    self.compressed_geometries,
    self.node_restriction_map,
    self.obstacle_nodes,
    self.turn_lanes_data,
    incoming,
    use_close_coordinate=false,
  )
  let node = @model.get_target(self.node_based_graph, incoming.edge)
  if intersection.length() <= 2 || @model.is_obstacle(intersection[:]) {
    None
  } else {
    Some({ intersection, node, })
  }
}

///|
pub fn IntersectionHandlerContext::is_same_name(
  self : IntersectionHandlerContext,
  source_edge : @base.EdgeID,
  target_edge : @base.EdgeID,
) -> Bool {
  let source_name = self.annotation(self.edge_data(source_edge)).string_view_id
  let target_name = self.annotation(self.edge_data(target_edge)).string_view_id
  !self.string_table.get_name_for_id(source_name).is_empty() &&
  !self.string_table.get_name_for_id(target_name).is_empty() &&
  !self.name_changes(source_name, target_name)
}
