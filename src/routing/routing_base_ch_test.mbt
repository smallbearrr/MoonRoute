// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_ch.hpp, src/engine/routing_algorithms/routing_base_ch.cpp
// Original copyright notice retained below.

///|
priv struct CHTestFacade {
  graph : @ds.FilteredGraphView[@engine_datafacade.CHEdgeData]
  fast_routing_read : Bool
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
impl @engine_datafacade.CHAlgorithmDataFacade for CHTestFacade with fn get_routing_edge_data_value(
  self,
  edge,
) {
  if !self.fast_routing_read {
    return @engine_datafacade.CHAlgorithmDataFacade::get_edge_data_value(
      self, edge,
    )
  }
  let data = self.graph.get_edge_data(edge)
  {
    turn_id: data.turn_id,
    shortcut: data.shortcut,
    weight: data.weight.value(),
    duration: data.duration,
    forward: data.forward,
    backward: data.backward,
    distance: data.distance.value(),
  }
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
    fast_routing_read: false,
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
  let visited = []
  @engine_datafacade.CHAlgorithmDataFacade::visit_routing_edges(facade, 0U, value => {
    visited.push(
      (value.edge, value.target, value.weight, value.forward, value.backward),
    )
    false
  })
  assert_eq(visited, [(0U, 1U, 10, 1U, 0U)])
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
    fast_routing_read: false,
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

///|
test "CH randomized search preserves packed paths and weights" {
  let edges = [
    ch_test_edge(0, 1, 2, 2, 2.0),
    ch_test_edge(0, 2, 4, 4, 4.0),
    ch_test_edge(0, 3, 4, 4, 4.0),
    ch_test_edge(0, 6, 9, 9, 9.0),
    ch_test_edge(1, 2, 2, 2, 2.0),
    ch_test_edge(1, 4, 5, 5, 5.0),
    ch_test_edge(2, 4, 3, 3, 3.0),
    ch_test_edge(2, 6, 5, 5, 5.0),
    ch_test_edge(3, 4, 3, 3, 3.0),
    ch_test_edge(3, 6, 5, 5, 5.0),
    ch_test_edge(4, 5, 1, 1, 1.0),
    ch_test_edge(5, 6, 1, 1, 1.0),
  ]
  let reverse_edges = edges.map(edge => {
    let data = edge.data
    ch_test_edge(
      edge.target,
      edge.source,
      data.weight.value(),
      data.duration,
      data.distance.value(),
      forward=false,
    )
  })
  edges.append(reverse_edges)
  let facade : CHTestFacade = {
    fast_routing_read: false,
    graph: @ds.FilteredGraphView::new(@ds.StaticGraph::new(8, edges), []),
  }
  let fast_facade : CHTestFacade = {
    graph: facade.graph,
    fast_routing_read: true,
  }
  let engine = @engine_types.CHSearchEngineData::new()
  engine.initialize_or_clear_first_thread_local_storage(8)
  let forward = engine.forward_heap_1.unwrap()
  let reverse = engine.reverse_heap_1.unwrap()
  let path = []
  let checked_samples = []
  let fast_samples = []
  for _ in 0..<5 {
    let checked_start = @bench.monotonic_clock_start()
    let mut state = 0x8ffc539dU
    let mut fingerprint = 14695981039346656037UL
    for index in 0..<8192 {
      state = state * 1664525U + 1013904223U
      let source = if index == 0 { 0U } else { state >> 29 }
      state = state * 1664525U + 1013904223U
      let target = if index == 0 { 6U } else { state >> 29 }
      forward.clear()
      reverse.clear()
      path.clear()
      forward.insert(
        source,
        @base.to_alias(0),
        @engine_types.HeapData::new(source),
      )
      reverse.insert(
        target,
        @base.to_alias(0),
        @engine_types.HeapData::new(target),
      )
      let weight = @routing.search_ch(engine, facade, forward, reverse, path, [])
      if index == 0 {
        assert_eq(weight.value(), 9)
        assert_eq(path, [0U, 6U])
      }
      fingerprint = (
          fingerprint ^ weight.value().reinterpret_as_uint().to_uint64()
        ) *
        1099511628211UL
      fingerprint = (fingerprint ^ path.length().to_uint64()) * 1099511628211UL
      for node in path {
        fingerprint = (fingerprint ^ node.to_uint64()) * 1099511628211UL
      }
    }
    checked_samples.push(@bench.monotonic_clock_end(checked_start))
    assert_eq(fingerprint, 2397970833277200983UL)

    let fast_start = @bench.monotonic_clock_start()
    let mut fast_state = 0x8ffc539dU
    let mut fast_fingerprint = 14695981039346656037UL
    for index in 0..<8192 {
      fast_state = fast_state * 1664525U + 1013904223U
      let source = if index == 0 { 0U } else { fast_state >> 29 }
      fast_state = fast_state * 1664525U + 1013904223U
      let target = if index == 0 { 6U } else { fast_state >> 29 }
      forward.clear()
      reverse.clear()
      path.clear()
      forward.insert(
        source,
        @base.to_alias(0),
        @engine_types.HeapData::new(source),
      )
      reverse.insert(
        target,
        @base.to_alias(0),
        @engine_types.HeapData::new(target),
      )
      let weight = @routing.search_ch(
        engine,
        fast_facade,
        forward,
        reverse,
        path,
        [],
      )
      if index == 0 {
        assert_eq(weight.value(), 9)
        assert_eq(path, [0U, 6U])
      }
      fast_fingerprint = (
          fast_fingerprint ^ weight.value().reinterpret_as_uint().to_uint64()
        ) *
        1099511628211UL
      fast_fingerprint = (fast_fingerprint ^ path.length().to_uint64()) *
        1099511628211UL
      for node in path {
        fast_fingerprint = (fast_fingerprint ^ node.to_uint64()) *
          1099511628211UL
      }
    }
    fast_samples.push(@bench.monotonic_clock_end(fast_start))
    assert_eq(fast_fingerprint, 2397970833277200983UL)
  }
  checked_samples.sort()
  fast_samples.sort()
  println(
    "CH search checked/fast median: \{checked_samples[2]} / \{fast_samples[2]} us for 8192 queries",
  )

  let table_candidates = Array::makei(8, node => {
    [table_phantom(node.reinterpret_as_uint())]
  })
  let table_indices : Array[Int32] = Array::makei(100, index => index % 8)
  let checked_table_samples = []
  let fast_table_samples = []
  let mut table_fingerprint = 0UL
  for sample in 0..<5 {
    let checked_table_start = @bench.monotonic_clock_start()
    let (checked_durations, checked_distances) = @routing.many_to_many_search_ch(
      engine, facade, table_candidates, table_indices, table_indices, true,
    )
    checked_table_samples.push(@bench.monotonic_clock_end(checked_table_start))
    let fast_table_start = @bench.monotonic_clock_start()
    let (fast_durations, fast_distances) = @routing.many_to_many_search_ch(
      engine, fast_facade, table_candidates, table_indices, table_indices, true,
    )
    fast_table_samples.push(@bench.monotonic_clock_end(fast_table_start))
    assert_eq(fast_durations.length(), checked_durations.length())
    assert_eq(fast_distances.length(), checked_distances.length())
    for index in 0..<checked_durations.length() {
      assert_eq(fast_durations[index].value(), checked_durations[index].value())
      assert_eq(fast_distances[index].value(), checked_distances[index].value())
    }
    let mut fingerprint = 14695981039346656037UL
    for duration in checked_durations {
      fingerprint = (fingerprint ^ duration.value().to_uint64()) *
        1099511628211UL
    }
    for distance in checked_distances {
      fingerprint = (
          fingerprint ^ distance.value().reinterpret_as_uint().to_uint64()
        ) *
        1099511628211UL
    }
    if sample == 0 {
      table_fingerprint = fingerprint
    } else {
      assert_eq(fingerprint, table_fingerprint)
    }
  }
  checked_table_samples.sort()
  fast_table_samples.sort()
  println(
    "CH table 100x100 checked/fast median: \{checked_table_samples[2]} / \{fast_table_samples[2]} us; fingerprint \{table_fingerprint}",
  )
}
