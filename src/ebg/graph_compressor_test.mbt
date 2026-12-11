// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/graph_compressor.cpp

///|
priv struct CompressorTestEnvironment {
  properties : @model.ProfileProperties
  turn_callback : (@profile_api.ExtractionTurn) -> Unit
  scripting_state : @profile_api.ScriptingEnvironmentState
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn state(
  self,
) {
  self.scripting_state
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_profile_properties(
  self,
) {
  self.properties
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_excludable_classes(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_class_names(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_name_suffix_list(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_restrictions(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn get_relations(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn process_turn(
  self,
  turn,
) {
  (self.turn_callback)(turn)
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn process_segment(
  _,
  _,
) {

}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn process_relation(
  _,
  _,
) {

}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn process_elements(
  _,
  _,
  _,
  _,
) {

}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn has_location_dependent_data(
  _,
) {
  false
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn needs_way_locations(
  _,
) {
  false
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn observes_nodes_for_driving_side(
  _,
) {
  false
}

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn observe_nodes_for_driving_side(
  _,
  _,
) {

}

///|
fn make_unit_edge(
  source : @base.NodeID,
  target : @base.NodeID,
) -> @ds.InputEdge[@ebg.EdgeData] {
  {
    source,
    target,
    data: @model.NodeBasedEdgeData::with_values(
      @base.to_alias(1),
      @base.to_alias(1),
      @base.to_alias(1.0),
      @base.GeometryID::new(0, false),
      false,
      @model.NodeBasedEdgeClassification::new(),
      0,
    ),
  }
}

///|
fn make_unit_edges(
  endpoints : ArrayView[(@base.NodeID, @base.NodeID)],
) -> Array[@ds.InputEdge[@ebg.EdgeData]] {
  endpoints.map(pair => make_unit_edge(pair.0, pair.1))
}

///|
fn default_annotation() -> @model.NodeBasedEdgeAnnotation {
  {
    string_view_id: 0,
    lane_description_id: 0,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    is_left_hand_driving: false,
  }
}

///|
fn compatible(
  graph : @model.NodeBasedDynamicGraph,
  annotations : ArrayView[@model.NodeBasedEdgeAnnotation],
  first : @base.EdgeID,
  second : @base.EdgeID,
) -> Bool {
  let first = @model.get_edge_data(graph, first)
  let second = @model.get_edge_data(graph, second)
  first.flags == second.flags &&
  first.reversed == second.reversed &&
  annotations[first.annotation_data.reinterpret_as_int()].can_combine_with(
    annotations[second.annotation_data.reinterpret_as_int()],
  )
}

///|
fn compress_test_graph(
  graph : @model.NodeBasedDynamicGraph,
  annotations : ArrayView[@model.NodeBasedEdgeAnnotation],
) -> Unit raise {
  let environment : CompressorTestEnvironment = {
    properties: @model.ProfileProperties::new(),
    turn_callback: _ => (),
    scripting_state: @profile_api.ScriptingEnvironmentState::new(),
  }
  @ebg.GraphCompressor::new().compress(
    environment,
    @profile_api.ScriptingEnvironment::state(environment),
    [],
    [],
    graph,
    annotations,
    @model.CompressedEdgeContainer::new(),
  )
}

///|
test "unit_tests/extractor/graph_compressor.cpp::graph_compressor/long_road_test" {
  let annotations = [default_annotation()]
  let edges = make_unit_edges([
    (0, 1),
    (1, 0),
    (1, 2),
    (2, 1),
    (2, 3),
    (3, 2),
    (3, 4),
    (4, 3),
  ])
  let graph = @model.from_edges(5, edges)
  assert_true(compatible(graph, annotations, 0, 2))
  assert_true(compatible(graph, annotations, 2, 4))
  assert_true(compatible(graph, annotations, 4, 6))

  compress_test_graph(graph, annotations)
  assert_eq(@model.find_edge(graph, 0, 1), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 1, 2), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 2, 3), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 3, 4), @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 0, 4) != @base.SPECIAL_EDGEID)
}

///|
test "unit_tests/extractor/graph_compressor.cpp::graph_compressor/loop_test" {
  let annotations = [default_annotation()]
  let edges = make_unit_edges([
    (0, 1),
    (0, 5),
    (1, 0),
    (1, 2),
    (2, 1),
    (2, 3),
    (3, 2),
    (3, 4),
    (4, 3),
    (4, 5),
    (5, 0),
    (5, 4),
  ])
  let graph = @model.from_edges(6, edges)
  assert_eq(edges.length(), 12)
  for index in 0..<12 {
    assert_true(
      compatible(
        graph,
        annotations,
        index.reinterpret_as_uint(),
        ((index + 1) % 12).reinterpret_as_uint(),
      ),
    )
  }

  compress_test_graph(graph, annotations)
  assert_eq(@model.find_edge(graph, 5, 0), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 0, 1), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 1, 2), @base.SPECIAL_EDGEID)
  assert_eq(@model.find_edge(graph, 2, 3), @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 5, 3) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 3, 4) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 4, 5) != @base.SPECIAL_EDGEID)
}

///|
test "unit_tests/extractor/graph_compressor.cpp::graph_compressor/t_intersection" {
  let annotations = [default_annotation()]
  let edges = make_unit_edges([(0, 1), (1, 0), (1, 2), (1, 3), (2, 1), (3, 1)])
  let graph = @model.from_edges(4, edges)
  for index in 0..<5 {
    assert_true(
      compatible(
        graph,
        annotations,
        index.reinterpret_as_uint(),
        (index + 1).reinterpret_as_uint(),
      ),
    )
  }

  compress_test_graph(graph, annotations)
  assert_true(@model.find_edge(graph, 0, 1) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 1, 2) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 1, 3) != @base.SPECIAL_EDGEID)
}

