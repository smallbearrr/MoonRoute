// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/dinic_max_flow.hpp, src/partitioner/dinic_max_flow.cpp

///|
pub struct DinicMaxFlow(Unit)

///|
pub type Level = UInt32

///|
pub struct SourceSinkNodes {
  members : Array[Bool]
  ordered : Array[@base.NodeID]
  mut invalid : Bool
}

///|
pub fn SourceSinkNodes::new(node_count : Int32) -> Self {
  { members: Array::make(node_count, false), ordered: [], invalid: false, }
}

///|
fn SourceSinkNodes::clear(self : SourceSinkNodes) -> Unit {
  for node in self.ordered {
    self.members[node.reinterpret_as_int()] = false
  }
  self.ordered.clear()
  self.invalid = false
}

///|
pub fn SourceSinkNodes::insert(
  self : SourceSinkNodes,
  node : @base.NodeID,
) -> Unit {
  let index = node.reinterpret_as_int()
  if index < 0 || index >= self.members.length() {
    self.invalid = true
    return
  }
  if !self.members[index] {
    self.members[index] = true
    self.ordered.push(node)
  }
}

///|
pub fn SourceSinkNodes::contains(
  self : SourceSinkNodes,
  node : @base.NodeID,
) -> Bool {
  let index = node.reinterpret_as_int()
  index >= 0 && index < self.members.length() && self.members[index]
}

///|
pub fn SourceSinkNodes::is_disjoint(
  self : SourceSinkNodes,
  other : SourceSinkNodes,
) -> Bool {
  for node in self.ordered {
    if other.contains(node) {
      return false
    }
  }
  true
}

///|
pub(all) struct MinCut {
  num_nodes_source : Int32
  num_edges : Int32
  flags : Array[Bool]
}

///|
const INVALID_LEVEL : Level = 0xFFFFFFFF

///|
type LevelGraph = FixedArray[Level]

///|
struct FlowNeighbors {
  bits : Array[UInt64]
}

///|
fn FlowNeighbors::new(node_count : Int32) -> Self {
  { bits: Array::make((node_count + 63) / 64, 0UL), }
}

///|
fn FlowNeighbors::clear(self : FlowNeighbors) -> Unit {
  for index in 0..<self.bits.length() {
    self.bits[index] = 0UL
  }
}

///|
fn FlowNeighbors::contains(self : FlowNeighbors, node : @base.NodeID) -> Bool {
  let index = node.reinterpret_as_int()
  (self.bits[index / 64] & (1UL << (index % 64))) != 0UL
}

///|
fn FlowNeighbors::insert(self : FlowNeighbors, node : @base.NodeID) -> Unit {
  let index = node.reinterpret_as_int()
  self.bits[index / 64] = self.bits[index / 64] | (1UL << (index % 64))
}

///|
fn FlowNeighbors::remove(self : FlowNeighbors, node : @base.NodeID) -> Bool {
  let index = node.reinterpret_as_int()
  let mask = 1UL << (index % 64)
  let word = index / 64
  if (self.bits[word] & mask) == 0UL {
    return false
  }
  self.bits[word] = self.bits[word] & (0xFFFFFFFFFFFFFFFFUL ^ mask)
  true
}

///|
type FlowEdges = FixedArray[FlowNeighbors?]

///|
priv struct DinicWorkspace {
  flow : FlowEdges
  levels : LevelGraph
  queue : Array[@base.NodeID]
  border_sources : Array[@base.NodeID]
  border_sinks : Array[@base.NodeID]
  path : Array[@base.NodeID]
  stack : Array[DinicSearchFrame]
}

///|
fn DinicWorkspace::new(node_count : Int32) -> Self {
  {
    flow: FixedArray::make(node_count, None),
    levels: FixedArray::make(node_count, INVALID_LEVEL),
    queue: [],
    border_sources: [],
    border_sinks: [],
    path: [],
    stack: [],
  }
}

///|
pub fn DinicMaxFlow::new() -> DinicMaxFlow {
  DinicMaxFlow(())
}

