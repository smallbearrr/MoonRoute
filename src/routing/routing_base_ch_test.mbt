// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_ch.hpp, src/engine/routing_algorithms/routing_base_ch.cpp
// Original copyright notice retained below.

///|
priv struct CHTestFacade {
  graph : @ds.FilteredGraphView[@engine_datafacade.CHEdgeData]
}

///|
impl @engine_datafacade.AlgorithmDataFacade for CHTestFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.get_number_of_nodes().reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for CHTestFacade with fn get_number_of_edges(
  self,
) {
  self.graph.get_number_of_edges().reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for CHTestFacade with fn get_out_degree(
  self,
  node,
) {
  self.graph.get_out_degree(node).reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for CHTestFacade with fn get_target(
  self,
  edge,
) {
  self.graph.get_target(edge)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn get_edge_data(
  self,
  edge,
) {
  self.graph.get_edge_data(edge)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.graph.get_adjacent_edge_range(node)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn find_edge(
  self,
  from,
  to,
) {
  self.graph.find_edge(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn find_edge_in_either_direction(
  self,
  from,
  to,
) {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn find_edge_indicate_if_reverse(
  self,
  from,
  to,
) {
  self.graph.find_edge_indicate_if_reverse(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn find_smallest_edge(
  self,
  from,
  to,
  filter,
) {
  self.graph.find_smallest_edge(from, to, filter)
}

///|
fn ch_test_edge(
  source : @base.NodeID,
  target : @base.NodeID,
  weight : Int32,
  duration : Int32,
  distance : Float,
  forward~ : Bool = true,
  shortcut? : @base.NodeID,
) -> @ds.InputEdge[@engine_datafacade.CHEdgeData] {
  let data : @engine_datafacade.CHEdgeData = {
    turn_id: shortcut.unwrap_or(0),
    shortcut: shortcut is Some(_),
    weight: @base.to_alias(weight),
    duration,
    distance: @base.to_alias(distance),
    forward: if forward {
      1
    } else {
      0
    },
    backward: if forward {
      0
    } else {
      1
    },
  }
  { source, target, data, }
}

///|
test "CH search relaxes parallel edges and expands a shortcut across both directions" {
  let facade : CHTestFacade = {
    graph: @ds.FilteredGraphView::new(
      @ds.StaticGraph::new(3, [
        ch_test_edge(0, 1, 10, 10, 10.0),
        ch_test_edge(0, 1, 3, 3, 3.0),
        ch_test_edge(0, 2, 7, 7, 7.0, shortcut=1),
        ch_test_edge(2, 1, 4, 4, 4.0, forward=false),
      ]),
      [],
    ),
  }
  let engine = @engine_types.CHSearchEngineData::new()
  let forward : @engine_types.QueryHeap = @ds.QueryHeap::new(3)
  let reverse : @engine_types.QueryHeap = @ds.QueryHeap::new(3)
  forward.insert(0, @base.to_alias(-2), @engine_types.HeapData::new(0))
  reverse.insert(2, @base.to_alias(1), @engine_types.HeapData::new(2))
  let packed = []
  let weight = @routing.search_ch(engine, facade, forward, reverse, packed, [])
  assert_eq(weight.value(), 6)
  assert_eq(packed, [0U, 2U])
  assert_eq(forward.get_key(1).value(), 1)

  let edges = []
  @routing.unpack_path_ch_with_callback(facade, packed, (from, to, edge) => {
    edges.push((from, to, edge))
  })
  assert_eq(edges, [(0U, 1U, 1U), (1U, 2U, 3U)])
  let nodes = []
  @routing.unpack_edge(facade, 0, 2, nodes)
  assert_eq(nodes, [0U, 1U, 2U])
}

///|
test "CH forced self-loop respects the strict upper bound and selects metrics independently" {
  let facade : CHTestFacade = {
    graph: @ds.FilteredGraphView::new(
      @ds.StaticGraph::new(1, [
        ch_test_edge(0, 0, 12, 3, 15.0),
        ch_test_edge(0, 0, 8, 5, 20.0),
        ch_test_edge(0, 0, 8, 7, 25.0),
        ch_test_edge(0, 0, 2, 1, 10.0, forward=false),
      ]),
      [],
    ),
  }
  let engine = @engine_types.CHSearchEngineData::new()
  let forward : @engine_types.QueryHeap = @ds.QueryHeap::new(1)
  let reverse : @engine_types.QueryHeap = @ds.QueryHeap::new(1)
  for
    (upper_bound, expected_weight, expected_path) in [
      (3, @base.invalid_edge_weight.value(), []),
      (4, 3, [0U, 0U]),
    ] {
    forward.clear()
    reverse.clear()
    forward.insert(0, @base.to_alias(1), @engine_types.HeapData::new(0))
    reverse.insert(0, @base.to_alias(0), @engine_types.HeapData::new(0))
    let packed = []
    let weight = @routing.search_ch(
      engine,
      facade,
      forward,
      reverse,
      packed,
      [0U],
      weight_upper_bound=@base.to_alias(upper_bound),
    )
    // Both heaps can use a differently oriented self-loop.
    assert_eq(weight.value(), expected_weight)
    assert_eq(packed, expected_path)
  }
  let (weight, weight_distance) = @routing.get_loop_metric(facade, 0)
  let (duration, duration_distance) = @routing.get_loop_metric_duration(
    facade, 0,
  )
  assert_eq(weight.value(), 8)
  assert_eq(weight_distance.value(), 20.0)
  assert_eq(duration.value(), 3)
  assert_eq(duration_distance.value(), 15.0)
}
