// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/intersection_analysis_tests.cpp, src/extractor/intersection/mergable_road_detector.cpp, include/extractor/intersection/node_based_graph_walker.hpp

///|
fn test_edge(
  source : UInt32,
  target : UInt32,
  allowed~ : Bool = true,
  roundabout~ : Bool = false,
  forward~ : Bool = false,
  annotation~ : UInt32 = 0,
) -> @ds.InputEdge[@model.NodeBasedEdgeData] {
  let flags = @model.NodeBasedEdgeClassification::with_values(
    forward,
    false,
    false,
    roundabout,
    false,
    false,
    false,
    @model.RoadClassification::new(),
    0,
    0,
  )
  {
    source,
    target,
    data: @model.NodeBasedEdgeData::with_values(
      @base.to_alias(1),
      @base.to_alias(1),
      @base.to_alias(1.0),
      @base.GeometryID::new(0, false),
      !allowed,
      flags,
      annotation,
    ),
  }
}

///|
fn connectivity_at(
  graph : @model.NodeBasedDynamicGraph,
  node_data : @model.EdgeBasedNodeDataContainer,
  restrictions : @restriction_graph.RestrictionMap,
  obstacles : @osm_ext.ObstacleMap,
  geometries : Array[@model.IntersectionEdgeGeometry],
  lanes : @model.TurnLanesIndexedArray,
  node : UInt32,
) -> Array[Bool] raise @base.Exception {
  let result : Array[Bool] = []
  let incoming = get_incoming_edges(graph, node)
  let outgoing = get_outgoing_edges(graph, node)
  for from in incoming {
    for to in outgoing {
      result.push(
        is_turn_allowed(
          graph,
          node_data,
          restrictions,
          obstacles,
          geometries[:],
          lanes,
          from,
          to,
        ),
      )
    }
  }
  result
}

///|
test "unit_tests/extractor/intersection_analysis_tests.cpp::intersection_analysis_tests/simple_intersection_connectivity" {
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = [
    test_edge(0, 2, allowed=true, annotation=1),
    test_edge(0, 5),
    test_edge(1, 2),
    test_edge(2, 0),
    test_edge(2, 1),
    test_edge(2, 3, allowed=false),
    test_edge(2, 4),
    test_edge(3, 2),
    test_edge(4, 2, allowed=false),
    test_edge(5, 0, allowed=false),
    test_edge(5, 6),
    test_edge(6, 5),
    test_edge(6, 7),
    test_edge(7, 6),
  ]
  let graph = @model.NodeBasedDynamicGraph::from_edges(8, edges[:])
  let annotations : Array[@model.NodeBasedEdgeAnnotation] = [
    {
      string_view_id: @base.EMPTY_STRINGVIEWID,
      lane_description_id: 0,
      classes: @model.INVALID_CLASS_DATA,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
    {
      string_view_id: @base.EMPTY_STRINGVIEWID,
      lane_description_id: 1,
      classes: @model.INVALID_CLASS_DATA,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
  ]
  let turn_restrictions = [
    @model.TurnRestriction::new(@model.NodePath({ from: 0, via: 2, to: 1, })),
  ]
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.emplace(
    @base.SPECIAL_NODEID,
    6,
    @osm_ext.Obstacle::new(@osm_ext.Type::Barrier),
  )
  obstacles.sort()
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(
    Array::make(@model.get_number_of_edges(graph), {
      geometry_id: @base.GeometryID::default(),
      component_id: { id: @base.INVALID_COMPONENTID, is_tiny: false, },
      annotation_id: 0,
      segregated: false,
    }),
    annotations,
  )
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph(turn_restrictions),
  )
  let lanes : @model.TurnLanesIndexedArray = {
    offsets: [0U, 0U, 3U],
    masks: [
      @model.uturn | @model.left,
      @model.straight,
      @model.straight | @model.right,
    ],
  }
  let geometries : Array[@model.IntersectionEdgeGeometry] = [
    {
      eid: 0,
      initial_bearing: 180.0,
      perceived_bearing: 180.0,
      segment_length: 10.0,
    },
    {
      eid: 1,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
    },
    {
      eid: 2,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
    },
    {
      eid: 3,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
    },
    {
      eid: 4,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
    },
    {
      eid: 5,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
    },
    {
      eid: 6,
      initial_bearing: 180.0,
      perceived_bearing: 180.0,
      segment_length: 10.0,
    },
    {
      eid: 7,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
    },
    {
      eid: 8,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
    },
    {
      eid: 9,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
    },
    {
      eid: 10,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
    },
    {
      eid: 11,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
    },
    {
      eid: 12,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
    },
    {
      eid: 13,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
    },
  ]
  assert_eq(get_incoming_edges(graph, 2).length(), 3)
  assert_eq(get_outgoing_edges(graph, 2).length(), 4)
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 0,
    ),
    [true, true],
  )
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 1,
    ),
    [true],
  )
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 2,
    ),
    [
      true, false, false, true, true, false, false, true, true, true, false, true,
    ],
  )
  assert_true(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 3,
    ).is_empty(),
  )
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 4,
    ),
    [false],
  )
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 5,
    ),
    [false, true, false, true],
  )
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 6,
    ),
    [true, false, false, true],
  )
}

