// MoonRoute infrastructure, no OSRM source.

///|
// Keep the eager traversal as an independent oracle. Both implementations
// take the same optional counters, disabled throughout the timed runs.
fn baseline_classification(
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
  let get_angle = fn(
    from_node : @base.NodeID,
    from_edge : @base.EdgeID,
    to_edge : @base.EdgeID,
  ) -> Double raise @base.Exception {
    if stats is Some(s) {
      s.angles += 1
      s.close_lookups += 2
    }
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
    if stats is Some(s) {
      s.name_ids += 1
      s.names += 1
    }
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
    if stats is Some(s) {
      s.neighbor_lists += 1
      s.neighbors += neighbors.length()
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
      let geometry = extractor.get_coordinates_along_road(
        source, edge, false, target,
      )
      let length = @geo.get_length(geometry[:], @geo.great_circle_distance)
      if stats is Some(s) {
        s.edges += 1
        s.geometry_arrays += 1
        s.segments += geometry.length() - 1
      }
      let source_neighbors = collect_neighbors(source, target)
      let target_neighbors = collect_neighbors(target, source)
      lookup_name(data)
      if length > INTERNAL_LENGTH_MAX ||
        data.flags.roundabout ||
        data.flags.circular {
        if stats is Some(s) {
          if length > INTERNAL_LENGTH_MAX {
            s.long_edges += 1
          } else {
            s.flagged += 1
          }
        }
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
        if stats is Some(s) {
          s.no_inbound += 1
        }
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

///|
fn SegregatedStats::new() -> SegregatedStats {
  {
    edges: 0,
    long_edges: 0,
    flagged: 0,
    no_inbound: 0,
    no_outbound: 0,
    geometry_arrays: 0,
    segments: 0,
    neighbor_lists: 0,
    neighbors: 0,
    sorts: 0,
    name_ids: 0,
    names: 0,
    angles: 0,
    close_lookups: 0,
  }
}

///|
fn SegregatedStats::report(self : SegregatedStats, label : String) -> Unit {
  let percent = (count : Int32) => {
    count.to_double() * 100.0 / self.edges.to_double()
  }
  println(
    "\{label} edges=\{self.edges} long_pct=\{percent(self.long_edges)} flagged_pct=\{percent(self.flagged)} no_inbound_pct=\{percent(self.no_inbound)} no_outbound_pct=\{percent(self.no_outbound)} geometry_arrays=\{self.geometry_arrays} segments=\{self.segments} neighbor_lists=\{self.neighbor_lists} neighbors=\{self.neighbors} sorts=\{self.sorts} name_ids=\{self.name_ids} names=\{self.names} angles=\{self.angles} close_lookups=\{self.close_lookups}",
  )
}

///|
priv struct SegregatedFixture {
  graph : @model.NodeBasedDynamicGraph
  annotations : Array[@model.NodeBasedEdgeAnnotation]
  coordinates : Array[@geo.Coordinate]
  geometries : @model.CompressedEdgeContainer
  names : @model.StringTable
}

///|
// Each junction has a south approach, an eastbound connector and a
// south exit. Vary the arms, direction flags, geometry and adjacency ties.
fn segregated_fixture(count : Int32) -> SegregatedFixture raise @base.Exception {
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = []
  let coordinates : Array[@geo.Coordinate] = []
  let point = (x, y) => {
    @geo.Coordinate::new(@geo.FixedLongitude(x), @geo.FixedLatitude(y))
  }
  for i in 0..<count {
    let kind = i % 16
    let width = match kind {
      5 => 1000
      6 => 287
      7 => 288
      _ => 100
    }
    coordinates.push(point(0, -1000))
    coordinates.push(point(0, 0))
    coordinates.push(point(width, 0))
    coordinates.push(point(width, if kind == 10 { 1000 } else { -1000 }))
    coordinates.push(point(0, 1000))
    coordinates.push(point(-1000, 0))
    let offset = i * 6
    let arm = {
      ..@model.NodeBasedEdgeClassification::new(),
      forward: true,
      road_classification: @model.RoadClassification::with_values(
        false,
        false,
        false,
        @model.PRIMARY,
        2,
      ),
    }
    let add = fn(
      u : Int32,
      v : Int32,
      reversed : Bool,
      flags : @model.NodeBasedEdgeClassification,
    ) {
      let data = @model.NodeBasedEdgeData::new()
      data.annotation_data = ((i + u) % 512).reinterpret_as_uint()
      data.flags = flags
      data.reversed = reversed
      edges.push({
        source: (offset + u).reinterpret_as_uint(),
        target: (offset + v).reinterpret_as_uint(),
        data,
      })
    }
    add(0, 1, false, { ..arm, backward: kind == 1, })
    add(1, 0, kind != 1, arm)
    add(1, 2, false, { ..arm, roundabout: kind == 3, circular: kind == 4, })
    add(2, 1, true, arm)
    add(2, 3, kind == 8, { ..arm, is_split: kind == 2, })
    add(3, 2, true, arm)
    if kind == 8 || kind == 9 {
      // Only the first equal target is driveable in one of the two cases.
      add(2, 3, kind == 9, arm)
    }
    if kind == 11 {
      add(3, 0, false, arm)
      add(0, 3, true, arm)
      add(1, 1, false, arm)
    }
    if kind == 12 || kind == 15 {
      add(4, 1, false, arm)
      add(1, 4, true, arm)
      add(5, 1, false, arm)
      add(1, 5, true, arm)
      add(2, 4, false, arm)
      add(4, 2, true, arm)
    }
    if kind == 12 {
      for j in 0..<18 {
        add(2, 3, j % 2 == 0, arm)
      }
    }
  }
  edges.mut_view().stable_sort_by((a, b) => a.source.compare(b.source))
  let graph = @model.from_edges(
    coordinates.length().reinterpret_as_uint(),
    edges[:],
  )
  let geometries = @model.CompressedEdgeContainer::new()
  for index, edge in edges {
    let id = index.reinterpret_as_uint()
    let kind = edge.source.reinterpret_as_int() / 6 % 16
    if kind == 13 {
      // Missing buckets use the direct endpoints.
      continue
    }
    if edge.source % 6U == 1U && edge.target == edge.source + 1U {
      let via = if kind == 14 { edge.source + 3U } else { edge.source }
      geometries.compress_edge(
        id,
        @base.SPECIAL_EDGEID,
        via,
        edge.target,
        @base.to_alias(1),
        @base.to_alias(1),
        @base.to_alias(1),
        @base.to_alias(1),
      )
    } else {
      geometries.add_uncompressed_edge(
        id,
        edge.target,
        @base.to_alias(1),
        @base.to_alias(1),
      )
    }
  }
  let annotations : Array[@model.NodeBasedEdgeAnnotation] = Array::makei(512, i => {
    string_view_id: i.reinterpret_as_uint(),
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  })
  let offsets = Array::makei(513, i => i.reinterpret_as_uint())
  let names = @model.StringTable::new(
    @model.IndexedData::new(offsets, Array::make(512, b'A')),
  )
  { graph, annotations, coordinates, geometries, names, }
}

///|
test "segregated connectors preserve direction, parallel ties, cycles and length boundaries" {
  let { graph, annotations, coordinates, geometries, names, } = segregated_fixture(
    16,
  )
  let expected = baseline_classification(
    graph, annotations, coordinates, geometries, names,
  )
  let result = find_segregated_nodes_in_graph(
    graph, annotations, coordinates, geometries, names,
  )
  assert_eq(result.to_array(), expected.to_array())
  let connector = (kind : Int32) => {
    let source = (kind * 6 + 1).reinterpret_as_uint()
    @model.find_edge(graph, source, source + 1U)
  }
  for kind in [0, 6, 9, 13] {
    assert_true(
      result.contains(connector(kind)),
      msg="missing connector \{kind}",
    )
  }
  for kind in [1, 2, 3, 4, 5, 7, 8, 10, 14] {
    assert_false(
      result.contains(connector(kind)),
      msg="unexpected connector \{kind}",
    )
  }
  let extractor = @intersection.CoordinateExtractor::new(
    graph, geometries, coordinates,
  )
  for node in 0..<coordinates.length() {
    let source = node.reinterpret_as_uint()
    for index in graph.begin_edges(source)..<graph.end_edges(source) {
      let edge = index.reinterpret_as_uint()
      let target = graph.get_target(edge)
      let points = extractor.get_coordinates_along_road(
        source, edge, false, target,
      )
      let length = @geo.get_length(points, @geo.great_circle_distance)
      assert_eq(
        segregated_edge_length(
          coordinates,
          geometries,
          source,
          edge,
          target,
          None,
        ),
        length,
      )
    }
  }
}

///|
test "segregated mixed graph work counts and alternating wall times" {
  for count in [128, 2048] {
    let { graph, annotations, coordinates, geometries, names, } = segregated_fixture(
      count,
    )
    let eager = SegregatedStats::new()
    let filtered = SegregatedStats::new()
    let expected = baseline_classification(
      graph,
      annotations,
      coordinates,
      geometries,
      names,
      stats=eager,
    ).to_array()
    let actual = find_segregated_nodes_in_graph(
      graph,
      annotations,
      coordinates,
      geometries,
      names,
      stats=filtered,
    )
    assert_eq(actual.to_array(), expected)
    assert_true(expected.length() > 0)
    assert_eq(filtered.edges, eager.edges)
    assert_eq(filtered.long_edges, eager.long_edges)
    assert_true(filtered.long_edges * 2 > filtered.edges)
    assert_eq(filtered.flagged, eager.flagged)
    assert_eq(filtered.no_inbound, eager.no_inbound)
    assert_eq(filtered.no_outbound, eager.no_outbound)
    assert_true(
      filtered.flagged > 0 &&
      filtered.no_inbound > 0 &&
      filtered.no_outbound > 0,
    )
    assert_eq(filtered.segments, eager.segments)
    assert_eq(eager.geometry_arrays, eager.edges)
    assert_eq(filtered.geometry_arrays, 0)
    assert_eq(eager.neighbor_lists, 2 * eager.edges)
    assert_eq(
      filtered.neighbor_lists,
      2 * (filtered.edges - filtered.long_edges - filtered.flagged) -
      filtered.no_inbound,
    )
    assert_true(filtered.neighbors < eager.neighbors)
    assert_true(filtered.sorts < eager.sorts)
    assert_eq(filtered.name_ids, eager.name_ids)
    assert_true(filtered.names > 0 && filtered.names < eager.names)
    assert_eq(filtered.angles, eager.angles)
    assert_true(filtered.close_lookups < eager.close_lookups)
    eager.report("eager")
    filtered.report("filtered")

    // Timed passes share the warmed graph. Neither allocates or updates
    // counters. Check every result after stopping the clock.
    let before : Array[Double] = []
    let after : Array[Double] = []
    for round in 0..<6 {
      for side in 0..<2 {
        if (round + side) % 2 == 0 {
          let start = @bench.monotonic_clock_start()
          let result = baseline_classification(
            graph, annotations, coordinates, geometries, names,
          )
          before.push(@bench.monotonic_clock_end(start))
          assert_eq(result.to_array(), expected)
        } else {
          let start = @bench.monotonic_clock_start()
          let result = find_segregated_nodes_in_graph(
            graph, annotations, coordinates, geometries, names,
          )
          after.push(@bench.monotonic_clock_end(start))
          assert_eq(result.to_array(), expected)
        }
      }
    }
    before.sort()
    after.sort()
    println(
      "segregated nodes=\{coordinates.length()} eager_median_us=\{(before[2] + before[3]) / 2.0} filtered_median_us=\{(after[2] + after[3]) / 2.0} eager_us=\{Repr(before)} filtered_us=\{Repr(after)}",
    )
  }
}
