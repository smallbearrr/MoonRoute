// MoonRoute infrastructure, no OSRM source.

///|
fn read_query_block(
  index : @io.SharedDataIndex,
  name : String,
  width : UInt64,
  entries? : UInt64,
) -> Bytes raise {
  let entries = match entries {
    Some(count) => count
    None => index.get_block_entries(name)
  }
  guard entries <= 2147483647UL / width &&
    entries * width <= index.get_block_size(name) else {
    raise @base.exception("Invalid byte size for \{name}")
  }
  let size = (entries * width).to_int()
  let bytes = Bytes::make(size, 0)
  if size != 0 {
    @sys.shm_read(
      index.get_block_ptr(name).reinterpret_as_int64(),
      0,
      bytes,
      size,
    )
  }
  bytes
}

///|
priv struct QueryGraphBlocks {
  nodes : Bytes
  edge_blocks : Array[Bytes]
  edge_width : Int32
  stored_edge_count : UInt32
  edge_count : UInt32
}

///|
// Keep each record in one block, including for graphs larger than a Bytes value.
const QUERY_EDGE_BLOCK_RECORDS = 1048576

///|
fn QueryGraphBlocks::load(
  index : @io.SharedDataIndex,
  name : String,
  edge_width : Int32,
) -> QueryGraphBlocks raise {
  let nodes = read_query_block(index, name + "/node_array", 4UL)
  let edge_name = name + "/edge_array"
  let entries = index.get_block_entries(edge_name)
  let width = edge_width.to_uint64()
  guard entries <= 2147483647UL &&
    entries * width <= index.get_block_size(edge_name) else {
    raise @base.exception("Invalid byte size for \{edge_name}")
  }
  guard nodes.length() >= 4 else {
    raise @base.exception("Missing node sentinel in \{name}")
  }
  let edge_count = nodes.unsafe_read_uint32_le(nodes.length() - 4)
  guard edge_count.to_uint64() <= entries else {
    raise @base.exception("Invalid edge count in \{name}")
  }
  let address = index.get_block_ptr(edge_name).reinterpret_as_int64()
  let count = entries.to_int()
  let edge_blocks = []
  for start = 0; start < count; {
    let length = (count - start).min(QUERY_EDGE_BLOCK_RECORDS)
    let size = length * edge_width
    let bytes = Bytes::make(size, 0)
    @sys.shm_read(
      address + start.to_int64() * edge_width.to_int64(),
      0,
      bytes,
      size,
    )
    edge_blocks.push(bytes)
    continue start + length
  }
  {
    nodes,
    edge_blocks,
    edge_width,
    stored_edge_count: count.reinterpret_as_uint(),
    edge_count,
  }
}

///|
fn QueryGraphBlocks::node_count(self : Self) -> UInt32 {
  (self.nodes.length() / 4 - 1).reinterpret_as_uint()
}

///|
fn QueryGraphBlocks::first_edge(self : Self, node : UInt32) -> Int32 {
  guard node <= self.node_count() else { abort("graph node out of bounds") }
  self.nodes
  .unsafe_read_uint32_le(node.reinterpret_as_int() * 4)
  .reinterpret_as_int()
}

///|
fn QueryGraphBlocks::edge_block(self : Self, edge : UInt32) -> Bytes {
  guard edge < self.stored_edge_count else { abort("graph edge out of bounds") }
  self.edge_blocks[edge.reinterpret_as_int() / QUERY_EDGE_BLOCK_RECORDS]
}

///|
fn QueryGraphBlocks::edge_offset(self : Self, edge : UInt32) -> Int32 {
  edge.reinterpret_as_int() % QUERY_EDGE_BLOCK_RECORDS * self.edge_width
}

///|
fn QueryGraphBlocks::target(self : Self, edge : UInt32) -> UInt32 {
  self.edge_block(edge).unsafe_read_uint32_le(self.edge_offset(edge))
}

///|
fn QueryGraphBlocks::turn_id(self : Self, edge : UInt32) -> UInt32 {
  self.edge_block(edge).unsafe_read_uint32_le(self.edge_offset(edge) + 4)
}