///|
test "unit_tests/extractor/intersection_analysis_tests.cpp::intersection_analysis_tests/roundabout_intersection_connectivity" {
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = [
    test_edge(0, 1, allowed=false, forward=true),
    test_edge(0, 2, roundabout=true, forward=true),
    test_edge(0, 3, allowed=false, forward=true),
    test_edge(0, 4, forward=true),
    test_edge(0, 5, allowed=false, roundabout=true, forward=true),
    test_edge(0, 6, forward=true),
    test_edge(1, 0, forward=true),
    test_edge(2, 0, allowed=false, roundabout=true, forward=true),
    test_edge(3, 0, forward=true),
    test_edge(4, 0, allowed=false, forward=true),
    test_edge(5, 0, roundabout=true, forward=true),
    test_edge(6, 0, allowed=false, forward=true),
  ]
  let graph = @model.NodeBasedDynamicGraph::from_edges(7, edges[:])
  let node_data = @model.EdgeBasedNodeDataContainer::new(
    number_of_edge_based_nodes=@model.get_number_of_edges(graph),
  )
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph([]),
  )
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let lanes : @model.TurnLanesIndexedArray = { offsets: [], masks: [], }
  let geometries : Array[@model.IntersectionEdgeGeometry] = [
    {
      eid: 0,
      initial_bearing: 315.0,
      perceived_bearing: 315.0,
      segment_length: 10.0,
    },
    {
      eid: 1,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
    },
    {
      eid: 2,
      initial_bearing: 45.0,
      perceived_bearing: 45.0,
      segment_length: 10.0,
    },
    {
      eid: 3,
      initial_bearing: 225.0,
      perceived_bearing: 225.0,
      segment_length: 10.0,
    },
    {
      eid: 4,
      initial_bearing: 180.0,
      perceived_bearing: 180.0,
      segment_length: 10.0,
    },
    {
      eid: 5,
      initial_bearing: 135.0,
      perceived_bearing: 135.0,
      segment_length: 10.0,
    },
    {
      eid: 6,
      initial_bearing: 135.0,
      perceived_bearing: 135.0,
      segment_length: 10.0,
    },
    {
      eid: 7,
      initial_bearing: 180.0,
      perceived_bearing: 180.0,
      segment_length: 10.0,
    },
    {
      eid: 8,
      initial_bearing: 225.0,
      perceived_bearing: 225.0,
      segment_length: 10.0,
    },
    {
      eid: 9,
      initial_bearing: 45.0,
      perceived_bearing: 45.0,
      segment_length: 10.0,
    },
    {
      eid: 10,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
    },
    {
      eid: 11,
      initial_bearing: 315.0,
      perceived_bearing: 315.0,
      segment_length: 10.0,
    },
  ]
  assert_eq(get_incoming_edges(graph, 0).length(), 3)
  assert_eq(get_outgoing_edges(graph, 0).length(), 6)
  assert_eq(
    connectivity_at(
      graph, node_data, restrictions, obstacles, geometries, lanes, 0,
    ),
    [
      false, true, false, false, false, true, false, true, false, true, false, false,
      false, true, false, true, false, true,
    ],
  )
}

///|
test "intersection view keeps normalized near-u-turn order" {
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = [
    test_edge(0, 1),
    test_edge(1, 0),
    test_edge(1, 2),
    test_edge(1, 3),
    test_edge(2, 1),
    test_edge(3, 1),
  ]
  let graph = @model.NodeBasedDynamicGraph::from_edges(4, edges[:])
  let node_data = @model.EdgeBasedNodeDataContainer::new(
    number_of_annotations=1,
  )
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph([]),
  )
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let lanes : @model.TurnLanesIndexedArray = { offsets: [], masks: [], }
  let geometries : Array[@model.IntersectionEdgeGeometry] = [
    {
      eid: 0,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
    },
    {
      eid: 1,
      initial_bearing: 180.0,
      perceived_bearing: 180.0,
      segment_length: 10.0,
    },
    {
      eid: 2,
      initial_bearing: 170.0,
      perceived_bearing: 190.0,
      segment_length: 10.0,
    },
    {
      eid: 3,
      initial_bearing: 175.0,
      perceived_bearing: 175.0,
      segment_length: 10.0,
    },
  ]
  let result = convert_to_intersection_view(
    graph,
    node_data,
    restrictions,
    obstacles,
    geometries[:],
    lanes,
    { node: 0, edge: 0, },
    get_outgoing_edges(graph, 1)[:],
    ([] : Array[UInt32])[:],
  )
  assert_eq(result.length(), 2)
  assert_eq(result[0].eid, 2U)
  assert_eq(result[0].angle, 0.0)
  assert_eq(result[1].eid, 3U)
  assert_eq(result[1].angle, 5.0)
}

