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
) -> Array[@mld_data.DynamicEdgeBasedGraphEdge] {
  let order = if split {
    let mut count = 0
    for edge in edges {
      if edge.data.weight != @base.invalid_edge_weight {
        count += 2
      }
    }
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
  // Use the same in-place sort and equal keys as the graph reader so ties
  // select the same turn IDs, durations, and distances.
  order.sort()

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
    data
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
