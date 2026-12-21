// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/dinic.cpp

///|
test "unit_tests/partitioner/dinic.cpp::dinic_algorithm/horizontal_cut_between_two_grids" {
  let step = 0.01
  let rows = 10
  let cols = 10
  let coordinates = []
  let edges = []
  append_partition_test_grid(coordinates, edges, rows, cols, step)
  append_partition_test_grid(
    coordinates,
    edges,
    10 * rows,
    cols,
    step,
    lat_base=rows.to_double() * step,
  )
  for (from, to) in [(45, 1001), (55, 800), (65, 600), (75, 200)] {
    push_partition_test_edge(edges, from, to)
    push_partition_test_edge(edges, to, from)
  }
  let graph = make_partition_test_graph(coordinates, edges)
  let _state = @partition.RecursiveBisectionState::new(graph)
  let view = @partition.BisectionGraphView::new(graph)
  let sources = @partition.SourceSinkNodes::new(view.number_of_nodes())
  let sinks = @partition.SourceSinkNodes::new(view.number_of_nodes())
  for i in 0..<10 {
    sources.insert(i.reinterpret_as_uint())
    sinks.insert((1000 + i).reinterpret_as_uint())
  }
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  assert_true(cut.num_edges == 4)
}

///|
test "dinic residual state merges endpoint pairs and ignores self loops" {
  let coordinates = Array::make(4, partition_test_coordinate(0, 0, 0.01))
  let edges : Array[@partition.BisectionInputEdge] = []
  push_partition_test_edge(edges, 0, 0)
  push_partition_test_edge(edges, 0, 1)
  push_partition_test_edge(edges, 0, 1)
  push_partition_test_edge(edges, 1, 0)
  push_partition_test_edge(edges, 1, 2)
  push_partition_test_edge(edges, 2, 1)
  push_partition_test_edge(edges, 2, 3)
  push_partition_test_edge(edges, 3, 2)
  push_partition_test_edge(edges, 3, 0)
  let graph = make_partition_test_graph(coordinates, edges)
  let view = @partition.BisectionGraphView::new(graph)
  let sources = @partition.SourceSinkNodes::new(view.number_of_nodes())
  let sinks = @partition.SourceSinkNodes::new(view.number_of_nodes())
  sources.insert(0)
  sinks.insert(3)
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  let baseline = legacy_dinic_call(view, sources, sinks)
  assert_eq(cut.num_edges, 1)
  assert_eq(cut.num_nodes_source, 1)
  assert_eq(cut.flags, [true, false, false, false])
  assert_eq(cut.num_edges, baseline.num_edges)
  assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
  assert_eq(cut.flags, baseline.flags)
}

///|
test "dinic residual state keeps view-local endpoints with a nonzero offset" {
  let coordinates = Array::make(5, partition_test_coordinate(0, 0, 0.01))
  let edges : Array[@partition.BisectionInputEdge] = []
  // Underlying node 0 is outside the view. Targets remain view-local IDs.
  push_partition_test_edge(edges, 0, 0)
  push_partition_test_edge(edges, 1, 1)
  push_partition_test_edge(edges, 2, 0)
  push_partition_test_edge(edges, 2, 2)
  push_partition_test_edge(edges, 3, 1)
  push_partition_test_edge(edges, 3, 3)
  push_partition_test_edge(edges, 4, 2)
  let graph = make_partition_test_graph(coordinates, edges)
  let view = @partition.BisectionGraphView::new_range(graph, 1, 5)
  assert_true(view.begin_edges(0) > 0)
  let sources = @partition.SourceSinkNodes::new(view.number_of_nodes())
  let sinks = @partition.SourceSinkNodes::new(view.number_of_nodes())
  sources.insert(0)
  sinks.insert(3)
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  let baseline = legacy_dinic_call(view, sources, sinks)
  assert_eq(cut.num_edges, 1)
  assert_eq(cut.num_nodes_source, 1)
  assert_eq(cut.flags, [true, false, false, false])
  assert_eq(cut.num_edges, baseline.num_edges)
  assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
  assert_eq(cut.flags, baseline.flags)
}

///|
test "dinic uses only retained edges of an interleaved subgraph" {
  let graph = make_split_test_graph(0.01)
  let state = @partition.RecursiveBisectionState::new(graph)
  let flags = [false, true, true, true, false, true, true, true]
  let split = state.apply_bisection(0, 8, 0, flags[:])
  let view = @partition.BisectionGraphView::new_range(graph, split, 8)
  assert_eq(view.number_of_nodes(), 6)
  assert_true(view.begin_edges(3) > view.end_edges(2))
  let sources = @partition.SourceSinkNodes::new(6)
  let sinks = @partition.SourceSinkNodes::new(6)
  sources.insert(0)
  sinks.insert(5)
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  let baseline = legacy_dinic_call(view, sources, sinks)
  assert_eq(cut.num_edges, 2)
  assert_eq(cut.num_edges, baseline.num_edges)
  assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
  assert_eq(cut.flags, baseline.flags)
}