///|
test "unit_tests/extractor/intersection_analysis_tests.cpp::intersection_analysis_tests/skip_degree_two_nodes" {
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = [
    test_edge(0, 1),
    test_edge(1, 0),
    test_edge(1, 2),
    test_edge(2, 1, allowed=false),
    test_edge(2, 3),
    test_edge(3, 2),
    test_edge(3, 4),
    test_edge(4, 3),
    test_edge(4, 5),
    test_edge(4, 6, allowed=false),
    test_edge(5, 4, allowed=false),
    test_edge(6, 4),
    test_edge(7, 8),
    test_edge(7, 9),
    test_edge(8, 7),
    test_edge(8, 9),
    test_edge(9, 7),
    test_edge(9, 8),
  ]
  let graph = @model.NodeBasedDynamicGraph::from_edges(10, edges[:])
  // Contract node 3 while retaining the edge IDs at its neighbors.
  @model.set_target(graph, @model.find_edge(graph, 2U, 3U), 4U)
  @model.set_target(graph, @model.find_edge(graph, 4U, 3U), 2U)
  ignore(@model.delete_edges_to(graph, 3U, 2U))
  ignore(@model.delete_edges_to(graph, 3U, 4U))
  assert_eq(@model.find_edge(graph, 4U, 2U), 7U)

  let tests : Array[(@model.IntersectionEdge, UInt32)] = [
    ({ node: 0, edge: 0, }, 4),
    ({ node: 4, edge: 7, }, 0),
    ({ node: 5, edge: 10, }, 4),
    ({ node: 6, edge: 11, }, 4),
    ({ node: 7, edge: 12, }, 7),
  ]
  for (road, expected) in tests {
    let result = skip_degree_two_nodes(graph, road)
    assert_eq(@model.get_target(graph, result.edge), expected)
  }
  let long_edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = Array(
    capacity=2004,
  )
  for index in 0..<1003 {
    let node = index.reinterpret_as_uint()
    if index > 0 {
      long_edges.push(test_edge(node, node - 1U))
    }
    if index < 1002 {
      long_edges.push(test_edge(node, node + 1U))
    }
  }
  let long_graph = @model.NodeBasedDynamicGraph::from_edges(1003, long_edges[:])
  let long_result = skip_degree_two_nodes(long_graph, { node: 0, edge: 0, })
  assert_eq(@model.get_target(long_graph, long_result.edge), 1002U)
}

///|
test "a shared reference alone does not make a named traffic island" {
  let edges = [
    test_edge(0, 1),
    test_edge(0, 2, allowed=false),
    test_edge(0, 4),
    test_edge(1, 0, allowed=false),
    test_edge(1, 3),
    test_edge(2, 0),
    test_edge(2, 3, allowed=false),
    test_edge(3, 1, allowed=false),
    test_edge(3, 2),
    test_edge(3, 5),
    test_edge(4, 0),
    test_edge(5, 3),
  ]
  let graph = @model.NodeBasedDynamicGraph::from_edges(6, edges[:])
  let coordinates = [
    coordinate(0, 0),
    coordinate(90, 15),
    coordinate(90, -15),
    coordinate(180, 0),
    coordinate(-45, 0),
    coordinate(225, 0),
  ]
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    {
      string_view_id: 5U,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: @model.INVALID_CLASS_DATA,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
  ])
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph([]),
  )
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let geometries = @model.CompressedEdgeContainer::new()
  let lanes : @model.TurnLanesIndexedArray = { offsets: [], masks: [], }
  let left = test_branch_geometry(graph, coordinates, 1U)
  let right = test_branch_geometry(graph, coordinates, 2U)
  // Each record holds name, destinations, pronunciation, ref and exits.
  let ref_only = @model.StringTable::new(
    @ds.IndexedData::new(
      [0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 3U, 3U],
      b"A12".to_array(),
    ),
  )
  let named = @model.StringTable::new(
    @ds.IndexedData::new(
      [0U, 0U, 0U, 0U, 0U, 0U, 4U, 4U, 4U, 7U, 7U],
      b"MainA12".to_array(),
    ),
  )
  for (strings, expected) in [(ref_only, false), (named, true)] {
    let detector = MergableRoadDetector::new(
      graph,
      node_data,
      coordinates,
      geometries,
      restrictions,
      obstacles,
      lanes,
      strings,
      @model.SuffixTable::SuffixTable([]),
    )
    assert_eq(detector.can_merge_road(0U, left, right), expected)
  }
}

