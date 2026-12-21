// MoonRoute infrastructure, no OSRM source.

// Test-only snapshot of the sparse Map baseline. Keep the original edge
// checks, metrics return, stack frames and touched-key removal in the timed
// path. Terminal sets, level storage and cut construction are shared.

///|
type MapFlowEndpoint = (@base.NodeID, @base.NodeID)

///|
// A residual edge is one logical endpoint pair. Keeping the active state in a
// map preserves the old parallel-edge merging semantics without allocating a
// node-sized bitset for every source that is touched.
priv struct MapFlowNeighbors {
  states : Map[MapFlowEndpoint, Bool]
  touched : Array[MapFlowEndpoint]
  mut allocations : Int32
  mut reset_touched : Int32
  mut edge_checks : Int64
  mut peak_states : Int32
}

///|
fn MapFlowNeighbors::new() -> Self {
  {
    states: Map([]),
    touched: [],
    allocations: 0,
    reset_touched: 0,
    edge_checks: 0L,
    peak_states: 0,
  }
}

///|
fn MapFlowNeighbors::clear(self : MapFlowNeighbors) -> Unit {
  self.reset_touched += self.touched.length()
  for endpoint in self.touched {
    self.states.remove(endpoint)
  }
  self.touched.clear()
}

///|
fn MapFlowNeighbors::contains(
  self : MapFlowNeighbors,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  match self.states.get((from, to)) {
    Some(active) => active
    None => false
  }
}

