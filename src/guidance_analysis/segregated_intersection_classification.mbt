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
  find_segregated_nodes_in_graph(
    factory.get_graph(),
    factory.get_annotation_data(),
    factory.get_coordinates(),
    factory.get_compressed_edges(),
    names,
  )
}

///|
// Optional work counts for differential measurements. The extractor passes None.
priv struct SegregatedStats {
  mut edges : Int32
  mut long_edges : Int32
  mut flagged : Int32
  mut no_inbound : Int32
  mut no_outbound : Int32
  mut geometry_arrays : Int32
  mut segments : Int32
  mut neighbor_lists : Int32
  mut neighbors : Int32
  mut sorts : Int32
  mut name_ids : Int32
  mut names : Int32
  mut angles : Int32
  mut close_lookups : Int32
}

///|
// Follow the forward geometry in order, omitting consecutive duplicate
// coordinates. Visit the entire bucket even on long or circular roads so
// invalid points and distance computations retain their bounds checks.
fn segregated_edge_length(
  coordinates : Array[@geo.Coordinate],
  geometries : @model.CompressedEdgeContainer,
  source : @base.NodeID,
  edge : @base.EdgeID,
  target : @base.NodeID,
  stats : SegregatedStats?,
) -> Double raise @base.Exception {
  let mut previous = coordinates[source.reinterpret_as_int()]
  if !geometries.has_entry_for_id(edge) {
    if stats is Some(s) {
      s.segments += 1
    }
    return @geo.great_circle_distance(
      previous,
      coordinates[target.reinterpret_as_int()],
    )
  }
  let mut length = 0.0
  for segment in geometries.get_bucket_reference(edge) {
    let point = coordinates[segment.node_id.reinterpret_as_int()]
    if point != previous {
      length += @geo.great_circle_distance(previous, point)
      if stats is Some(s) {
        s.segments += 1
      }
      previous = point
    }
  }
  length
}

///|
fn find_segregated_nodes_in_graph(
  graph : @model.NodeBasedDynamicGraph,
  annotations : Array[@model.NodeBasedEdgeAnnotation],
  coordinates : Array[@geo.Coordinate],
  geometries : @model.CompressedEdgeContainer,
  names : @model.StringTable,
  stats? : SegregatedStats,
) -> @hashset.HashSet[@base.EdgeID] raise @base.Exception {
  let extractor = @intersection.CoordinateExtractor::new(
    graph, geometries, coordinates,
  )
  let close_point = fn(
    junction : @base.NodeID,
    edge : @base.EdgeID,
    target : @base.NodeID,
    cache : Map[@base.EdgeID, @geo.Coordinate],
  ) -> @geo.Coordinate raise @base.Exception {
    if edge != @base.SPECIAL_EDGEID {
      if cache.get(edge) is Some(point) {
        return point
      }
    }
    let point = extractor.get_coordinate_close_to_turn(
      junction, edge, false, target,
    )
    if stats is Some(s) {
      s.close_lookups += 1
    }
    if edge != @base.SPECIAL_EDGEID {
      cache[edge] = point
    }
    point
  }
  let get_angle = fn(
    from_node : @base.NodeID,
    from_edge : @base.EdgeID,
    to_edge : @base.EdgeID,
    cache : Map[@base.EdgeID, @geo.Coordinate],
  ) -> Double raise @base.Exception {
    let junction = @model.get_target(graph, from_edge)
    let reverse_edge = @model.find_edge(graph, junction, from_node)
    let to_node = @model.get_target(graph, to_edge)
    let after = close_point(junction, to_edge, to_node, cache)
    let before = close_point(junction, reverse_edge, from_node, cache)
    if stats is Some(s) {
      s.angles += 1
    }
    @geo.compute_angle(
      before,
      coordinates[junction.reinterpret_as_int()],
      after,
    )
  }
  // Preserve annotation indexing and first name resolution in traversal
  // order, including reversed neighbors on rejected edges. The immutable
  // table defines INVALID_STRINGVIEWID as the empty string.
  let lookup_name = fn(
    data : @model.NodeBasedEdgeData,
    seen : Map[@base.StringViewID, Bool],
  ) {
    let id = annotations[data.annotation_data.reinterpret_as_int()].string_view_id
    if stats is Some(s) {
      s.name_ids += 1
    }
    if !seen.contains(id) {
      ignore(names.get_name_for_id(id))
      seen[id] = true
      if stats is Some(s) {
        s.names += 1
      }
    }
  }
  let check_names = fn(
    node : @base.NodeID,
    opposite : @base.NodeID,
    seen : Map[@base.StringViewID, Bool],
  ) {
    for index in @model.begin_edges(graph, node)..<@model.end_edges(graph, node) {
      let edge = index.reinterpret_as_uint()
      if @model.get_target(graph, edge) != opposite {
        lookup_name(@model.get_edge_data(graph, edge), seen)
      }
    }
  }
  let collect_neighbors = fn(node : @base.NodeID, opposite : @base.NodeID) {
    let neighbors : Array[(@base.NodeID, @base.EdgeID)] = []
    for index in @model.begin_edges(graph, node)..<@model.end_edges(graph, node) {
      let edge = index.reinterpret_as_uint()
      let target = @model.get_target(graph, edge)
      if target != opposite {
        neighbors.push((target, edge))
      }
    }
    if stats is Some(s) {
      s.neighbor_lists += 1
      s.neighbors += neighbors.length()
    }
    if neighbors.length() < 2 {
      return neighbors
    }
    // Filter before sorting. Equal targets can be reordered by sort_by.
    if stats is Some(s) {
      s.sorts += 1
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
      let length = segregated_edge_length(
        coordinates, geometries, source, edge, target, stats,
      )
      if stats is Some(s) {
        s.edges += 1
      }
      let seen_names : Map[@base.StringViewID, Bool] = Map([])
      check_names(source, target, seen_names)
      check_names(target, source, seen_names)
      lookup_name(data, seen_names)
      if length > INTERNAL_LENGTH_MAX {
        if stats is Some(s) {
          s.long_edges += 1
        }
        continue
      }
      if data.flags.roundabout || data.flags.circular {
        if stats is Some(s) {
          s.flagged += 1
        }
        continue
      }

      let close_points : Map[@base.EdgeID, @geo.Coordinate] = Map([])

      let mut oneway_inbound = false
      let incoming_turns = @sorted_set.SortedSet([])
      for neighbor in collect_neighbors(source, target) {
        let from_node = neighbor.0
        let inbound = @model.find_edge(graph, from_node, source)
        let inbound_data = @model.get_edge_data(graph, inbound)
        if inbound_data.reversed {
          continue
        }
        let angle = get_angle(from_node, inbound, edge, close_points)
        incoming_turns.insert(@model.getTurnDirection(angle))
        if is_oneway_crossing_turn(inbound_data.flags, angle) {
          oneway_inbound = true
        }
      }
      if !oneway_inbound {
        if stats is Some(s) {
          s.no_inbound += 1
        }
        continue
      }

      let mut oneway_outbound = false
      let outgoing_turns = @sorted_set.SortedSet([])
      for neighbor in collect_neighbors(target, source) {
        let outbound = neighbor.1
        let outbound_data = @model.get_edge_data(graph, outbound)
        if outbound_data.reversed {
          continue
        }
        let angle = get_angle(source, edge, outbound, close_points)
        outgoing_turns.insert(@model.getTurnDirection(angle))
        if is_oneway_crossing_turn(outbound_data.flags, angle) {
          oneway_outbound = true
        }
      }
      if !oneway_outbound {
        if stats is Some(s) {
          s.no_outbound += 1
        }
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