///|
fn read_query_word(bytes : Bytes, index : UInt32) -> UInt32 {
  guard index < (bytes.length() / 4).reinterpret_as_uint() else {
    abort("graph word out of bounds")
  }
  bytes.unsafe_read_uint32_le(index.reinterpret_as_int() * 4)
}

///|
priv struct QueryEdgeBits {
  count : Int32
  bytes : Bytes
}

///|
fn QueryEdgeBits::load(
  index : @io.SharedDataIndex,
  name : String,
) -> QueryEdgeBits raise {
  let count = index.get_block_entries(name)
  guard count <= 2147483647UL else {
    raise @base.exception("Invalid bit count for \{name}")
  }
  let bytes = read_query_block(index, name, 8UL, entries=(count + 63UL) / 64UL)
  { count: count.to_int(), bytes, }
}

///|
fn QueryEdgeBits::at(self : Self, index : Int32) -> Bool {
  guard index >= 0 && index < self.count else {
    abort("edge bit out of bounds")
  }
  (self.bytes[index / 8].to_int() & (1 << (index % 8))) != 0
}

///|
priv struct QueryMLDGraph {
  topology : QueryGraphBlocks
  border_offsets : Bytes
  weights : Bytes
  durations : Bytes
  distances : Bytes
  forward : QueryEdgeBits
  backward : QueryEdgeBits
}

///|
fn QueryMLDGraph::load(index : @io.SharedDataIndex) -> QueryMLDGraph raise {
  let name = "/mld/multilevelgraph"
  let topology = QueryGraphBlocks::load(index, name, 8)
  let border_offsets = read_query_block(
    index,
    name + "/node_to_edge_offset",
    1UL,
  )
  guard !border_offsets.is_empty() &&
    border_offsets[border_offsets.length() - 1] != 0 else {
    raise @base.exception("Invalid graph level offsets in \{name}")
  }
  {
    topology,
    border_offsets,
    weights: read_query_block(index, name + "/node_weights", 4UL),
    durations: read_query_block(index, name + "/node_durations", 4UL),
    distances: read_query_block(index, name + "/node_distances", 4UL),
    forward: QueryEdgeBits::load(index, name + "/is_forward_edge"),
    backward: QueryEdgeBits::load(index, name + "/is_backward_edge"),
  }
}

///|
fn QueryMLDGraph::levels(self : Self) -> Int32 {
  self.border_offsets[self.border_offsets.length() - 1].to_int()
}

///|
fn QueryMLDGraph::border_edges(
  self : Self,
  level : @base.LevelID,
  node : @base.NodeID,
) -> MLDEdgeRange {
  let end = self.topology.first_edge(node + 1U)
  let index = node.to_uint64() * self.levels().to_uint64()
  let begin = if index >= (self.border_offsets.length() - 1).to_uint64() {
    if level == 0 {
      self.topology.first_edge(node)
    } else {
      end
    }
  } else {
    self.topology.first_edge(node) +
    self.border_offsets[(index + level.to_uint64()).to_int()].to_int()
  }
  @base.irange(begin, end)
}

///|
priv struct QueryCHGraph {
  topology : QueryGraphBlocks
  filter : QueryEdgeBits
}

///|
fn QueryCHGraph::load(
  index : @io.SharedDataIndex,
  metric_name : String,
  slot : Int32,
  cache~ : FacadeDataCache? = None,
) -> QueryCHGraph raise {
  let name = "/ch/metrics/" + metric_name
  let path = name + "/contracted_graph"
  let topology = match cache {
    Some(cache) =>
      match cache.ch.get(metric_name) {
        Some(topology) => topology
        None => {
          let topology = QueryGraphBlocks::load(index, path, 20)
          cache.ch[metric_name] = topology
          topology
        }
      }
    None => QueryGraphBlocks::load(index, path, 20)
  }
  { topology, filter: load_ch_filter(index, name, slot, topology.edge_count), }
}

