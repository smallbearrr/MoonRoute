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
  priv segment_starts : FixedArray[Int32]
  priv segment_capacities : FixedArray[Int32]
  priv legacy_first_edges : FixedArray[Int32]
  priv legacy_segment_starts : FixedArray[Int32]
  priv legacy_segment_capacities : FixedArray[Int32]
  priv mut legacy_slot_count : Int32
  priv mut legacy_targets : Array[UInt32]
  priv mut legacy_relocation_count : Int32
  priv mut slots : ContractorEdgeSlots
  priv mut slot_count : Int32
  priv mut edge_count : Int32
  priv mut edge_storage_allocation_count : Int32
  priv mut relocated_edge_count : Int64
  priv mut shared_slots : @sys.ForkJoinBuffer?
  priv mut shared_capacity : Int32
  priv mut shared_owner : Int32
  priv dirty_nodes : FixedArray[Bool]
  priv mut shared_snapshot : Bytes?
}

///|
const SHARED_NODE_BYTES : Int32 = 8

///|
const SHARED_EDGE_BYTES : Int32 = 28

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
fn ContractorEdgeSlots::copy_slot(
  self : ContractorEdgeSlots,
  from : Int32,
  to : Int32,
) -> Unit {
  self.targets[to] = self.targets[from]
  self.weights[to] = self.weights[from]
  self.durations[to] = self.durations[from]
  self.distances[to] = self.distances[from]
  self.ids[to] = self.ids[from]
  self.original_edges[to] = self.original_edges[from]
  self.flags[to] = self.flags[from]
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
  let segment_starts = FixedArray::make(count, 0)
  let segment_capacities = FixedArray::make(count, 0)
  let legacy_first_edges = FixedArray::make(count, 0)
  let legacy_segment_starts = FixedArray::make(count, 0)
  let legacy_segment_capacities = FixedArray::make(count, 0)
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
    segment_starts[node] = edge_count
    segment_capacities[node] = degrees[node]
    legacy_first_edges[node] = edge_count
    legacy_segment_starts[node] = edge_count
    legacy_segment_capacities[node] = degrees[node]
    next_edge[node] = edge_count
    edge_count += degrees[node]
  }
  let slots = ContractorEdgeSlots::new(edge_count)
  let legacy_targets = Array::make(edge_count, @base.SPECIAL_NODEID)
  for edge in edges {
    if edge.source < source_limit {
      let source = edge.source.reinterpret_as_int()
      let index = next_edge[source]
      slots.targets[index] = edge.target
      slots.store_data(index, edge.data)
      legacy_targets[index] = edge.target
      next_edge[source] += 1
    }
  }
  {
    first_edges,
    degrees,
    segment_starts,
    segment_capacities,
    legacy_first_edges,
    legacy_segment_starts,
    legacy_segment_capacities,
    legacy_slot_count: edge_count,
    legacy_targets,
    legacy_relocation_count: 0,
    slots,
    slot_count: edge_count,
    edge_count,
    edge_storage_allocation_count: 1,
    relocated_edge_count: 0L,
    shared_slots: None,
    shared_capacity: 0,
    shared_owner: -1,
    dirty_nodes: FixedArray::make(count, false),
    shared_snapshot: None,
  }
}

///|
fn ContractorGraph::is_shared_reader(self : ContractorGraph) -> Bool {
  self.shared_slots is Some(_) && @sys.shm_process_id() != self.shared_owner
}

///|
fn ContractorGraph::shared_slot_offset(
  self : ContractorGraph,
  edge : Int32,
  field : Int32,
) -> Int32 {
  self.first_edges.length() * SHARED_NODE_BYTES +
  edge * SHARED_EDGE_BYTES +
  field
}

///|
fn shared_read_u32(bytes : Bytes, offset : Int32) -> UInt32 {
  bytes[offset].to_uint() |
  (bytes[offset + 1].to_uint() << 8) |
  (bytes[offset + 2].to_uint() << 16) |
  (bytes[offset + 3].to_uint() << 24)
}