///|
test "reverse search uses a logical slot even without forward adjacency" {
  let edges : Array[@partition.BisectionInputEdge] = []
  // The sink can descend through node 2 even though 2 has no edge to 3.
  for (from, to) in [(0, 1), (0, 2), (1, 0), (1, 3), (2, 0), (3, 2), (3, 1)] {
    push_partition_test_edge(edges, from, to)
  }
  let graph = make_partition_test_graph(
    Array::make(4, partition_test_coordinate(0, 0, 0.01)),
    edges,
  )
  let view = @partition.BisectionGraphView::new(graph)
  let sources = @partition.SourceSinkNodes::new(4)
  let sinks = @partition.SourceSinkNodes::new(4)
  sources.insert(0)
  sinks.insert(3)
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  let baseline = legacy_dinic_call(view, sources, sinks)
  assert_eq(cut.num_edges, 2)
  assert_eq(cut.num_edges, baseline.num_edges)
  assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
  assert_eq(cut.flags, baseline.flags)
}

///|
test "dinic endpoint slots match the legacy residual state on random graphs" {
  let mut seed = 0x12345678U
  for node_count in 6..<38 {
    let coordinates = Array::make(
      node_count,
      partition_test_coordinate(0, 0, 0.01),
    )
    let edges : Array[@partition.BisectionInputEdge] = []
    for source in 0..<node_count {
      for _ in 0..<3 {
        seed = seed * 1664525U + 1013904223U
        let target = ((seed >> 8) % node_count.reinterpret_as_uint()).reinterpret_as_int()
        push_partition_test_edge(edges, source, target)
        push_partition_test_edge(edges, target, source)
      }
    }
    for node in 0..<(node_count - 1) {
      push_partition_test_edge(edges, node, node + 1)
      push_partition_test_edge(edges, node + 1, node)
    }
    let graph = make_partition_test_graph(coordinates, edges)
    let view = @partition.BisectionGraphView::new(graph)
    let sources = @partition.SourceSinkNodes::new(node_count)
    let sinks = @partition.SourceSinkNodes::new(node_count)
    sources.insert(0)
    sources.insert(1)
    sinks.insert((node_count - 2).reinterpret_as_uint())
    sinks.insert((node_count - 1).reinterpret_as_uint())
    let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
    let baseline = legacy_dinic_call(view, sources, sinks)
    assert_true(cut.num_edges > 0)
    assert_eq(cut.num_edges, baseline.num_edges)
    assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
    assert_eq(cut.flags, baseline.flags)
  }
}

// This is the baseline residual representation from the previous implementation. It
// remains test-only so the production path can use sparse endpoint states.

///|
struct LegacyFlowNeighbors {
  bits : Array[UInt64]
}

///|
type LegacyFlowEdges = FixedArray[LegacyFlowNeighbors?]

///|
struct LegacyFrame {
  mut next_edge : Int32
  end_edge : Int32
}

///|
fn legacy_flow_neighbors(node_count : Int32) -> LegacyFlowNeighbors {
  { bits: Array::make((node_count + 63) / 64, 0UL), }
}

///|
fn legacy_flow_contains(
  flow : LegacyFlowEdges,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  match flow[from.reinterpret_as_int()] {
    Some(neighbors) => {
      let index = to.reinterpret_as_int()
      (neighbors.bits[index / 64] & (1UL << (index % 64))) != 0UL
    }
    None => false
  }
}

