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
  for index in 0..<self.members.length() {
    self.members[index] = false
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
// Compact adjacency in view order. After a split the backing edge ranges can
// have gaps and need not be ordered by their absolute edge IDs.
priv struct DinicIndex {
  offsets : FixedArray[Int32]
  targets : FixedArray[@base.NodeID]
  slots : FixedArray[Int32]
  slot_count : Int32
}

///|
fn DinicIndex::new(view : BisectionGraphView) -> Self {
  let nodes = view.nodes()
  let count = nodes.length()
  let offsets = FixedArray::make(count + 1, 0)
  for i, node in nodes {
    offsets[i + 1] = offsets[i] + (node.edges_end - node.edges_begin)
  }
  let edge_count = offsets[count]
  let targets = FixedArray::make(edge_count, 0U)
  let slots = FixedArray::make(edge_count, 0)
  // Bucket both orientations by the smaller endpoint. Temporarily store
  // each source in slots, leaving the traversal order in targets intact.
  let heads = FixedArray::make(count, -1)
  let next = FixedArray::make(edge_count, -1)
  for source, node in nodes {
    for i, edge in view.edges_of_node(node) {
      let id = offsets[source] + i
      let target = edge.value.target
      let lower = source.min(target.reinterpret_as_int())
      targets[id] = target
      slots[id] = source
      next[id] = heads[lower]
      heads[lower] = id
    }
  }

  let pair = FixedArray::make(count, -1)
  let mut slot_count = 0
  for head in heads {
    // Entries older than the current bucket belong to a different pair.
    let first_slot = slot_count
    let mut id = head
    while id != -1 {
      let source = slots[id]
      let target = targets[id].reinterpret_as_int()
      let upper = source.max(target)
      if pair[upper] < first_slot {
        pair[upper] = slot_count
        slot_count += 2
      }
      slots[id] = pair[upper] + (if source > target { 1 } else { 0 })
      id = next[id]
    }
  }
  { offsets, targets, slots, slot_count, }
}

///|
// Independent calls may reuse a workspace even after a remap in place.
// Compare the complete local adjacency, including row boundaries.
fn DinicIndex::matches(self : DinicIndex, view : BisectionGraphView) -> Bool {
  if self.offsets.length() != view.number_of_nodes() + 1 {
    return false
  }
  for i, node in view.nodes() {
    let start = self.offsets[i]
    if self.offsets[i + 1] - start != node.edges_end - node.edges_begin {
      return false
    }
    for j, edge in view.edges_of_node(node) {
      if self.targets[start + j] != edge.value.target {
        return false
      }
    }
  }
  true
}

///|
priv struct FlowNeighbors {
  mut index : DinicIndex?
  // Zero means untouched, one active and two cancelled since the last reset.
  mut states : FixedArray[Byte]
  touched : Array[Int32]
  mut collect_metrics : Bool
  mut allocations : Int32
  mut reset_touched : Int32
  mut edge_checks : Int64
  mut writes : Int64
  mut peak_states : Int32
}

///|
fn FlowNeighbors::new() -> Self {
  {
    index: None,
    states: [],
    touched: [],
    collect_metrics: false,
    allocations: 0,
    reset_touched: 0,
    edge_checks: 0L,
    writes: 0L,
    peak_states: 0,
  }
}

///|
fn FlowNeighbors::prepare(
  self : FlowNeighbors,
  view : BisectionGraphView,
) -> DinicIndex {
  if self.index is Some(index) && index.matches(view) {
    return index
  }
  let index = DinicIndex::new(view)
  self.index = Some(index)
  index
}

///|
fn FlowNeighbors::clear(self : FlowNeighbors, slot_count : Int32) -> Unit {
  if self.collect_metrics {
    self.reset_touched += self.touched.length()
  }
  for slot in self.touched {
    self.states[slot] = 0
  }
  self.touched.clear()
  if self.states.length() != slot_count {
    self.states = FixedArray::make(slot_count, 0)
  }
}

///|
fn FlowNeighbors::contains_slot(self : FlowNeighbors, slot : Int32) -> Bool {
  if self.collect_metrics {
    self.edge_checks += 1L
  }
  self.states[slot] == 1
}

///|
fn FlowNeighbors::augment(self : FlowNeighbors, slot : Int32) -> Unit {
  let reverse = slot ^ 1
  if self.contains_slot(reverse) {
    self.states[reverse] = 2
  } else {
    if self.states[slot] == 0 {
      self.touched.push(slot)
      if self.collect_metrics {
        self.allocations += 1
        self.peak_states = self.peak_states.max(self.touched.length())
      }
    }
    self.states[slot] = 1
  }
  if self.collect_metrics {
    self.writes += 1L
  }
}

///|
priv struct DinicWorkspace {
  flow : FlowNeighbors
  levels : LevelGraph
  queue : Array[@base.NodeID]
  border_sources : Array[@base.NodeID]
  border_sinks : Array[@base.NodeID]
  path : Array[@base.NodeID]
  cursors : Array[Int32]
}

///|
fn DinicWorkspace::new(node_count : Int32) -> Self {
  {
    flow: FlowNeighbors::new(),
    levels: FixedArray::make(node_count, INVALID_LEVEL),
    queue: [],
    border_sources: [],
    border_sinks: [],
    path: [],
    cursors: [],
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
  let index = workspace.flow.prepare(view)
  dinic_run(index, source_nodes, sink_nodes, workspace, false)
}

///|
fn dinic_run(
  index : DinicIndex,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  workspace : DinicWorkspace,
  collect_metrics : Bool,
) -> MinCut {
  workspace.flow.collect_metrics = collect_metrics
  workspace.flow.clear(index.slot_count)
  border_nodes(index, source_nodes, workspace.border_sources)
  border_nodes(index, sink_nodes, workspace.border_sinks)
  let mut flow_value = 0
  for ;; {
    let levels = compute_level_graph(
      index,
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
      index,
      source_nodes,
      workspace.border_sinks,
      workspace.path,
      workspace.cursors,
    )
  }
}

///|
fn border_nodes(
  index : DinicIndex,
  terminals : SourceSinkNodes,
  border : Array[@base.NodeID],
) -> Unit {
  border.clear()
  for node in terminals.ordered {
    let first_edge = index.offsets[node.reinterpret_as_int()]
    let end_edge = index.offsets[node.reinterpret_as_int() + 1]
    for edge_id in first_edge..<end_edge {
      if !terminals.contains(index.targets[edge_id]) {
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
fn compute_level_graph(
  index : DinicIndex,
  border_sources : Array[@base.NodeID],
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  flow : FlowNeighbors,
  levels : LevelGraph,
  queue : Array[@base.NodeID],
) -> LevelGraph {
  for i in 0..<levels.length() {
    levels[i] = INVALID_LEVEL
  }
  queue.clear()
  for source in border_sources {
    let id = source.reinterpret_as_int()
    levels[id] = 0
    queue.push(source)
    for edge_id in index.offsets[id]..<index.offsets[id + 1] {
      let target = index.targets[edge_id]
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
    let id = node.reinterpret_as_int()
    let next_level = levels[id] + 1
    for edge_id in index.offsets[id]..<index.offsets[id + 1] {
      let target = index.targets[edge_id]
      if levels[target.reinterpret_as_int()] > next_level &&
        !flow.contains_slot(index.slots[edge_id]) {
        levels[target.reinterpret_as_int()] = next_level
        queue.push(target)
      }
    }
  }
  levels
}

///|
fn blocking_flow(
  flow : FlowNeighbors,
  levels : LevelGraph,
  index : DinicIndex,
  source_nodes : SourceSinkNodes,
  border_sinks : Array[@base.NodeID],
  path : Array[@base.NodeID],
  cursors : Array[Int32],
) -> Int32 {
  let mut flow_increase = 0
  for sink in border_sinks {
    if levels[sink.reinterpret_as_int()] == INVALID_LEVEL {
      continue
    }
    while get_augmenting_path(
            levels, sink, index, flow, source_nodes, path, cursors,
          ) {
      // Each cursor has advanced past the chosen edge in the reverse search.
      for i = cursors.length() - 1; i >= 0; i = i - 1 {
        flow.augment(index.slots[cursors[i] - 1] ^ 1)
      }
      flow_increase += 1
    }
  }
  flow_increase
}

///|
fn get_augmenting_path(
  levels : LevelGraph,
  sink : @base.NodeID,
  index : DinicIndex,
  flow : FlowNeighbors,
  source_nodes : SourceSinkNodes,
  path : Array[@base.NodeID],
  cursors : Array[Int32],
) -> Bool {
  // Search from the sink along descending levels. Keep a cursor per node
  // so backtracking resumes at the next edge in adjacency order.
  path.clear()
  cursors.clear()
  path.push(sink)
  cursors.push(index.offsets[sink.reinterpret_as_int()])
  while !path.is_empty() {
    let depth = path.length() - 1
    let node = path[depth].reinterpret_as_int()
    let edge_id = cursors[depth]
    if edge_id == index.offsets[node + 1] {
      levels[node] = INVALID_LEVEL
      ignore(path.pop())
      ignore(cursors.pop())
      continue
    }
    cursors[depth] = edge_id + 1
    let target = index.targets[edge_id]
    let id = target.reinterpret_as_int()
    // The forward slot exists even when only the reverse arc is listed.
    if levels[id] + 1 == levels[node] &&
      !flow.contains_slot(index.slots[edge_id] ^ 1) {
      if source_nodes.contains(target) {
        return true
      }
      path.push(target)
      cursors.push(index.offsets[id])
    }
  }
  false
}
