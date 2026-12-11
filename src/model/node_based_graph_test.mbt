// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/node_based_graph.hpp

///|
test "node-based graph owns edge data in each slot" {
  let shared = @model.NodeBasedEdgeData::new()
  let edges : Array[@ds.InputEdge[@model.NodeBasedEdgeData]] = [
    { source: 0, target: 1, data: shared, },
    { source: 1, target: 0, data: shared, },
  ]
  let graph = @model.from_edges(2, edges)
  let forward_edge = @model.find_edge(graph, 0, 1)
  let forward = @model.get_edge_data(graph, forward_edge)
  forward.geometry_id = @base.GeometryID::new(7, true)
  forward.flags.road_classification.set_number_of_lanes(2)
  let backward = @model.get_edge_data(graph, @model.find_edge(graph, 1, 0))
  assert_eq(@model.get_edge_data(graph, forward_edge).geometry_id.id, 7)
  assert_true(@model.get_edge_data(graph, forward_edge).geometry_id.forward)
  assert_eq(backward.geometry_id.id, 0)
  assert_false(backward.geometry_id.forward)
  assert_eq(backward.flags.road_classification.get_number_of_lanes(), 0)
  assert_eq(shared.geometry_id.id, 0)
  assert_eq(shared.flags.road_classification.get_number_of_lanes(), 0)
}

///|
test "node-based graph preserves edge data when relocating and deleting slots" {
  let graph = @model.with_nodes(3)
  let shared = @model.NodeBasedEdgeData::new()
  ignore(@model.insert_edge(graph, 0, 1, shared))
  shared.geometry_id = @base.GeometryID::new(7, true)
  ignore(@model.insert_edge(graph, 0, 2, shared))
  ignore(@model.insert_edge(graph, 0, 2, shared))
  ignore(@model.insert_edge(graph, 0, 1, shared))
  let deleted_edge = @model.find_edge(graph, 0, 1)
  assert_eq(@model.get_edge_data(graph, deleted_edge).geometry_id.id, 0)
  assert_eq(@model.delete_edges_to(graph, 0, 1), 2)
  assert_eq(@model.get_out_degree(graph, 0), 2)
  let surviving_edge = @model.find_edge(graph, 0, 2)
  assert_eq(@model.get_edge_data(graph, surviving_edge).geometry_id.id, 7)
  let filtered = @model.filter(graph, _ => true)
  let edge = @model.find_edge(filtered, 0, 2)
  @model.get_edge_data(filtered, edge).geometry_id = @base.GeometryID::new(
    9, false,
  )
  assert_eq(@model.get_edge_data(graph, surviving_edge).geometry_id.id, 7)
  let copied = @model.copy(graph)
  assert_eq(@model.get_edge_capacity(copied), @model.get_edge_capacity(graph))
  assert_eq(
    @model.get_number_of_edges(copied),
    @model.get_number_of_edges(graph),
  )
  @model.set_target(copied, @model.find_edge(copied, 0, 2), 1)
  assert_eq(@model.find_edge(graph, 0, 1), @base.SPECIAL_EDGEID)
}

///|
test "node-based graph factory result is a dynamic graph" {
  fn dimensions(
    graph : @ds.DynamicGraph[@model.NodeBasedEdgeData],
  ) -> (Int32, Int32) {
    (graph.get_number_of_nodes(), graph.get_number_of_edges())
  }
  let graph : @model.NodeBasedDynamicGraph = @model.node_based_dynamic_graph_from_edges(
    2,
    [],
  )
  assert_eq(dimensions(graph), (2, 0))
}

///|
test "node-based graph factory orders split and two-way edges" {
  let flags : @model.NodeBasedEdgeClassification = {
    ..@model.NodeBasedEdgeClassification::new(),
    forward: true,
  }
  let one_way = @model.NodeBasedEdge::with_values(
    0,
    2,
    @base.to_alias(3),
    @base.to_alias(4),
    @base.to_alias(1.5),
    @base.GeometryID::new(8, true),
    1,
    flags,
  )
  let two_way = { ..one_way, target: 1, flags: { ..flags, backward: true, }, }
  let split = {
    ..one_way,
    source: 2,
    target: 1,
    flags: { ..flags, is_split: true, },
  }
  let graph = @model.node_based_dynamic_graph_from_edges(3, [
    split, one_way, two_way,
  ])
  assert_eq(@model.get_number_of_edges(graph), 5)
  assert_eq(@model.get_target(graph, 0), 1)
  assert_eq(@model.get_target(graph, 1), 2)
  assert_false(
    @model.get_edge_data(graph, @model.find_edge(graph, 1, 0)).reversed,
  )
  assert_true(
    @model.get_edge_data(graph, @model.find_edge(graph, 2, 0)).reversed,
  )
  assert_eq(@model.find_edge(graph, 1, 2), @base.SPECIAL_EDGEID)
  assert_eq(@model.get_directed_out_degree(graph, 2), 1)
  let edge = @model.get_edge_data(graph, @model.find_edge(graph, 0, 2))
  assert_eq(edge.geometry_id.id, 0)
  assert_false(edge.geometry_id.forward)
  assert_eq(edge.weight.value(), 3)
  assert_eq(edge.duration.value(), 4)
  assert_eq(edge.distance.value(), 1.5)
  assert_eq(edge.annotation_data, 1)
}

///|
test "edge compression compares classification and annotation fields" {
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: 0,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 1,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  }
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    annotation,
  ])
  let first = @model.NodeBasedEdgeData::new()
  first.annotation_data = 0
  let second = @model.NodeBasedEdgeData::new()
  second.annotation_data = 0
  assert_true(@model.can_be_compressed(first, second, node_data))
  second.reversed = true
  assert_true(@model.can_be_compressed(first, second, node_data))
  second.flags.road_classification.set_link_class(true)
  assert_false(@model.can_be_compressed(first, second, node_data))
}
