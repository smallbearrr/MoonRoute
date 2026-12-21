// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/edge_based_graph_reader.hpp

///|
pub(open) trait EdgeBasedGraphReaderOutput {
  fn from_edge(@base.NodeID, @base.NodeID, @model.EdgeData) -> Self
}

///|
pub impl EdgeBasedGraphReaderOutput for @model.EdgeBasedEdge with fn from_edge(
  source,
  target,
  data,
) {
  @model.EdgeBasedEdge::with_data(source, target, { ..data, })
}

///|
pub impl EdgeBasedGraphReaderOutput for DynamicEdgeBasedGraphEdge with fn from_edge(
  source,
  target,
  data,
) {
  { source, target, data: EdgeBasedGraphEdgeData::from_base(data), }
}

///|
pub fn split_bidirectional_edges(
  edges : ArrayView[@model.EdgeBasedEdge],
) -> Array[@model.EdgeBasedEdge] {
  let directed : Array[@model.EdgeBasedEdge] = []
  for edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    let weight = if @base.from_alias(edge.data.weight) < 1 {
      @base.to_alias(1)
    } else {
      edge.data.weight
    }
    directed.push(
      @model.EdgeBasedEdge::with_values(
        edge.source,
        edge.target,
        edge.data.turn_id,
        weight,
        edge.data.duration,
        edge.data.distance,
        edge.data.forward,
        edge.data.backward,
      ),
    )
    directed.push(
      @model.EdgeBasedEdge::with_values(
        edge.target,
        edge.source,
        edge.data.turn_id,
        weight,
        edge.data.duration,
        edge.data.distance,
        edge.data.backward,
        edge.data.forward,
      ),
    )
  }
  directed
}

///|
pub fn[OutputEdge : EdgeBasedGraphReaderOutput] prepare_edges_for_usage_in_graph(
  input_edges : ArrayView[@model.EdgeBasedEdge],
) -> Array[OutputEdge] {
  let edges = input_edges.map(edge => {
    @model.EdgeBasedEdge::with_values(
      edge.source,
      edge.target,
      edge.data.turn_id,
      edge.data.weight,
      edge.data.duration,
      edge.data.distance,
      edge.data.forward,
      edge.data.backward,
    )
  })
  edges.sort_by((left, right) => {
    if left.source != right.source {
      left.source.compare(right.source)
    } else if left.target != right.target {
      left.target.compare(right.target)
    } else if left.data.forward != right.data.forward {
      right.data.forward.compare(left.data.forward)
    } else {
      @base.from_alias(left.data.weight).compare(
        @base.from_alias(right.data.weight),
      )
    }
  })

  let output : Array[OutputEdge] = []
  let mut begin = 0
  while begin < edges.length() {
    let source = edges[begin].source
    let target = edges[begin].target
    let mut end = begin + 1
    while end < edges.length() &&
          edges[end].source == source &&
          edges[end].target == target {
      end += 1
    }

    if source != target {
      let mut first_backward = begin
      while first_backward < end && !edges[first_backward].data.backward {
        first_backward += 1
      }
      if first_backward == begin {
        output.push(
          OutputEdge::from_edge(source, target, edges[first_backward].data),
        )
      } else if first_backward == end {
        output.push(OutputEdge::from_edge(source, target, edges[begin].data))
      } else if edges[begin].data.weight == edges[first_backward].data.weight {
        let merged = @model.EdgeData::with_values(
          edges[begin].data.turn_id,
          edges[begin].data.weight,
          edges[begin].data.distance,
          edges[begin].data.duration,
          edges[begin].data.forward,
          true,
        )
        output.push(OutputEdge::from_edge(source, target, merged))
      } else {
        output.push(OutputEdge::from_edge(source, target, edges[begin].data))
        output.push(
          OutputEdge::from_edge(source, target, edges[first_backward].data),
        )
      }
    }
    begin = end
  }
  output
}