///|
/// Checks that the terminal sets are disjoint and contain valid view-local IDs.
pub fn DinicMaxFlow::validate(
  _self : DinicMaxFlow,
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
) -> Bool {
  let count = view.number_of_nodes().reinterpret_as_uint()
  !source_nodes.invalid &&
  !sink_nodes.invalid &&
  source_nodes.members.length().reinterpret_as_uint() == count &&
  sink_nodes.members.length().reinterpret_as_uint() == count &&
  source_nodes.is_disjoint(sink_nodes)
}

///|
/// Finds a minimum cut in an undirected view with unit capacity per adjacent
/// node pair. The terminal sets must satisfy `validate`. Flags use view-local
/// node IDs and are true on the source side of the cut.
pub fn DinicMaxFlow::call(
  _self : DinicMaxFlow,
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
) -> MinCut {
  dinic_call_with_workspace(
    view,
    source_nodes,
    sink_nodes,
    DinicWorkspace::new(view.number_of_nodes()),
  )
}

///|
fn dinic_call_with_workspace(
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  workspace : DinicWorkspace,
) -> MinCut {
  for index in 0..<workspace.flow.length() {
    match workspace.flow[index] {
      Some(neighbors) => neighbors.clear()
      None => ()
    }
  }
  border_nodes(view, source_nodes, workspace.border_sources)
  border_nodes(view, sink_nodes, workspace.border_sinks)
  let mut flow_value = 0
  for ;; {
    let levels = compute_level_graph(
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
      return make_cut(levels, flow_value)
    }
    flow_value += blocking_flow(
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
fn border_nodes(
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
fn make_cut(levels : LevelGraph, flow_value : Int32) -> MinCut {
  let flags = Array::make(levels.length(), false)
  let mut num_nodes_source = 0
  for index, level in levels {
    if level != INVALID_LEVEL {
      flags[index] = true
      num_nodes_source += 1
    }
  }
  { num_nodes_source, num_edges: flow_value, flags, }
}

///|
fn edge_has_flow(
  flow : FlowEdges,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  match flow[from.reinterpret_as_int()] {
    Some(targets) => targets.contains(to)
    None => false
  }
}

///|
fn compute_level_graph(
  view : BisectionGraphView,
  border_sources : Array[@base.NodeID],
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  flow : FlowEdges,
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
      if !edge_has_flow(flow, node, target) &&
        levels[target.reinterpret_as_int()] > next_level {
        levels[target.reinterpret_as_int()] = next_level
        queue.push(target)
      }
    }
  }
  levels
}

///|
fn blocking_flow(
  flow : FlowEdges,
  levels : LevelGraph,
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  border_sinks : Array[@base.NodeID],
  path : Array[@base.NodeID],
  stack : Array[DinicSearchFrame],
) -> Int32 {
  let mut flow_increase = 0
  for sink in border_sinks {
    if levels[sink.reinterpret_as_int()] == INVALID_LEVEL {
      continue
    }
    for ;; {
      get_augmenting_path(levels, sink, view, flow, source_nodes, path, stack)
      if path.is_empty() {
        break
      }
      for i in 1..<path.length() {
        let from = path[i - 1]
        let to = path[i]
        // Cancel existing flow on the reverse edge before sending flow forward.
        if flow[to.reinterpret_as_int()] is Some(targets) &&
          targets.remove(from) {
          continue
        }
        match flow[from.reinterpret_as_int()] {
          Some(targets) => targets.insert(to)
          None => {
            let targets = FlowNeighbors::new(levels.length())
            targets.insert(to)
            flow[from.reinterpret_as_int()] = Some(targets)
          }
        }
      }
      flow_increase += 1
    }
  }
  flow_increase
}

///|
priv struct DinicSearchFrame {
  mut next_edge : Int32
  end_edge : Int32
}

///|
fn get_augmenting_path(
  levels : LevelGraph,
  sink : @base.NodeID,
  view : BisectionGraphView,
  flow : FlowEdges,
  source_nodes : SourceSinkNodes,
  path : Array[@base.NodeID],
  stack : Array[DinicSearchFrame],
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
    if !edge_has_flow(flow, target, node) &&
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
