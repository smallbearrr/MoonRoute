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
  let border_sources = border_nodes(view, source_nodes)
  let border_sinks = border_nodes(view, sink_nodes)
  let flow : FlowEdges = FixedArray::make(view.number_of_nodes(), None)
  let mut flow_value = 0
  for ;; {
    let levels = compute_level_graph(
      view, border_sources, source_nodes, sink_nodes, flow,
    )
    if !border_sinks.any(node => {
        levels[node.reinterpret_as_int()] != INVALID_LEVEL
      }) {
      // Interior source nodes may never have been visited by the search.
      for source in source_nodes.ordered {
        levels[source.reinterpret_as_int()] = 0
      }
      return make_cut(levels, flow_value)
    }
    flow_value += blocking_flow(flow, levels, view, source_nodes, border_sinks)
  }
}

///|
fn border_nodes(
  view : BisectionGraphView,
  terminals : SourceSinkNodes,
) -> Array[@base.NodeID] {
  let border : Array[@base.NodeID] = []
  for node in terminals.ordered {
    for edge in view.edges(node) {
      if !terminals.contains(edge.value.target) {
        border.push(node)
        break
      }
    }
  }
  border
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
) -> LevelGraph {
  let levels = FixedArray::make(view.number_of_nodes(), INVALID_LEVEL)
  let queue : Array[@base.NodeID] = []
  for source in border_sources {
    levels[source.reinterpret_as_int()] = 0
    queue.push(source)
    for edge in view.edges(source) {
      let target = edge.value.target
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
    for edge in view.edges(node) {
      let target = edge.value.target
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
) -> Int32 {
  let mut flow_increase = 0
  for sink in border_sinks {
    if levels[sink.reinterpret_as_int()] == INVALID_LEVEL {
      continue
    }
    for ;; {
      let path = get_augmenting_path(levels, sink, view, flow, source_nodes)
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
  edges : ArrayView[EdgeT[BisectionEdge]]
  mut next_edge : Int32
}

///|
fn get_augmenting_path(
  levels : LevelGraph,
  sink : @base.NodeID,
  view : BisectionGraphView,
  flow : FlowEdges,
  source_nodes : SourceSinkNodes,
) -> Array[@base.NodeID] {
  // Search from the sink along descending levels. Keep a cursor per node
  // so backtracking resumes at the next edge in adjacency order.
  let path = [sink]
  let stack : Array[DinicSearchFrame] = [
    { edges: view.edges(sink), next_edge: 0, },
  ]
  while stack.last() is Some(frame) {
    let node = path[path.length() - 1]
    if frame.next_edge == frame.edges.length() {
      levels[node.reinterpret_as_int()] = INVALID_LEVEL
      ignore(path.pop())
      ignore(stack.pop())
      continue
    }

    let target = frame.edges[frame.next_edge].value.target
    frame.next_edge += 1
    if !edge_has_flow(flow, target, node) &&
      levels[target.reinterpret_as_int()] + 1 ==
      levels[node.reinterpret_as_int()] {
      path.push(target)
      if source_nodes.contains(target) {
        path.rev_in_place()
        return path
      }
      stack.push({ edges: view.edges(target), next_edge: 0, })
    }
  }
  path
}