///|
pub fn graph_to_edges(
  edge_based_graph : DynamicEdgeBasedGraph,
) -> Array[@model.EdgeBasedEdge] {
  let graph = edge_based_graph.graph
  let empty = @model.EdgeBasedEdge::new()
  // Most turns contribute two adjacency entries. Grow only for sparse IDs
  // and defer constructing independent defaults until we know the holes.
  let edges = Array::make(graph.number_of_edges / 2, empty)
  let mut max_turn_id = 0U
  let mut filled = 0
  for node in 0..<graph.number_of_nodes {
    let adjacency = graph.node_array[node]
    for index in adjacency.first_edge..<(adjacency.first_edge + adjacency.edges) {
      let slot = graph.edge_list[index]
      let data = slot.data.unwrap().base
      max_turn_id = max_turn_id.max(data.turn_id)
      if data.forward {
        let turn = data.turn_id.reinterpret_as_int()
        guard turn >= 0 && turn < 0x7fffffff else {
          abort("turn index out of bounds")
        }
        if turn >= edges.length() {
          // Reserve geometrically for increasing sparse IDs.
          let capacity = edges.capacity()
          if turn >= capacity && capacity <= 0x3fffffff {
            edges.reserve_capacity((turn + 1).max(capacity * 2))
          }
          edges.resize(turn + 1, empty)
        }
        if physical_equal(edges[turn], empty) {
          filled += 1
        }
        edges[turn] = @model.EdgeBasedEdge::with_values(
          node.reinterpret_as_uint(),
          slot.target,
          data.turn_id,
          data.weight,
          data.duration,
          data.distance,
          true,
          false,
        )
      }
    }
  }
  let length = (max_turn_id.reinterpret_as_int() + 1).max(0)
  guard length > 0 || filled == 0 else { abort("turn index out of bounds") }
  edges.resize(length, empty)
  if filled < length {
    for i in 0..<length {
      if physical_equal(edges[i], empty) {
        edges[i] = @model.EdgeBasedEdge::new()
      }
    }
  }
  edges
}

///|
/// Only the first two fields participate in sorting. Keep both directions
/// in input order before sorting, including loops, to preserve tie selection.
#valtype
priv struct DirectedOrder {
  endpoints : UInt64
  priority : UInt32
  record : UInt32
}

///|
fn directed_order(
  source : UInt32,
  target : UInt32,
  weight : UInt32,
  forward : Bool,
  backward : Bool,
  index : Int32,
) -> DirectedOrder {
  // Normalized weights fit in 31 bits, as do array indices.
  {
    endpoints: (source.to_uint64() << 32) | target.to_uint64(),
    priority: if forward {
      weight
    } else {
      weight | 0x80000000U
    },
    record: (index.reinterpret_as_uint() << 1) |
    (if backward { 1U } else { 0U }),
  }
}

///|
fn DirectedOrder::append_to(
  self : DirectedOrder,
  slots : Array[DynamicEdgeBasedGraphEdge],
  input : Array[@model.EdgeBasedEdge],
  merge : Bool,
) -> Unit {
  let edge = input[(self.record >> 1).reinterpret_as_int()]
  let target = self.endpoints.to_uint()
  let backward = merge || (self.record & 1U) != 0U
  // The reader owns the original record. Only the mirrored slot needs
  // another mutable payload. Its flags come entirely from the order key.
  let data = if target == edge.target {
    edge.data.backward = backward
    edge.data
  } else {
    { ..edge.data, forward: self.priority < 0x80000000U, backward, }
  }
  slots.push({
    source: (self.endpoints >> 32).to_uint(),
    target,
    data: { base: data, },
  })
}

///|
fn compare_directed(left : DirectedOrder, right : DirectedOrder) -> Int32 {
  if left.endpoints != right.endpoints {
    left.endpoints.compare(right.endpoints)
  } else {
    left.priority.compare(right.priority)
  }
}

