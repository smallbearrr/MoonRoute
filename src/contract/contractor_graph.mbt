// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_graph.hpp

///|
pub(all) struct ContractorEdgeData {
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  id : @base.NodeID
  original_edges : UInt32
  shortcut : Bool
  forward : Bool
  backward : Bool
}

///|
pub fn ContractorEdgeData::default() -> ContractorEdgeData {
  {
    weight: @base.to_alias(0),
    duration: @base.to_alias(0),
    distance: @base.to_alias(0.0),
    id: 0,
    original_edges: 0,
    shortcut: false,
    forward: false,
    backward: false,
  }
}

///|
pub fn ContractorEdgeData::new(
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  original_edges : UInt32,
  id : @base.NodeID,
  shortcut : Bool,
  forward : Bool,
  backward : Bool,
) -> ContractorEdgeData {
  let maximum_original_edges = (1U << 29) - 1U
  {
    weight,
    duration,
    distance,
    id,
    original_edges: if original_edges > maximum_original_edges {
      maximum_original_edges
    } else {
      original_edges
    },
    shortcut,
    forward,
    backward,
  }
}

///|
// Every node occupies a contiguous range. Only slots below slot_count
// participate in adjacency placement. The remaining allocation is spare.
pub struct ContractorGraph {
  priv first_edges : FixedArray[Int32]
  priv degrees : FixedArray[Int32]
  priv mut slots : ContractorEdgeSlots
  priv mut slot_count : Int32
  priv mut edge_count : Int32
}

///|
priv struct ContractorEdgeSlots {
  targets : FixedArray[UInt32]
  weights : FixedArray[Int32]
  durations : FixedArray[Int32]
  distances : FixedArray[Float]
  ids : FixedArray[UInt32]
  original_edges : FixedArray[UInt32]
  flags : FixedArray[Byte]
}

///|
const SHORTCUT_FLAG : Byte = 1

///|
const FORWARD_FLAG : Byte = 2

///|
const BACKWARD_FLAG : Byte = 4

///|
fn ContractorEdgeSlots::new(capacity : Int32) -> ContractorEdgeSlots {
  {
    targets: FixedArray::make(capacity, @base.SPECIAL_NODEID),
    weights: FixedArray::make(capacity, 0),
    durations: FixedArray::make(capacity, 0),
    distances: FixedArray::make(capacity, 0.0F),
    ids: FixedArray::make(capacity, 0U),
    original_edges: FixedArray::make(capacity, 0U),
    flags: FixedArray::make(capacity, 0),
  }
}

///|
fn ContractorEdgeSlots::copy_range(
  self : ContractorEdgeSlots,
  destination : ContractorEdgeSlots,
  from : Int32,
  to : Int32,
  len : Int32,
) -> Unit {
  if len == 0 {
    return
  }
  self.targets.blit_to(
    destination.targets,
    src_offset=from,
    dst_offset=to,
    len~,
  )
  self.weights.blit_to(
    destination.weights,
    src_offset=from,
    dst_offset=to,
    len~,
  )
  self.durations.blit_to(
    destination.durations,
    src_offset=from,
    dst_offset=to,
    len~,
  )
  self.distances.blit_to(
    destination.distances,
    src_offset=from,
    dst_offset=to,
    len~,
  )
  self.ids.blit_to(destination.ids, src_offset=from, dst_offset=to, len~)
  self.original_edges.blit_to(
    destination.original_edges,
    src_offset=from,
    dst_offset=to,
    len~,
  )
  self.flags.blit_to(destination.flags, src_offset=from, dst_offset=to, len~)
}

///|
fn ContractorEdgeSlots::store_data(
  self : ContractorEdgeSlots,
  index : Int32,
  data : ContractorEdgeData,
) -> Unit {
  self.weights[index] = data.weight.value()
  self.durations[index] = data.duration.value()
  self.distances[index] = data.distance.value()
  self.ids[index] = data.id
  self.original_edges[index] = data.original_edges
  self.flags[index] = (if data.shortcut { SHORTCUT_FLAG } else { 0 }) |
    (if data.forward { FORWARD_FLAG } else { 0 }) |
    (if data.backward { BACKWARD_FLAG } else { 0 })
}

