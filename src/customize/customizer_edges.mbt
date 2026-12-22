// MoonRoute infrastructure, no OSRM source.

///|
#valtype
priv struct EdgeOrder {
  endpoints : UInt64
  direction_weight : UInt64
  input_index : Int32
  backward : Bool
}

///|
impl Compare for EdgeOrder with fn compare(self, other) {
  if self.endpoints != other.endpoints {
    self.endpoints.compare(other.endpoints)
  } else {
    self.direction_weight.compare(other.direction_weight)
  }
}

///|
impl Eq for EdgeOrder with fn equal(self, other) {
  self.endpoints == other.endpoints &&
  self.direction_weight == other.direction_weight
}

///|
fn prepare_customizer_edges(
  edges : ArrayView[@model.EdgeBasedEdge],
  split~ : Bool = false,
  node_count~ : UInt32? = None,
) -> Array[@mld_data.DynamicEdgeBasedGraphEdge] {
  let order = if split {
    match try_bucketed_split_order(edges, node_count) {
      Some(order) => order
      None => make_global_edge_order(edges, true)
    }
  } else {
    make_global_edge_order(edges, false)
  }

  let output : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  for begin = 0; begin < order.length(); {
    let first = order[begin]
    let endpoints = first.endpoints
    let mut end = begin + 1
    let mut backward = if first.backward { begin } else { -1 }
    while end < order.length() && order[end].endpoints == endpoints {
      if backward < 0 && order[end].backward {
        backward = end
      }
      end += 1
    }
    let source = (endpoints >> 32).to_uint()
    let target = endpoints.to_uint()
    if source != target {
      let merge = backward > begin &&
        first.direction_weight.to_uint() ==
        order[backward].direction_weight.to_uint()
      let data = first.edge_data(edges, merge)
      output.push({
        source,
        target,
        data: @mld_data.EdgeBasedGraphEdgeData::from_base(data),
      })
      if backward > begin && !data.backward {
        output.push({
          source,
          target,
          data: @mld_data.EdgeBasedGraphEdgeData::from_base(
            order[backward].edge_data(edges, false),
          ),
        })
      }
    }
    continue end
  }
  output
}

///|
fn make_global_edge_order(
  edges : ArrayView[@model.EdgeBasedEdge],
  split : Bool,
) -> FixedArray[EdgeOrder] {
  let mut count = if split { 0 } else { edges.length() }
  if split {
    for edge in edges {
      if edge.data.weight != @base.invalid_edge_weight {
        guard count <= 0x7ffffffd else {
          abort("directed edge count out of bounds")
        }
        count += 2
      }
    }
  }
  let order = if split {
    let mut index = -1
    FixedArray::makei(count, position => {
      let reversed = position % 2 != 0
      if !reversed {
        index += 1
        while edges[index].data.weight == @base.invalid_edge_weight {
          index += 1
        }
      }
      let edge = edges[index]
      let weight = edge.data.weight.value().max(1)
      if reversed {
        edge_order(
          edge.target,
          edge.source,
          weight,
          edge.data.backward,
          edge.data.forward,
          -index - 1,
        )
      } else {
        edge_order(
          edge.source,
          edge.target,
          weight,
          edge.data.forward,
          edge.data.backward,
          index,
        )
      }
    })
  } else {
    FixedArray::makei(edges.length(), index => {
      let edge = edges[index]
      edge_order(
        edge.source,
        edge.target,
        edge.data.weight.value(),
        edge.data.forward,
        edge.data.backward,
        index,
      )
    })
  }
  // Keep the original in-place sort as the fallback for all ambiguous ties.
  order.sort()
  order
}

///|
/// Build split records directly into source buckets. Returning None requests
/// the original global sort because the node range is unsafe or a non-loop
/// equal key could select a different payload.
fn try_bucketed_split_order(
  edges : ArrayView[@model.EdgeBasedEdge],
  node_count : UInt32?,
) -> FixedArray[EdgeOrder]? {
  let mut valid = 0
  let mut max_endpoint = 0U
  for edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    guard valid < 0x3fffffff else { return None }
    valid += 1
    max_endpoint = max_endpoint.max(edge.source).max(edge.target)
  }
  if valid == 0 {
    return Some(FixedArray::make(0, edge_order(0U, 0U, 0, false, false, 0)))
  }
  let directed_count = valid * 2
  guard directed_count > 0 && directed_count <= 0x7ffffffe else { return None }
  let bucket_count = match node_count {
    Some(count) => {
      guard count > 0U && count <= 0x3fffffffU else { return None }
      guard max_endpoint < count else { return None }
      count.reinterpret_as_int()
    }
    None => {
      guard max_endpoint < 0x3fffffffU else { return None }
      max_endpoint.reinterpret_as_int() + 1
    }
  }
  // Avoid allocating a huge sparse prefix table for hand-written inputs.
  let max_reasonable = if valid > 0x0fffffff {
    0x3fffffff
  } else {
    valid * 8 + 1
  }
  guard bucket_count <= max_reasonable else { return None }
  let counts = FixedArray::make(bucket_count, 0)
  for edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    counts[edge.source.reinterpret_as_int()] += 1
    counts[edge.target.reinterpret_as_int()] += 1
  }
  let offsets = FixedArray::make(bucket_count + 1, 0)
  for source in 0..<bucket_count {
    let next = offsets[source] + counts[source]
    guard next >= offsets[source] else { return None }
    offsets[source + 1] = next
  }
  guard offsets[bucket_count] == directed_count else { return None }
  let next = FixedArray::makei(bucket_count, source => offsets[source])
  let order = FixedArray::make(
    directed_count,
    edge_order(0U, 0U, 0, false, false, 0),
  )
  for index, edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    let weight = edge.data.weight.value().max(1)
    let forward = edge_order(
      edge.source,
      edge.target,
      weight,
      edge.data.forward,
      edge.data.backward,
      index,
    )
    let reverse = edge_order(
      edge.target,
      edge.source,
      weight,
      edge.data.backward,
      edge.data.forward,
      -index - 1,
    )
    let source = forward.endpoints >> 32
    let reverse_source = reverse.endpoints >> 32
    let source_index = source.to_uint().reinterpret_as_int()
    let reverse_source_index = reverse_source.to_uint().reinterpret_as_int()
    order[next[source_index]] = forward
    next[source_index] += 1
    order[next[reverse_source_index]] = reverse
    next[reverse_source_index] += 1
  }
  let mut source = 0
  while source < bucket_count {
    let begin = offsets[source]
    let end = offsets[source + 1]
    if end - begin > 1 {
      order.mut_view(start=begin, end~).sort()
      for index in (begin + 1)..<end {
        if order[index - 1] == order[index] &&
          order[index].endpoints.to_uint() !=
          (order[index].endpoints >> 32).to_uint() {
          return None
        }
      }
    }
    source += 1
  }
  Some(order)
}