///|
fn ContractorGraph::read_shared_snapshot(self : ContractorGraph) -> Bytes raise {
  if self.shared_snapshot is Some(bytes) {
    return bytes
  }
  let size = self.first_edges.length() * SHARED_NODE_BYTES +
    self.shared_capacity * SHARED_EDGE_BYTES
  let bytes = self.shared_slots.unwrap().get_bytes(0, 0, size)
  self.shared_snapshot = Some(bytes)
  bytes
}

///|
fn ContractorGraph::sync_shared(
  self : ContractorGraph,
) -> Unit raise @base.Exception {
  try {
    guard self.shared_slots is Some(current) else { return }
    let node_count = self.first_edges.length()
    let required = node_count.to_int64() * SHARED_NODE_BYTES.to_int64() +
      self.slots.targets.length().to_int64() * SHARED_EDGE_BYTES.to_int64()
    guard required <= @int.MAX_VALUE.to_int64() else {
      raise @base.exception("shared contractor graph is too large")
    }
    let resized = self.shared_capacity < self.slots.targets.length()
    let shared = if resized {
      let replacement = @sys.ForkJoinBuffer::new(1, required.to_int())
      self.shared_slots = Some(replacement)
      self.shared_capacity = self.slots.targets.length()
      current.close()
      replacement
    } else {
      current
    }
    if resized {
      for node in 0..<node_count {
        self.dirty_nodes[node] = true
      }
    }
    self.shared_snapshot = None
    let previous = if resized {
      None
    } else {
      Some(shared.get_bytes(0, 0, required.to_int()))
    }
    let bytes = FixedArray::makei(required.to_int(), index => {
      match previous {
        Some(data) => data[index]
        None => b'\x00'
      }
    })
    for node in 0..<node_count {
      if self.dirty_nodes[node] {
        bytes.unsafe_write_uint32_le(
          node * 4,
          self.first_edges[node].reinterpret_as_uint(),
        )
        bytes.unsafe_write_uint32_le(
          node_count * 4 + node * 4,
          self.degrees[node].reinterpret_as_uint(),
        )
        let first = self.first_edges[node]
        let end = first + self.degrees[node]
        for edge in first..<end {
          let offset = node_count * SHARED_NODE_BYTES + edge * SHARED_EDGE_BYTES
          bytes.unsafe_write_uint32_le(offset, self.slots.targets[edge])
          bytes.unsafe_write_uint32_le(
            offset + 4,
            self.slots.weights[edge].reinterpret_as_uint(),
          )
          bytes.unsafe_write_uint32_le(
            offset + 8,
            self.slots.durations[edge].reinterpret_as_uint(),
          )
          bytes.unsafe_write_uint32_le(
            offset + 12,
            self.slots.distances[edge].reinterpret_as_uint(),
          )
          bytes.unsafe_write_uint32_le(offset + 16, self.slots.ids[edge])
          bytes.unsafe_write_uint32_le(
            offset + 20,
            self.slots.original_edges[edge],
          )
          bytes.unsafe_write_uint32_le(
            offset + 24,
            self.slots.flags[edge].to_uint(),
          )
        }
        self.dirty_nodes[node] = false
      }
    }
    shared.set_bytes(0, 0, Bytes::from_array(bytes[:]))
  } catch {
    @base.Exception(_) as error => raise error
    _ => raise @base.exception("could not synchronize shared contractor graph")
  }
}

///|
fn ContractorGraph::enable_shared(
  self : ContractorGraph,
) -> Unit raise @base.Exception {
  guard self.shared_slots is None else { return }
  let node_bytes = self.first_edges.length().to_int64() *
    SHARED_NODE_BYTES.to_int64()
  let edge_bytes = self.slots.targets.length().to_int64() *
    SHARED_EDGE_BYTES.to_int64()
  let size = node_bytes + edge_bytes
  guard size <= @int.MAX_VALUE.to_int64() else {
    raise @base.exception("shared contractor graph is too large")
  }
  self.shared_slots = Some(
    @sys.ForkJoinBuffer::new(1, size.to_int()) catch {
      _ => raise @base.exception("could not allocate shared contractor graph")
    },
  )
  self.shared_capacity = self.slots.targets.length()
  self.shared_owner = @sys.shm_process_id()
  self.shared_snapshot = None
  for node in 0..<self.first_edges.length() {
    self.dirty_nodes[node] = true
  }
  self.sync_shared()
}