///|
/// Count by source, then sort the short runs of a sparse graph locally.
/// Equal keys can select different turn metadata under a local sort. In
/// that case redo the original full sort with its exact input sequence.
fn directed_edges_in_order(
  edges : Array[@model.EdgeBasedEdge],
  nodes : Int32,
) -> FixedArray[DirectedOrder] {
  let positions = FixedArray::make(nodes.max(0), 0)
  let mut valid = 0
  let mut group_by_source = true
  for edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    valid += 1
    let source = edge.source.reinterpret_as_int()
    let target = edge.target.reinterpret_as_int()
    if source < 0 || source >= nodes || target < 0 || target >= nodes {
      group_by_source = false
    } else {
      positions[source] += 1
      positions[target] += 1
    }
  }
  guard valid <= 0x3fffffff else { abort("directed edge index out of bounds") }
  let order = FixedArray::make(valid * 2, DirectedOrder::{
    endpoints: 0UL,
    priority: 0U,
    record: 0U,
  })
  if group_by_source {
    let mut start = 0
    for i, count in positions {
      positions[i] = start
      start += count
    }
  }
  fn fill(grouped : Bool) -> Unit {
    let mut next = 0
    fn place(item : DirectedOrder) -> Unit {
      if grouped {
        let source = (item.endpoints >> 32).to_int()
        order[positions[source]] = item
        positions[source] += 1
      } else {
        order[next] = item
        next += 1
      }
    }
    for index, edge in edges {
      let data = edge.data
      if data.weight == @base.invalid_edge_weight {
        continue
      }
      let weight = data.weight.value().max(1)
      data.weight = @base.to_alias(weight)
      place(
        directed_order(
          edge.source,
          edge.target,
          weight.reinterpret_as_uint(),
          data.forward,
          data.backward,
          index,
        ),
      )
      place(
        directed_order(
          edge.target,
          edge.source,
          weight.reinterpret_as_uint(),
          data.backward,
          data.forward,
          index,
        ),
      )
    }
  }
  if group_by_source {
    fill(true)
    let mut start = 0
    for end in positions {
      if end - start > 1 {
        order.mut_view(start~, end~).sort_by(compare_directed)
      }
      for i in (start + 1)..<end {
        if compare_directed(order[i - 1], order[i]) == 0 &&
          order[i].endpoints.to_uint() != (order[i].endpoints >> 32).to_uint() {
          group_by_source = false
          break
        }
      }
      if !group_by_source {
        break
      }
      start = end
    }
    if group_by_source {
      return order
    }
  }
  fill(false)
  order.sort_by(compare_directed)
  order
}

///|
pub fn load_edge_based_graph(path : String) -> DynamicEdgeBasedGraph raise {
  let (node_count, edges, checksum) = @model.read_edge_based_graph(path)
  let order = directed_edges_in_order(edges, node_count.reinterpret_as_int())
  let slots : Array[DynamicEdgeBasedGraphEdge] = Array(capacity=order.length())
  let mut begin = 0
  while begin < order.length() {
    let first = order[begin]
    let source = (first.endpoints >> 32).to_uint()
    let mut end = begin + 1
    let mut backward = if (first.record & 1U) != 0U { begin } else { -1 }
    while end < order.length() && order[end].endpoints == first.endpoints {
      if backward < 0 && (order[end].record & 1U) != 0U {
        backward = end
      }
      end += 1
    }
    if first.endpoints.to_uint() != source {
      let merge = backward > begin &&
        (first.priority & 0x7fffffffU) ==
        (order[backward].priority & 0x7fffffffU)
      first.append_to(slots, edges, merge)
      if backward > begin && !merge {
        order[backward].append_to(slots, edges, false)
      }
    }
    begin = end
  }
  {
    graph: @ds.DynamicGraph::from_edges(node_count, slots),
    connectivity_checksum: checksum,
  }
}