///|
/// Builds adjacency blocks in node order and preserves input order within each block.
pub fn ContractorGraph::from_edges(
  nodes : UInt32,
  edges : ArrayView[ContractorEdge],
) -> ContractorGraph {
  let count = nodes.reinterpret_as_int().max(0)
  let degrees = FixedArray::make(count, 0)
  let first_edges = FixedArray::make(count, 0)
  let next_edge = FixedArray::make(count, 0)
  let source_limit = count.reinterpret_as_uint()
  for edge in edges {
    if edge.source < source_limit {
      degrees[edge.source.reinterpret_as_int()] += 1
    }
  }
  let mut edge_count = 0
  for node in 0..<count {
    first_edges[node] = edge_count
    next_edge[node] = edge_count
    edge_count += degrees[node]
  }
  let slots = ContractorEdgeSlots::new(edge_count)
  for edge in edges {
    if edge.source < source_limit {
      let source = edge.source.reinterpret_as_int()
      let index = next_edge[source]
      slots.targets[index] = edge.target
      slots.store_data(index, edge.data)
      next_edge[source] += 1
    }
  }
  { first_edges, degrees, slots, slot_count: edge_count, edge_count, }
}

///|
pub fn ContractorGraph::get_edge_data(
  self : ContractorGraph,
  edge : UInt32,
) -> ContractorEdgeData {
  let index = edge.reinterpret_as_int()
  let slots = self.slots
  let flags = slots.flags[index]
  {
    weight: @base.to_alias(slots.weights[index]),
    duration: @base.to_alias(slots.durations[index]),
    distance: @base.to_alias(slots.distances[index]),
    id: slots.ids[index],
    original_edges: slots.original_edges[index],
    shortcut: (flags & SHORTCUT_FLAG) != 0,
    forward: (flags & FORWARD_FLAG) != 0,
    backward: (flags & BACKWARD_FLAG) != 0,
  }
}

///|
pub fn ContractorGraph::get_target(
  self : ContractorGraph,
  edge : UInt32,
) -> UInt32 {
  self.slots.targets[edge.reinterpret_as_int()]
}

///|
pub fn ContractorGraph::begin_edges(
  self : ContractorGraph,
  node : UInt32,
) -> Int32 {
  self.first_edges[node.reinterpret_as_int()]
}

///|
pub fn ContractorGraph::end_edges(
  self : ContractorGraph,
  node : UInt32,
) -> Int32 {
  let index = node.reinterpret_as_int()
  self.first_edges[index] + self.degrees[index]
}

///|
pub fn ContractorGraph::get_adjacent_edge_range(
  self : ContractorGraph,
  node : UInt32,
) -> @base.IntegerRange {
  @base.irange(self.begin_edges(node), self.end_edges(node))
}

///|
pub fn ContractorGraph::get_number_of_nodes(self : ContractorGraph) -> Int32 {
  self.first_edges.length()
}

///|
pub fn ContractorGraph::get_number_of_edges(self : ContractorGraph) -> Int32 {
  self.edge_count
}

///|
pub fn ContractorGraph::get_out_degree(
  self : ContractorGraph,
  node : UInt32,
) -> Int32 {
  self.degrees[node.reinterpret_as_int()]
}

///|
pub fn ContractorGraph::find_edge(
  self : ContractorGraph,
  from : UInt32,
  to : UInt32,
) -> UInt32 {
  for edge in self.begin_edges(from)..<self.end_edges(from) {
    if self.slots.targets[edge] == to {
      return edge.reinterpret_as_uint()
    }
  }
  @base.SPECIAL_EDGEID
}

