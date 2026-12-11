// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/segregated_intersection_classification.hpp, src/guidance/segregated_intersection_classification.cpp

///|
const INTERNAL_LENGTH_MAX : Double = 32.0

///|
const INTERNAL_STRAIGHT_LOWER_BOUND : Double = 150.0

///|
const INTERNAL_STRAIGHT_UPPER_BOUND : Double = 210.0

///|
fn is_oneway_crossing_turn(
  flags : @model.NodeBasedEdgeClassification,
  angle : Double,
) -> Bool {
  let bidirectional = flags.is_split || (flags.forward && flags.backward)
  let highway = flags.road_classification
  let nearly_straight = angle > INTERNAL_STRAIGHT_LOWER_BOUND &&
    angle < INTERNAL_STRAIGHT_UPPER_BOUND
  !bidirectional &&
  !highway.is_link_class() &&
  highway.get_class() <= @model.SIDE_RESIDENTIAL &&
  !nearly_straight
}

///|
fn has_left_turn(
  turns : @sorted_set.SortedSet[@model.DirectionModifierEnum],
) -> Bool {
  turns.contains(@model.Left) || turns.contains(@model.SharpLeft)
}

///|
fn has_right_turn(
  turns : @sorted_set.SortedSet[@model.DirectionModifierEnum],
) -> Bool {
  turns.contains(@model.Right) || turns.contains(@model.SharpRight)
}

///|
/// Find directed internal intersection edges that can be skipped in turn instructions.
pub fn find_segregated_nodes(
  factory : @ebg.NodeBasedGraphFactory,
  names : @model.StringTable,
) -> @hashset.HashSet[@base.EdgeID] raise @base.Exception {
  let graph = factory.get_graph()
  let annotations = factory.get_annotation_data()
  let coordinates = factory.get_coordinates()
  let extractor = @intersection.CoordinateExtractor::new(
    graph,
    factory.get_compressed_edges(),
    coordinates,
  )
  let get_angle = fn(
    from_node : @base.NodeID,
    from_edge : @base.EdgeID,
    to_edge : @base.EdgeID,
  ) -> Double raise @base.Exception {
    let junction = @model.get_target(graph, from_edge)
    let reverse_edge = @model.find_edge(graph, junction, from_node)
    let to_node = @model.get_target(graph, to_edge)
    let after = extractor.get_coordinate_close_to_turn(
      junction, to_edge, false, to_node,
    )
    let before = extractor.get_coordinate_close_to_turn(
      junction, reverse_edge, false, from_node,
    )
    @geo.compute_angle(
      before,
      coordinates[junction.reinterpret_as_int()],
      after,
    )
  }
  // Resolve the name while collecting edge information for each candidate.
  let lookup_name = fn(data : @model.NodeBasedEdgeData) {
    let name_id = annotations[data.annotation_data.reinterpret_as_int()].string_view_id
    // The name ID is expected to be valid.
    ignore(names.get_name_for_id(name_id))
  }
  let collect_neighbors = fn(node : @base.NodeID, opposite : @base.NodeID) {
    let neighbors : Array[(@base.NodeID, @base.EdgeID)] = []
    for index in @model.begin_edges(graph, node)..<@model.end_edges(graph, node) {
      let edge = index.reinterpret_as_uint()
      let target = @model.get_target(graph, edge)
      if target != opposite {
        lookup_name(@model.get_edge_data(graph, edge))
        neighbors.push((target, edge))
      }
    }
    neighbors.sort_by((left, right) => left.0.compare(right.0))
    let mut previous = None
    neighbors.retain(neighbor => {
      let target = Some(neighbor.0)
      let distinct = target != previous
      previous = target
      distinct
    })
    neighbors
  }

  let segregated_edges : @hashset.HashSet[@base.EdgeID] = @hashset.HashSet([])
  for node in 0..<@model.get_number_of_nodes(graph) {
    let source = node.reinterpret_as_uint()
    for
      index in @model.begin_edges(graph, source)..<@model.end_edges(
        graph, source,
      ) {
      let edge = index.reinterpret_as_uint()
      let data = @model.get_edge_data(graph, edge)
      if data.reversed {
        continue
      }
      let target = @model.get_target(graph, edge)
      let geometry = extractor.get_coordinates_along_road(
        source, edge, false, target,
      )
      let length = @geo.get_length(geometry[:], @geo.great_circle_distance)
      let source_neighbors = collect_neighbors(source, target)
      let target_neighbors = collect_neighbors(target, source)
      lookup_name(data)
      if length > INTERNAL_LENGTH_MAX ||
        data.flags.roundabout ||
        data.flags.circular {
        continue
      }

      let mut oneway_inbound = false
      let incoming_turns = @sorted_set.SortedSet([])
      for neighbor in source_neighbors {
        let from_node = neighbor.0
        let inbound = @model.find_edge(graph, from_node, source)
        let inbound_data = @model.get_edge_data(graph, inbound)
        if inbound_data.reversed {
          continue
        }
        let angle = get_angle(from_node, inbound, edge)
        incoming_turns.insert(@model.getTurnDirection(angle))
        if is_oneway_crossing_turn(inbound_data.flags, angle) {
          oneway_inbound = true
        }
      }
      if !oneway_inbound {
        continue
      }

      let mut oneway_outbound = false
      let outgoing_turns = @sorted_set.SortedSet([])
      for neighbor in target_neighbors {
        let outbound = neighbor.1
        let outbound_data = @model.get_edge_data(graph, outbound)
        if outbound_data.reversed {
          continue
        }
        let angle = get_angle(source, edge, outbound)
        outgoing_turns.insert(@model.getTurnDirection(angle))
        if is_oneway_crossing_turn(outbound_data.flags, angle) {
          oneway_outbound = true
        }
      }
      if !oneway_outbound {
        continue
      }

      let outgoing_left = has_left_turn(outgoing_turns)
      let outgoing_right = has_right_turn(outgoing_turns)
      if (has_left_turn(incoming_turns) && outgoing_right) ||
        (has_right_turn(incoming_turns) && outgoing_left) ||
        (outgoing_left && outgoing_right) {
        continue
      }
      segregated_edges.insert(edge)
    }
  }
  segregated_edges
}