///|
fn ContractorGraph::disable_shared(self : ContractorGraph) -> Unit {
  if self.shared_slots is Some(shared) {
    shared.close() catch {
      _ => ()
    }
    self.shared_slots = None
    self.shared_capacity = 0
    self.shared_owner = -1
    self.shared_snapshot = None
  }
}

///|
pub fn ContractorGraph::get_edge_data(
  self : ContractorGraph,
  edge : UInt32,
) -> ContractorEdgeData {
  let index = edge.reinterpret_as_int()
  if self.is_shared_reader() {
    return try {
      let bytes = self.read_shared_snapshot()
      let offset = self.shared_slot_offset(index, 0)
      let weight = shared_read_u32(bytes, offset + 4).reinterpret_as_int()
      let duration = shared_read_u32(bytes, offset + 8).reinterpret_as_int()
      let distance = shared_read_u32(bytes, offset + 12)
      let id = shared_read_u32(bytes, offset + 16)
      let original_edges = shared_read_u32(bytes, offset + 20)
      let flags = shared_read_u32(bytes, offset + 24).to_byte()
      {
        weight: @base.to_alias(weight),
        duration: @base.to_alias(duration),
        distance: @base.to_alias(Float::reinterpret_from_uint(distance)),
        id,
        original_edges,
        shortcut: (flags & SHORTCUT_FLAG) != 0,
        forward: (flags & FORWARD_FLAG) != 0,
        backward: (flags & BACKWARD_FLAG) != 0,
      }
    } catch {
      _ => ContractorEdgeData::default()
    }
  }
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
  if self.is_shared_reader() {
    let bytes = self.read_shared_snapshot() catch { _ => Bytes::make(0, 0) }
    return shared_read_u32(
      bytes,
      self.shared_slot_offset(edge.reinterpret_as_int(), 0),
    )
  }
  self.slots.targets[edge.reinterpret_as_int()]
}

///|
pub fn ContractorGraph::begin_edges(
  self : ContractorGraph,
  node : UInt32,
) -> Int32 {
  if self.is_shared_reader() {
    let bytes = self.read_shared_snapshot() catch { _ => Bytes::make(0, 0) }
    return shared_read_u32(bytes, node.reinterpret_as_int() * 4).reinterpret_as_int()
  }
  self.first_edges[node.reinterpret_as_int()]
}

///|
pub fn ContractorGraph::end_edges(
  self : ContractorGraph,
  node : UInt32,
) -> Int32 {
  let index = node.reinterpret_as_int()
  if self.is_shared_reader() {
    let bytes = self.read_shared_snapshot() catch { _ => Bytes::make(0, 0) }
    let first = shared_read_u32(bytes, index * 4).reinterpret_as_int()
    let degree = shared_read_u32(
      bytes,
      self.first_edges.length() * 4 + index * 4,
    ).reinterpret_as_int()
    return first + degree
  }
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
  if self.is_shared_reader() {
    let bytes = self.read_shared_snapshot() catch { _ => Bytes::make(0, 0) }
    return shared_read_u32(
      bytes,
      self.first_edges.length() * 4 + node.reinterpret_as_int() * 4,
    ).reinterpret_as_int()
  }
  self.degrees[node.reinterpret_as_int()]
}