///|
test "unit_tests/extractor/graph_compressor.cpp::graph_compressor/street_name_changes" {
  let annotation = default_annotation()
  let annotations = [annotation, { ..annotation, string_view_id: 1, }]
  let edges = make_unit_edges([(0, 1), (1, 0), (1, 2), (2, 1)])
  edges[2].data.annotation_data = 1
  edges[3].data.annotation_data = 1
  let graph = @model.from_edges(5, edges)
  assert_true(compatible(graph, annotations, 0, 1))
  assert_true(compatible(graph, annotations, 2, 3))

  compress_test_graph(graph, annotations)
  assert_true(@model.find_edge(graph, 0, 1) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 1, 2) != @base.SPECIAL_EDGEID)
}

///|
test "unit_tests/extractor/graph_compressor.cpp::graph_compressor/direction_changes" {
  let annotations = [default_annotation()]
  let edges = make_unit_edges([(0, 1), (1, 0), (1, 2), (2, 1)])
  edges[1].data.reversed = true
  let graph = @model.from_edges(5, edges)

  compress_test_graph(graph, annotations)
  assert_true(@model.find_edge(graph, 0, 1) != @base.SPECIAL_EDGEID)
  assert_true(@model.find_edge(graph, 1, 2) != @base.SPECIAL_EDGEID)
}

///|
test "contracting an obstacle node updates directional geometry and turn paths" {
  let turns : Array[(@base.NodeID, @base.NodeID, @base.NodeID, Bool)] = []
  let environment : CompressorTestEnvironment = {
    properties: { ..@model.ProfileProperties::new(), weight_precision: 2, },
    scripting_state: @profile_api.ScriptingEnvironmentState::new(),
    turn_callback: turn => {
      turns.push((turn.from, turn.via, turn.to, turn.has_traffic_light))
      if turn.has_traffic_light {
        turn.weight = 1.375
        turn.duration = 2.25
      }
    },
  }
  let state = @profile_api.ScriptingEnvironment::state(environment)
  state.obstacle_map.emplace(1, 2, @osm_ext.Obstacle::new(Stop))
  state.obstacle_map.emplace(0, 1, @osm_ext.Obstacle::new(TrafficSignals))
  let restriction = @model.TurnRestriction::new(
    NodePath({ from: 1, via: 2, to: 3, }),
  )

  let annotation = default_annotation()
  let annotations = [
    { ..annotation, lane_description_id: 10, },
    { ..annotation, lane_description_id: 20, },
  ]
  let edges = make_unit_edges([(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2)])
  edges[2].data.annotation_data = 1
  edges[3].data.annotation_data = 1
  let graph = @model.from_edges(4, edges)
  let geometry = @model.CompressedEdgeContainer::new()
  @ebg.GraphCompressor::new().compress(
    environment,
    state,
    [restriction],
    [],
    graph,
    annotations,
    geometry,
  )

  let forward = @model.find_edge(graph, 0, 2)
  let backward = @model.find_edge(graph, 2, 0)
  let forward_data = @model.get_edge_data(graph, forward)
  let backward_data = @model.get_edge_data(graph, backward)
  assert_eq(turns, [(2, 1, 0, false), (0, 1, 2, true)])
  assert_eq(@base.from_alias(forward_data.weight), 139)
  assert_eq(@base.from_alias(forward_data.duration), 24)
  assert_eq(@base.from_alias(forward_data.distance), 2.0)
  assert_eq(forward_data.annotation_data, 1)
  assert_eq(@base.from_alias(backward_data.weight), 2)
  assert_eq(@base.from_alias(backward_data.duration), 2)
  assert_eq(backward_data.annotation_data, 0)
  let bucket = geometry.get_bucket_reference(forward)
  assert_eq(bucket.map(segment => segment.node_id), [1, 1, 2])
  assert_eq(@base.from_alias(bucket[1].weight), 137)
  assert_eq(@base.from_alias(bucket[1].duration), 22)
  assert_true(geometry.is_trivial(@model.find_edge(graph, 2, 3)))
  assert_true(restriction.turn_path == NodePath({ from: 0, via: 2, to: 3, }))
  assert_true(state.obstacle_map.any_for(0, 2, type_filter=Stop))
  assert_false(state.obstacle_map.any_for(1, 2, type_filter=Stop))
}