///|
fn legacy_flow_insert(
  flow : LegacyFlowEdges,
  node_count : Int32,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Unit {
  let index = to.reinterpret_as_int()
  let word = index / 64
  let mask = 1UL << (index % 64)
  match flow[from.reinterpret_as_int()] {
    Some(neighbors) => neighbors.bits[word] = neighbors.bits[word] | mask
    None => {
      let neighbors = legacy_flow_neighbors(node_count)
      neighbors.bits[word] = neighbors.bits[word] | mask
      flow[from.reinterpret_as_int()] = Some(neighbors)
    }
  }
}

///|
fn legacy_flow_remove(
  flow : LegacyFlowEdges,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  match flow[from.reinterpret_as_int()] {
    Some(neighbors) => {
      let index = to.reinterpret_as_int()
      let word = index / 64
      let mask = 1UL << (index % 64)
      if (neighbors.bits[word] & mask) == 0UL {
        false
      } else {
        neighbors.bits[word] = neighbors.bits[word] &
          (0xFFFFFFFFFFFFFFFFUL ^ mask)
        true
      }
    }
    None => false
  }
}

///|
fn legacy_border_nodes(
  view : @partition.BisectionGraphView,
  terminals : @partition.SourceSinkNodes,
  border : Array[@base.NodeID],
) -> Unit {
  border.clear()
  for index in 0..<view.number_of_nodes() {
    let node = index.reinterpret_as_uint()
    if !terminals.contains(node) {
      continue
    }
    for edge_id in view.begin_edges(node)..<view.end_edges(node) {
      if !terminals.contains(
          view.edge(edge_id.reinterpret_as_uint()).value.target,
        ) {
        border.push(node)
        break
      }
    }
  }
}

///|
fn legacy_dinic_call(
  view : @partition.BisectionGraphView,
  source_nodes : @partition.SourceSinkNodes,
  sink_nodes : @partition.SourceSinkNodes,
) -> @partition.MinCut {
  let node_count = view.number_of_nodes()
  let flow : LegacyFlowEdges = FixedArray::make(node_count, None)
  let levels : FixedArray[@partition.Level] = FixedArray::make(
    node_count, 0xFFFFFFFFU,
  )
  let queue : Array[@base.NodeID] = []
  let border_sources : Array[@base.NodeID] = []
  let border_sinks : Array[@base.NodeID] = []
  let path : Array[@base.NodeID] = []
  let stack : Array[LegacyFrame] = []
  legacy_border_nodes(view, source_nodes, border_sources)
  legacy_border_nodes(view, sink_nodes, border_sinks)
  let mut flow_value = 0
  for ;; {
    for index in 0..<levels.length() {
      levels[index] = 0xFFFFFFFFU
    }
    queue.clear()
    for source in border_sources {
      levels[source.reinterpret_as_int()] = 0U
      queue.push(source)
      for edge_id in view.begin_edges(source)..<view.end_edges(source) {
        let target = view.edge(edge_id.reinterpret_as_uint()).value.target
        if source_nodes.contains(target) {
          levels[target.reinterpret_as_int()] = 0U
        }
      }
    }
    for head = 0; head < queue.length(); head = head + 1 {
      let node = queue[head]
      if sink_nodes.contains(node) {
        continue
      }
      let next_level = levels[node.reinterpret_as_int()] + 1U
      for edge_id in view.begin_edges(node)..<view.end_edges(node) {
        let target = view.edge(edge_id.reinterpret_as_uint()).value.target
        if !legacy_flow_contains(flow, node, target) &&
          levels[target.reinterpret_as_int()] > next_level {
          levels[target.reinterpret_as_int()] = next_level
          queue.push(target)
        }
      }
    }
    if !border_sinks.any(node => {
        levels[node.reinterpret_as_int()] != 0xFFFFFFFFU
      }) {
      for index in 0..<node_count {
        let source = index.reinterpret_as_uint()
        if source_nodes.contains(source) {
          levels[index] = 0U
        }
      }
      let flags = Array::make(levels.length(), false)
      let mut num_nodes_source = 0
      for index, level in levels {
        if level != 0xFFFFFFFFU {
          flags[index] = true
          num_nodes_source += 1
        }
      }
      return { num_nodes_source, num_edges: flow_value, flags, }
    }
    for sink in border_sinks {
      if levels[sink.reinterpret_as_int()] == 0xFFFFFFFFU {
        continue
      }
      for ;; {
        path.clear()
        stack.clear()
        path.push(sink)
        stack.push({
          next_edge: view.begin_edges(sink),
          end_edge: view.end_edges(sink),
        })
        while stack.last() is Some(frame) {
          let node = path[path.length() - 1]
          if frame.next_edge == frame.end_edge {
            levels[node.reinterpret_as_int()] = 0xFFFFFFFFU
            ignore(path.pop())
            ignore(stack.pop())
            continue
          }
          let target = view.edge(frame.next_edge.reinterpret_as_uint()).value.target
          frame.next_edge += 1
          if !legacy_flow_contains(flow, target, node) &&
            levels[target.reinterpret_as_int()] + 1U ==
            levels[node.reinterpret_as_int()] {
            path.push(target)
            if source_nodes.contains(target) {
              path.rev_in_place()
              break
            }
            stack.push({
              next_edge: view.begin_edges(target),
              end_edge: view.end_edges(target),
            })
          }
        }
        if path.is_empty() || !source_nodes.contains(path[0]) {
          break
        }
        for i in 1..<path.length() {
          let from = path[i - 1]
          let to = path[i]
          if legacy_flow_remove(flow, to, from) {
            continue
          }
          legacy_flow_insert(flow, node_count, from, to)
        }
        flow_value += 1
      }
    }
  }
}
