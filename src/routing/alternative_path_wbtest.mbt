// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/alternative_path.hpp, src/engine/routing_algorithms/alternative_path_ch.cpp, src/engine/routing_algorithms/alternative_path_mld.cpp

///|
priv struct AlternativeCHTestFacade {
  graph : @ds.FilteredGraphView[@engine_datafacade.CHEdgeData]
}

///|
impl @engine_datafacade.AlgorithmDataFacade for AlternativeCHTestFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.get_number_of_nodes().reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for AlternativeCHTestFacade with fn get_number_of_edges(
  self,
) {
  self.graph.get_number_of_edges().reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for AlternativeCHTestFacade with fn get_out_degree(
  self,
  node,
) {
  self.graph.get_out_degree(node).reinterpret_as_uint()
}

///|
impl @engine_datafacade.AlgorithmDataFacade for AlternativeCHTestFacade with fn get_target(
  self,
  edge,
) {
  self.graph.get_target(edge)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn get_edge_data(
  self,
  edge,
) {
  self.graph.get_edge_data(edge)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.graph.get_adjacent_edge_range(node)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn find_edge(
  self,
  from,
  to,
) {
  self.graph.find_edge(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn find_edge_in_either_direction(
  self,
  from,
  to,
) {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn find_edge_indicate_if_reverse(
  self,
  from,
  to,
) {
  self.graph.find_edge_indicate_if_reverse(from, to)
}

///|
impl @engine_datafacade.CHAlgorithmDataFacade for AlternativeCHTestFacade with fn find_smallest_edge(
  self,
  from,
  to,
  filter,
) {
  self.graph.find_smallest_edge(from, to, filter)
}

///|
fn alternative_ch_test_edge(
  source : @base.NodeID,
  target : @base.NodeID,
  weight : Int32,
  forward~ : Bool = true,
  shortcut? : @base.NodeID,
) -> @ds.InputEdge[@engine_datafacade.CHEdgeData] {
  let data : @engine_datafacade.CHEdgeData = {
    turn_id: shortcut.unwrap_or(0),
    shortcut: shortcut is Some(_),
    weight: @base.to_alias(weight),
    duration: weight,
    distance: @base.to_alias(0.0F),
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
test "CH via test descends into a shortcut at the weight threshold" {
  let facade : AlternativeCHTestFacade = {
    graph: @ds.FilteredGraphView::new(
      @ds.StaticGraph::new(4, [
        alternative_ch_test_edge(0, 1, 5),
        alternative_ch_test_edge(0, 2, 10, shortcut=1),
        alternative_ch_test_edge(1, 2, 5),
        alternative_ch_test_edge(2, 3, 5),
      ]),
      [],
    ),
  }
  guard ch_test_boundary(facade, [0U, 2U], 0, @base.to_alias(5), false)
    is Some((node, weight)) else {
    fail("missing forward test boundary")
  }
  assert_eq((node, weight.value()), (1U, 5))
  guard ch_test_boundary(facade, [0U, 2U], 2, @base.to_alias(5), true)
    is Some((node, weight)) else {
    fail("missing reverse test boundary")
  }
  assert_eq((node, weight.value()), (1U, 5))
  assert_true(
    ch_candidate_passes_t_test(
      @engine_types.CHSearchEngineData::new(),
      facade,
      4,
      {
        weight: @base.to_alias(15),
        first: [0U, 2U],
        second: [2U, 3U],
        first_middle: 0,
        second_middle: 3,
      },
      @base.to_alias(20),
      @base.to_alias(0),
    ),
  )
}

///|
test "CH via test accepts a segment with a cheaper bypass" {
  let facade : AlternativeCHTestFacade = {
    graph: @ds.FilteredGraphView::new(
      @ds.StaticGraph::new(3, [
        alternative_ch_test_edge(0, 1, 5),
        alternative_ch_test_edge(0, 2, 1),
        alternative_ch_test_edge(1, 2, 5),
      ]),
      [],
    ),
  }
  assert_true(
    ch_candidate_passes_t_test(
      @engine_types.CHSearchEngineData::new(),
      facade,
      3,
      {
        weight: @base.to_alias(10),
        first: [0U, 1U],
        second: [1U, 2U],
        first_middle: 0,
        second_middle: 2,
      },
      @base.to_alias(10),
      @base.to_alias(0),
    ),
  )
}

///|
test "MLD via test rejects a detour with insufficient plateau length" {
  let forward : @engine_types.MLDQueryHeap = @ds.QueryHeap::new(5)
  let reverse : @engine_types.MLDQueryHeap = @ds.QueryHeap::new(5)
  forward.insert(
    0,
    @base.to_alias(0),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(0),
  )
  forward.insert(
    1,
    @base.to_alias(10),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(0),
  )
  forward.insert(
    2,
    @base.to_alias(50),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(1),
  )
  forward.insert(
    3,
    @base.to_alias(1),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(2),
  )
  forward.insert(
    4,
    @base.to_alias(5),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(0),
  )
  reverse.insert(
    0,
    @base.to_alias(100),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(1),
  )
  reverse.insert(
    1,
    @base.to_alias(70),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(2),
  )
  reverse.insert(
    2,
    @base.to_alias(50),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(3),
  )
  reverse.insert(
    3,
    @base.to_alias(0),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(3),
  )
  reverse.insert(
    4,
    @base.to_alias(60),
    @engine_types.MultiLayerDijkstraHeapData::new_from_parent(3),
  )
  let accepted = mld_candidate_passes_local_optimality(
    forward,
    reverse,
    { node: 2, weight: @base.to_alias(100), },
    [(0U, 4U, false), (4U, 2U, false), (2U, 3U, false)],
    [(0U, 1U, false), (1U, 2U, false), (2U, 3U, false)],
    {
      ..default_alternative_path_parameters(),
      k_at_least_optimal_around_via_by: 0.1,
    },
  )
  assert_false(accepted)
}

///|
test "MLD skips the first ranked equal-weight via before removing primary-path nodes" {
  let ranked = rank_mld_alternative_vias(
    [
      { node: 3, weight: @base.to_alias(90), },
      { node: 2, weight: @base.to_alias(90), },
    ],
    [(0U, 3U, false)],
    180.0,
  )
  assert_true(ranked.is_empty())
}

///|
test "MLD keeps the first weight record for a repeated via node in a short list" {
  let ranked = rank_mld_alternative_vias(
    [
      { node: 2, weight: @base.to_alias(166), },
      { node: 3, weight: @base.to_alias(131), },
      { node: 2, weight: @base.to_alias(148), },
    ],
    [(0U, 3U, false), (3U, 7U, false)],
    262.0,
  )
  assert_eq(ranked.map(via => (via.node, via.weight.value())), [(2U, 166)])
}