///|
fn edge_order(
  source : UInt32,
  target : UInt32,
  weight : Int32,
  forward : Bool,
  backward : Bool,
  input_index : Int32,
) -> EdgeOrder {
  // Forward edges precede other edges. The flipped sign bit orders signed weights.
  let direction = if forward { 0UL } else { 1UL << 32 }
  let weight = weight.reinterpret_as_uint() ^ 0x80000000U
  {
    endpoints: (source.to_uint64() << 32) | target.to_uint64(),
    direction_weight: direction | weight.to_uint64(),
    input_index,
    backward,
  }
}

///|
fn EdgeOrder::edge_data(
  self : EdgeOrder,
  edges : ArrayView[@model.EdgeBasedEdge],
  merge_backward : Bool,
) -> @model.EdgeData {
  let index = if self.input_index < 0 {
    -1 - self.input_index
  } else {
    self.input_index
  }
  let data = edges[index].data
  let weight = (self.direction_weight.to_uint() ^ 0x80000000U).reinterpret_as_int()
  let forward = self.direction_weight >> 32 == 0UL
  let backward = self.backward || merge_backward
  if weight == data.weight.value() &&
    forward == data.forward &&
    backward == data.backward {
    @model.EdgeData::with_values(
      data.turn_id,
      data.weight,
      data.distance,
      data.duration,
      data.forward,
      data.backward,
    )
  } else {
    { ..data, weight: @base.to_alias(weight), forward, backward, }
  }
}

///|
fn build_customization_graph(
  partition : @mld_data.MultiLevelPartition,
  node_count : UInt32,
  edges : ArrayView[@mld_data.DynamicEdgeBasedGraphEdge],
) -> @mld_data.MultiLevelEdgeBasedGraph {
  let mut max_border = 0U
  let source_levels = FixedArray::makei(edges.length(), index => {
    let edge = edges[index]
    let level = partition.get_highest_different_level(edge.source, edge.target)
    if level != 0 {
      max_border = max_border.max(edge.source.max(edge.target))
    }
    (edge.source.to_uint64() << 8) | level.to_uint64()
  })
  let targets = FixedArray::makei(edges.length(), index => edges[index].target)
  let order = Array::makei(edges.length(), index => index)
  // Keep the comparator and permutation sort used by the graph constructor,
  // including equal keys for opposite directions between the same endpoints.
  order
  .mut_view()
  .sort_by((left, right) => {
    let left_key = source_levels[left]
    let right_key = source_levels[right]
    if left_key == right_key {
      targets[left].compare(targets[right])
    } else {
      left_key.compare(right_key)
    }
  })
  let levels = partition.get_number_of_levels().to_int()
  let border_count = max_border.reinterpret_as_int() + 1
  let offsets = Array::make(levels * border_count + 1, b'\x00')
  let nodes : Array[@ds.NodeArrayEntry] = Array(
    capacity=node_count.reinterpret_as_int() + 1,
  )
  let entries : Array[@ds.EdgeArrayEntry[@mld_data.EdgeBasedGraphEdgeData]] = Array(
    capacity=edges.length(),
  )
  let mut next = 0
  for node in 0..<node_count.reinterpret_as_int() {
    let begin = next
    nodes.push({ first_edge: begin.reinterpret_as_uint(), })
    let mut level = 0
    while next < order.length() {
      let index = order[next]
      let key = source_levels[index]
      if key >> 8 != node.to_uint64() {
        break
      }
      if node < border_count {
        let edge_level = key.to_uint().to_byte().to_int()
        while level <= edge_level {
          offsets[node * levels + level] = (next - begin).to_byte()
          level += 1
        }
      }
      entries.push(@ds.edge_to_entry(edges[index]))
      next += 1
    }
    if node < border_count {
      while level < levels {
        offsets[node * levels + level] = (next - begin).to_byte()
        level += 1
      }
    }
  }
  nodes.push({ first_edge: next.reinterpret_as_uint(), })
  @base.assertion(
    next == edges.length(),
    "edges must be grouped by source node",
  )
  offsets[levels * border_count] = levels.to_byte()
  @mld_data.MultiLevelGraph::from_arrays(nodes, entries, offsets)
}