///|
fn test_branch_geometry(
  graph : @model.NodeBasedDynamicGraph,
  coordinates : Array[@geo.Coordinate],
  target : @base.NodeID,
) -> @model.IntersectionEdgeGeometry {
  let start = coordinates[0]
  let end = coordinates[target.reinterpret_as_int()]
  let bearing = @geo.bearing(start, end)
  {
    eid: @model.find_edge(graph, 0U, target),
    initial_bearing: bearing,
    perceived_bearing: bearing,
    segment_length: @geo.great_circle_distance(start, end),
  }
}

///|
test "callers can replace accumulator results before reuse" {
  let graph = @model.with_nodes(2U)
  ignore(@model.insert_edge(graph, 0U, 1U, @model.NodeBasedEdgeData::new()))
  let edge = @model.find_edge(graph, 0U, 1U)
  let start = coordinate(0, 0)
  let end = coordinate(100, 0)
  let coordinates = [start, end]
  let geometries = @model.CompressedEdgeContainer::new()
  let extractor = CoordinateExtractor::new(graph, geometries, coordinates)
  let length = LengthLimitedCoordinateAccumulator::new(extractor, 40.0)
  RoadAccumulator::update(length, 0U, edge, 1U)
  let previous_coordinates = length.coordinates
  length.set_coordinates([])
  length.set_accumulated_length(0.0)
  RoadAccumulator::update(length, 0U, edge, 1U)
  assert_eq(previous_coordinates, [start, end])
  assert_eq(length.coordinates, previous_coordinates)
  assert_false(physical_equal(length.coordinates, previous_coordinates))

  let finder = IntersectionFinderAccumulator::new(
    1,
    graph,
    @model.EdgeBasedNodeDataContainer::new(),
    coordinates,
    geometries,
    @restriction_graph.new_restriction_map(
      @restriction_graph.construct_restriction_graph([]),
    ),
    @osm_ext.ObstacleMap::new(),
    { offsets: [], masks: [], },
  )
  let view : @model.IntersectionView = []
  finder.set_hops(1)
  finder.set_nid(1U)
  finder.set_via_edge_id(@base.SPECIAL_EDGEID)
  finder.set_intersection(view)
  assert_true(RoadAccumulator::terminate(finder))
  assert_eq(finder.hops, 0)
  assert_eq(finder.nid, 1U)
  assert_eq(finder.via_edge_id, @base.SPECIAL_EDGEID)
  assert_eq(finder.intersection, view)
  assert_false(physical_equal(finder.intersection, view))
}

///|
test "accumulators independently extend the same seed coordinates" {
  let graph = @model.with_nodes(2U)
  ignore(@model.insert_edge(graph, 0U, 1U, @model.NodeBasedEdgeData::new()))
  let edge = @model.find_edge(graph, 0U, 1U)
  let start = coordinate(0, 0)
  let end = coordinate(100, 0)
  let seed = coordinate(-100, 0)
  let coordinates = [seed]
  let extractor = CoordinateExtractor::new(
    graph,
    @model.CompressedEdgeContainer::new(),
    [start, end],
  )
  let first = LengthLimitedCoordinateAccumulator::new(extractor, 40.0)
  let second = LengthLimitedCoordinateAccumulator::new(extractor, 40.0)
  first.set_coordinates(coordinates)
  second.set_coordinates(coordinates)

  RoadAccumulator::update(first, 0U, edge, 1U)

  assert_eq(first.coordinates, [seed, start, end])
  assert_eq(second.coordinates, [seed])
  assert_eq(coordinates, [seed])
}

///|
test "finder keeps its assigned intersection when the caller adds a road" {
  let finder = IntersectionFinderAccumulator::new(
    2,
    @model.new(),
    @model.EdgeBasedNodeDataContainer::new(),
    [],
    @model.CompressedEdgeContainer::new(),
    @restriction_graph.new_restriction_map(
      @restriction_graph.construct_restriction_graph([]),
    ),
    @osm_ext.ObstacleMap::new(),
    { offsets: [], masks: [], },
  )
  let uturn : @model.IntersectionViewData = {
    eid: 0U,
    initial_bearing: 0.0,
    perceived_bearing: 0.0,
    segment_length: 10.0,
    entry_allowed: true,
    angle: 0.0,
  }
  let straight = { ..uturn, eid: 1U, angle: 180.0, }
  let view = [uturn, straight]
  finder.set_hops(1)
  finder.set_intersection(view)
  assert_false(RoadAccumulator::terminate(finder))

  view.push({ ..uturn, eid: 2U, angle: 270.0, })

  assert_false(RoadAccumulator::terminate(finder))
  assert_eq(finder.hops, 1)
  assert_eq(finder.intersection, [uturn, straight])
}