///|
fn ContractorGraph::mark_node_dirty(
  self : ContractorGraph,
  node : UInt32,
) -> Unit {
  self.dirty_nodes[node.reinterpret_as_int()] = true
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
fn ContractorGraph::ensure_segment_space(
  self : ContractorGraph,
  node : Int32,
  prepend : Bool,
) -> Unit raise @base.Exception {
  let first = self.first_edges[node]
  let degree = self.degrees[node]
  let start = self.segment_starts[node]
  let capacity = self.segment_capacities[node]
  let available = if prepend {
    first > start
  } else {
    first + degree < start + capacity
  }
  if available {
    return
  }
  let grown_capacity = (capacity.to_int64() * 2L)
    .max(degree.to_int64() + 1L)
    .max(8L)
  let next_count = self.slot_count.to_int64() + grown_capacity
  if next_count >= @int.MAX_VALUE.to_int64() - 1L {
    raise @base.exception(
      "There are too many edges, maximum edge index capacity reached.",
    )
  }
  let allocated = self.slots.targets.length()
  if next_count > allocated.to_int64() {
    let grown = (allocated.to_int64() * 2L)
      .max(next_count)
      .max(8L)
      .min(@int.MAX_VALUE.to_int64())
    let slots = ContractorEdgeSlots::new(grown.to_int())
    self.slots.copy_range(slots, 0, 0, self.slot_count)
    self.slots = slots
    self.edge_storage_allocation_count += 1
  }
  let new_start = self.slot_count
  let new_capacity = grown_capacity.to_int()
  let new_first = new_start + (new_capacity - degree) / 2
  self.slots.copy_range(self.slots, first, new_first, degree)
  self.relocated_edge_count += degree.to_int64()
  for index in first..<(first + degree) {
    self.slots.targets[index] = @base.SPECIAL_NODEID
  }
  self.segment_starts[node] = new_start
  self.segment_capacities[node] = new_capacity
  self.first_edges[node] = new_first
  self.slot_count = next_count.to_int()
}

///|
fn ContractorGraph::legacy_insert_edge(
  self : ContractorGraph,
  node : Int32,
  target : UInt32,
) -> Bool raise @base.Exception {
  let mut first = self.legacy_first_edges[node]
  let degree = self.degrees[node]
  let mut prepend = false
  let end = first + degree
  if end == self.legacy_slot_count ||
    self.legacy_targets[end] != @base.SPECIAL_NODEID {
    if degree > 0 &&
      first > 0 &&
      self.legacy_targets[first - 1] == @base.SPECIAL_NODEID {
      first -= 1
      self.legacy_targets[first] = self.legacy_targets[end - 1]
      prepend = true
    } else {
      let span = (degree.to_double() * 1.1).to_int64() + 2L
      let next_count = self.legacy_slot_count.to_int64() + span
      if next_count >= @int.MAX_VALUE.to_int64() - 1L {
        raise @base.exception(
          "There are too many edges, maximum edge index capacity reached.",
        )
      }
      let new_first = self.legacy_slot_count
      while self.legacy_targets.length() < next_count.to_int() {
        self.legacy_targets.push(@base.SPECIAL_NODEID)
      }
      for offset in 0..<degree {
        self.legacy_targets[new_first + offset] = self.legacy_targets[first +
          offset]
      }
      for index in first..<end {
        self.legacy_targets[index] = @base.SPECIAL_NODEID
      }
      first = new_first
      self.legacy_slot_count = next_count.to_int()
      self.legacy_relocation_count += 1
    }
    self.legacy_first_edges[node] = first
  }
  self.legacy_targets[first + degree] = target
  prepend
}

///|
fn ContractorGraph::insert_edge(
  self : ContractorGraph,
  edge : ContractorEdge,
) -> Unit raise @base.Exception {
  let node = edge.source.reinterpret_as_int()
  let degree = self.degrees[node]
  let prepend = self.legacy_insert_edge(node, edge.target)
  self.ensure_segment_space(node, prepend)
  let mut first = self.first_edges[node]
  if prepend {
    self.slots.copy_slot(first + degree - 1, first - 1)
    first -= 1
    self.first_edges[node] = first
  }
  let index = first + degree
  self.slots.targets[index] = edge.target
  self.slots.store_data(index, edge.data)
  self.degrees[node] += 1
  self.edge_count += 1
  self.dirty_nodes[node] = true
}

///|
fn ContractorGraph::delete_edges_to(
  self : ContractorGraph,
  source : UInt32,
  target : UInt32,
) -> Unit {
  let source_index = source.reinterpret_as_int()
  let legacy_first = self.legacy_first_edges[source_index]
  let mut legacy_end = legacy_first + self.degrees[source_index]
  let mut legacy_index = legacy_first
  while legacy_index < legacy_end {
    if self.legacy_targets[legacy_index] == target {
      legacy_end -= 1
      if legacy_index != legacy_end {
        self.legacy_targets[legacy_index] = self.legacy_targets[legacy_end]
      }
      self.legacy_targets[legacy_end] = @base.SPECIAL_NODEID
    } else {
      legacy_index += 1
    }
  }
  let first = self.first_edges[source_index]
  let mut end = first + self.degrees[source_index]
  let mut index = first
  let mut deleted = false
  while index < end {
    if self.slots.targets[index] == target {
      deleted = true
      end -= 1
      if index != end {
        self.slots.copy_slot(end, index)
      }
      self.slots.targets[end] = @base.SPECIAL_NODEID
      self.edge_count -= 1
    } else {
      index += 1
    }
  }
  self.degrees[source_index] = end - first
  if deleted {
    self.dirty_nodes[source_index] = true
  }
}

///|
fn ContractorGraph::compact(
  self : ContractorGraph,
) -> Unit raise @base.Exception {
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
      self.sync_shared()
      return
    }
  }
  let slots = ContractorEdgeSlots::new(self.edge_count)
  let legacy_targets = Array::make(self.edge_count, @base.SPECIAL_NODEID)
  self.edge_storage_allocation_count += 1
  let mut next = 0
  for node in 0..<self.first_edges.length() {
    let degree = self.degrees[node]
    let old_first = self.first_edges[node]
    self.slots.copy_range(slots, old_first, next, degree)
    for offset in 0..<degree {
      legacy_targets[next + offset] = self.slots.targets[old_first + offset]
    }
    self.first_edges[node] = next
    self.segment_starts[node] = next
    self.segment_capacities[node] = degree
    next += degree
  }
  self.slots = slots
  self.slot_count = next
  self.legacy_targets = legacy_targets
  self.legacy_slot_count = next
  for node in 0..<self.first_edges.length() {
    self.legacy_first_edges[node] = self.first_edges[node]
    self.legacy_segment_starts[node] = self.first_edges[node]
    self.legacy_segment_capacities[node] = self.degrees[node]
    self.dirty_nodes[node] = true
  }
  self.sync_shared()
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
  let segment_starts = FixedArray::make(count, 0)
  let segment_capacities = FixedArray::make(count, 0)
  let legacy_first_edges = FixedArray::make(count, 0)
  let legacy_segment_starts = FixedArray::make(count, 0)
  let legacy_segment_capacities = FixedArray::make(count, 0)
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
  let legacy_targets = Array::make(edge_count, @base.SPECIAL_NODEID)
  for node in 0..<count {
    segment_starts[node] = first_edges[node]
    segment_capacities[node] = degrees[node]
    legacy_first_edges[node] = first_edges[node]
    legacy_segment_starts[node] = first_edges[node]
    legacy_segment_capacities[node] = degrees[node]
    if degrees[node] > 0 {
      let first = self.first_edges[node]
      let mut next = first_edges[node]
      for edge in first..<(first + self.degrees[node]) {
        if keep[self.slots.targets[edge].reinterpret_as_int()] {
          self.slots.copy_range(slots, edge, next, 1)
          legacy_targets[next] = self.slots.targets[edge]
          next += 1
        }
      }
    }
  }
  {
    first_edges,
    degrees,
    segment_starts,
    segment_capacities,
    legacy_first_edges,
    legacy_segment_starts,
    legacy_segment_capacities,
    legacy_slot_count: edge_count,
    legacy_targets,
    legacy_relocation_count: 0,
    slots,
    slot_count: edge_count,
    edge_count,
    edge_storage_allocation_count: 1,
    relocated_edge_count: 0L,
    shared_slots: None,
    shared_capacity: 0,
    shared_owner: -1,
    shared_snapshot: None,
    dirty_nodes: FixedArray::make(count, false),
  }
}

///|
pub type ContractorEdge = @ds.InputEdge[ContractorEdgeData]