///|
fn ContractorGraph::insert_edge(
  self : ContractorGraph,
  edge : ContractorEdge,
) -> Unit raise @base.Exception {
  let node = edge.source.reinterpret_as_int()
  let mut first = self.first_edges[node]
  let degree = self.degrees[node]
  let end = first + degree
  if end == self.slot_count || self.slots.targets[end] != @base.SPECIAL_NODEID {
    if first > 0 && self.slots.targets[first - 1] == @base.SPECIAL_NODEID {
      // Prepending space rotates the previous last edge to the front.
      first -= 1
      self.slots.copy_range(self.slots, end - 1, first, 1)
    } else {
      let span = (degree.to_double() * 1.1).to_int64() + 2L
      let next_count = self.slot_count.to_int64() + span
      if next_count >= @int.MAX_VALUE.to_int64() - 1L {
        raise @base.exception(
          "There are too many edges, maximum edge index capacity reached.",
        )
      }
      let capacity = self.slots.targets.length()
      if next_count > capacity.to_int64() {
        let grown = (capacity.to_int64() + capacity.to_int64() / 2L)
          .max(next_count)
          .max(8L)
          .min(@int.MAX_VALUE.to_int64())
        let slots = ContractorEdgeSlots::new(grown.to_int())
        self.slots.copy_range(slots, 0, 0, self.slot_count)
        self.slots = slots
      }
      let new_first = self.slot_count
      self.slots.copy_range(self.slots, first, new_first, degree)
      for index in first..<end {
        self.slots.targets[index] = @base.SPECIAL_NODEID
      }
      first = new_first
      self.slot_count = next_count.to_int()
    }
    self.first_edges[node] = first
  }
  let index = first + degree
  self.slots.targets[index] = edge.target
  self.slots.store_data(index, edge.data)
  self.degrees[node] += 1
  self.edge_count += 1
}

///|
fn ContractorGraph::delete_edges_to(
  self : ContractorGraph,
  source : UInt32,
  target : UInt32,
) -> Unit {
  let source_index = source.reinterpret_as_int()
  let first = self.first_edges[source_index]
  let mut end = first + self.degrees[source_index]
  let mut index = first
  while index < end {
    if self.slots.targets[index] == target {
      end -= 1
      if index != end {
        self.slots.copy_range(self.slots, end, index, 1)
      }
      self.slots.targets[end] = @base.SPECIAL_NODEID
      self.edge_count -= 1
    } else {
      index += 1
    }
  }
  self.degrees[source_index] = end - first
}

///|
fn ContractorGraph::compact(self : ContractorGraph) -> Unit {
  if self.slot_count == self.edge_count &&
    self.slots.targets.length() == self.edge_count {
    // Relocated adjacency blocks can be out of node order even in a full arena.
    let mut in_order = true
    let mut next = 0
    for node in 0..<self.first_edges.length() {
      if self.first_edges[node] != next {
        in_order = false
        break
      }
      next += self.degrees[node]
    }
    if in_order {
      return
    }
  }
  let slots = ContractorEdgeSlots::new(self.edge_count)
  let mut next = 0
  for node in 0..<self.first_edges.length() {
    let degree = self.degrees[node]
    self.slots.copy_range(slots, self.first_edges[node], next, degree)
    self.first_edges[node] = next
    next += degree
  }
  self.slots = slots
  self.slot_count = next
}

///|
fn ContractorGraph::filter(
  self : ContractorGraph,
  keep_node : (UInt32) -> Bool,
) -> ContractorGraph {
  let count = self.get_number_of_nodes()
  let keep = FixedArray::makei(count, node => {
    keep_node(node.reinterpret_as_uint())
  })
  let first_edges = FixedArray::make(count, 0)
  let degrees = FixedArray::make(count, 0)
  let mut edge_count = 0
  for node in 0..<count {
    first_edges[node] = edge_count
    if keep[node] {
      let first = self.first_edges[node]
      for edge in first..<(first + self.degrees[node]) {
        if keep[self.slots.targets[edge].reinterpret_as_int()] {
          degrees[node] += 1
          edge_count += 1
        }
      }
    }
  }
  let slots = ContractorEdgeSlots::new(edge_count)
  for node in 0..<count {
    if degrees[node] > 0 {
      let first = self.first_edges[node]
      let mut next = first_edges[node]
      for edge in first..<(first + self.degrees[node]) {
        if keep[self.slots.targets[edge].reinterpret_as_int()] {
          self.slots.copy_range(slots, edge, next, 1)
          next += 1
        }
      }
    }
  }
  { first_edges, degrees, slots, slot_count: edge_count, edge_count, }
}

///|
pub type ContractorEdge = @ds.InputEdge[ContractorEdgeData]