///|
fn load_ch_filter(
  index : @io.SharedDataIndex,
  metric_path : String,
  slot : Int32,
  edge_count : UInt32,
) -> QueryEdgeBits raise {
  let name = metric_path + "/exclude/" + slot.to_string() + "/edge_filter"
  let filter = QueryEdgeBits::load(index, name)
  guard filter.count == 0 || filter.count.reinterpret_as_uint() == edge_count else {
    raise @base.exception("Invalid edge filter size for \{name}")
  }
  filter
}

///|
fn QueryCHGraph::accepts(self : Self, edge : Int32) -> Bool {
  self.filter.count == 0 || self.filter.at(edge)
}

///|
fn QueryCHGraph::edge_data(self : Self, edge : UInt32) -> CHEdgeData {
  let data = self.edge_value(edge)
  {
    turn_id: data.turn_id,
    shortcut: data.shortcut,
    weight: @base.to_alias(data.weight),
    duration: data.duration,
    forward: data.forward,
    backward: data.backward,
    distance: @base.to_alias(data.distance),
  }
}

///|
fn QueryCHGraph::edge_value(self : Self, edge : UInt32) -> CHEdgeValue {
  let bytes = self.topology.edge_block(edge)
  let offset = self.topology.edge_offset(edge)
  let turn_and_shortcut = bytes.unsafe_read_uint32_le(offset + 4)
  let duration_and_direction = bytes.unsafe_read_uint32_le(offset + 12)
  {
    turn_id: turn_and_shortcut & 0x7fffffffU,
    shortcut: turn_and_shortcut >> 31 == 1U,
    weight: bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int(),
    duration: (duration_and_direction & 0x3fffffffU).reinterpret_as_int(),
    forward: (duration_and_direction >> 30) & 1U,
    backward: duration_and_direction >> 31,
    distance: Float::reinterpret_from_uint(
      bytes.unsafe_read_uint32_le(offset + 16),
    ),
  }
}

///|
fn query_edge_block_run_end(edge : Int32, last : Int32) -> Int32 {
  guard edge >= 0 && last >= edge else { abort("invalid graph edge range") }
  let block_remaining = QUERY_EDGE_BLOCK_RECORDS -
    edge % QUERY_EDGE_BLOCK_RECORDS
  let edge_remaining = last - edge
  if edge_remaining <= block_remaining {
    last
  } else {
    edge + block_remaining
  }
}

///|
fn query_edge_range_is_valid(
  first : Int32,
  last : Int32,
  edge_count : UInt32,
  stored_edge_count : UInt32,
) -> Bool {
  first >= 0 &&
  last >= first &&
  edge_count.to_uint64() <= stored_edge_count.to_uint64() &&
  last.to_uint64() <= edge_count.to_uint64() &&
  last.to_uint64() <= stored_edge_count.to_uint64()
}

///|
fn QueryCHGraph::visit_routing_edges(
  self : Self,
  node : UInt32,
  visit : (CHRoutingEdgeValue) -> Bool,
) -> Unit {
  let mut edge = self.topology.first_edge(node)
  let last = self.topology.first_edge(node + 1U)
  guard query_edge_range_is_valid(
    edge,
    last,
    self.topology.edge_count,
    self.topology.stored_edge_count,
  ) else {
    abort("graph edge range out of bounds")
  }
  while edge < last {
    guard edge >= 0 &&
      edge.to_uint64() < self.topology.stored_edge_count.to_uint64() else {
      abort("graph edge out of bounds")
    }
    let block_index = edge / QUERY_EDGE_BLOCK_RECORDS
    let end = query_edge_block_run_end(edge, last)
    let bytes = self.topology.edge_blocks[block_index]
    while edge < end {
      if self.accepts(edge) {
        let offset = edge % QUERY_EDGE_BLOCK_RECORDS * self.topology.edge_width
        let duration_and_direction = bytes.unsafe_read_uint32_le(offset + 12)
        let value = {
          edge: edge.reinterpret_as_uint(),
          target: bytes.unsafe_read_uint32_le(offset),
          weight: bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int(),
          forward: (duration_and_direction >> 30) & 1U,
          backward: duration_and_direction >> 31,
        }
        if !visit(value) {
          return
        }
      }
      edge += 1
    }
  }
}