///|
fn MapFlowNeighbors::insert(
  self : MapFlowNeighbors,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Unit {
  let endpoint : MapFlowEndpoint = (from, to)
  if self.states.get(endpoint) is None {
    self.touched.push(endpoint)
    self.allocations += 1
    self.peak_states = self.peak_states.max(self.touched.length())
  }
  self.states[endpoint] = true
}

///|
fn MapFlowNeighbors::remove(
  self : MapFlowNeighbors,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  let endpoint : MapFlowEndpoint = (from, to)
  if self.contains(from, to) {
    self.states[endpoint] = false
    true
  } else {
    false
  }
}

///|
priv struct MapDinicMetrics {
  allocations : Int32
  reset_touched : Int32
  edge_checks : Int64
  peak_states : Int32
}

///|
fn MapFlowNeighbors::metrics(self : MapFlowNeighbors) -> MapDinicMetrics {
  {
    allocations: self.allocations,
    reset_touched: self.reset_touched,
    edge_checks: self.edge_checks,
    peak_states: self.peak_states,
  }
}

///|
priv struct MapDinicWorkspace {
  flow : MapFlowNeighbors
  levels : LevelGraph
  queue : Array[@base.NodeID]
  border_sources : Array[@base.NodeID]
  border_sinks : Array[@base.NodeID]
  path : Array[@base.NodeID]
  stack : Array[MapDinicSearchFrame]
}

///|
fn MapDinicWorkspace::new(node_count : Int32) -> Self {
  {
    flow: MapFlowNeighbors::new(),
    levels: FixedArray::make(node_count, INVALID_LEVEL),
    queue: [],
    border_sources: [],
    border_sinks: [],
    path: [],
    stack: [],
  }
}

///|
fn map_dinic_call_with_workspace(
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  workspace : MapDinicWorkspace,
) -> MinCut {
  map_dinic_call_with_workspace_metrics(
    view, source_nodes, sink_nodes, workspace,
  ).0
}

///|
fn map_dinic_call_with_workspace_metrics(
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  workspace : MapDinicWorkspace,
) -> (MinCut, MapDinicMetrics) {
  workspace.flow.clear()
  map_border_nodes(view, source_nodes, workspace.border_sources)
  map_border_nodes(view, sink_nodes, workspace.border_sinks)
  let mut flow_value = 0
  for ;; {
    let levels = map_compute_level_graph(
      view,
      workspace.border_sources,
      source_nodes,
      sink_nodes,
      workspace.flow,
      workspace.levels,
      workspace.queue,
    )
    if !workspace.border_sinks.any(node => {
        levels[node.reinterpret_as_int()] != INVALID_LEVEL
      }) {
      // Interior source nodes may never have been visited by the search.
      for source in source_nodes.ordered {
        levels[source.reinterpret_as_int()] = 0
      }
      let cut = make_cut(levels, flow_value)
      return (cut, workspace.flow.metrics())
    }
    flow_value += map_blocking_flow(
      workspace.flow,
      levels,
      view,
      source_nodes,
      workspace.border_sinks,
      workspace.path,
      workspace.stack,
    )
  }
}

///|
fn map_border_nodes(
  view : BisectionGraphView,
  terminals : SourceSinkNodes,
  border : Array[@base.NodeID],
) -> Unit {
  border.clear()
  for node in terminals.ordered {
    let first_edge = view.begin_edges(node)
    let end_edge = view.end_edges(node)
    for edge_id in first_edge..<end_edge {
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
fn map_edge_has_flow(
  flow : MapFlowNeighbors,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  flow.edge_checks += 1L
  flow.contains(from, to)
}

///|
fn map_compute_level_graph(
  view : BisectionGraphView,
  border_sources : Array[@base.NodeID],
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  flow : MapFlowNeighbors,
  levels : LevelGraph,
  queue : Array[@base.NodeID],
) -> LevelGraph {
  for index in 0..<levels.length() {
    levels[index] = INVALID_LEVEL
  }
  queue.clear()
  for source in border_sources {
    levels[source.reinterpret_as_int()] = 0
    queue.push(source)
    for edge_id in view.begin_edges(source)..<view.end_edges(source) {
      let target = view.edge(edge_id.reinterpret_as_uint()).value.target
      if source_nodes.contains(target) {
        levels[target.reinterpret_as_int()] = 0
      }
    }
  }

  for head = 0; head < queue.length(); head = head + 1 {
    let node = queue[head]
    if sink_nodes.contains(node) {
      continue
    }
    let next_level = levels[node.reinterpret_as_int()] + 1
    for edge_id in view.begin_edges(node)..<view.end_edges(node) {
      let target = view.edge(edge_id.reinterpret_as_uint()).value.target
      if !map_edge_has_flow(flow, node, target) &&
        levels[target.reinterpret_as_int()] > next_level {
        levels[target.reinterpret_as_int()] = next_level
        queue.push(target)
      }
    }
  }
  levels
}

///|
fn map_blocking_flow(
  flow : MapFlowNeighbors,
  levels : LevelGraph,
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  border_sinks : Array[@base.NodeID],
  path : Array[@base.NodeID],
  stack : Array[MapDinicSearchFrame],
) -> Int32 {
  let mut flow_increase = 0
  for sink in border_sinks {
    if levels[sink.reinterpret_as_int()] == INVALID_LEVEL {
      continue
    }
    for ;; {
      map_get_augmenting_path(
        levels, sink, view, flow, source_nodes, path, stack,
      )
      if path.is_empty() {
        break
      }
      for i in 1..<path.length() {
        let from = path[i - 1]
        let to = path[i]
        // Cancel existing flow on the reverse edge before sending flow forward.
        if flow.remove(to, from) {
          continue
        }
        flow.insert(from, to)
      }
      flow_increase += 1
    }
  }
  flow_increase
}

///|
priv struct MapDinicSearchFrame {
  mut next_edge : Int32
  end_edge : Int32
}

///|
fn map_get_augmenting_path(
  levels : LevelGraph,
  sink : @base.NodeID,
  view : BisectionGraphView,
  flow : MapFlowNeighbors,
  source_nodes : SourceSinkNodes,
  path : Array[@base.NodeID],
  stack : Array[MapDinicSearchFrame],
) -> Unit {
  // Search from the sink along descending levels. Keep a cursor per node
  // so backtracking resumes at the next edge in adjacency order.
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
      levels[node.reinterpret_as_int()] = INVALID_LEVEL
      ignore(path.pop())
      ignore(stack.pop())
      continue
    }

    let target = view.edge(frame.next_edge.reinterpret_as_uint()).value.target
    frame.next_edge += 1
    if !map_edge_has_flow(flow, target, node) &&
      levels[target.reinterpret_as_int()] + 1 ==
      levels[node.reinterpret_as_int()] {
      path.push(target)
      if source_nodes.contains(target) {
        path.rev_in_place()
        return
      }
      stack.push({
        next_edge: view.begin_edges(target),
        end_edge: view.end_edges(target),
      })
    }
  }
}
