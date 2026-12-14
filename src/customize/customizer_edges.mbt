// MoonRoute infrastructure, no OSRM source.

///|
#valtype
priv struct EdgeOrder {
  endpoints : UInt64
  direction_weight : UInt64
  input_index : Int32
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
) -> Array[@mld_data.DynamicEdgeBasedGraphEdge] {
  let order = FixedArray::makei(edges.length(), index => {
    let edge = edges[index]
    let endpoints = (edge.source.to_uint64() << 32) | edge.target.to_uint64()
    // Forward edges precede other edges. Flipping the sign bit orders signed
    // weights correctly when comparing the resulting unsigned keys.
    let direction = if edge.data.forward { 0UL } else { 1UL << 32 }
    let weight = edge.data.weight.value().reinterpret_as_uint() ^ 0x80000000U
    EdgeOrder::{
      endpoints,
      direction_weight: direction | weight.to_uint64(),
      input_index: index,
    }
  })
  // Use the same in-place sort and equal keys as the graph reader so ties
  // select the same turn IDs, durations, and distances.
  order.sort()

  let output : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  for begin = 0; begin < order.length(); {
    let first = edges[order[begin].input_index]
    let endpoints = order[begin].endpoints
    let mut end = begin + 1
    let mut backward = if first.data.backward { begin } else { -1 }
    while end < order.length() && order[end].endpoints == endpoints {
      if backward < 0 && edges[order[end].input_index].data.backward {
        backward = end
      }
      end += 1
    }
    if first.source != first.target {
      let data = if backward > begin &&
        first.data.weight == edges[order[backward].input_index].data.weight {
        { ..first.data, backward: true, }
      } else {
        first.data
      }
      output.push({
        source: first.source,
        target: first.target,
        data: @mld_data.EdgeBasedGraphEdgeData::from_base(data),
      })
      if backward > begin && !data.backward {
        output.push({
          source: first.source,
          target: first.target,
          data: @mld_data.EdgeBasedGraphEdgeData::from_base(
            edges[order[backward].input_index].data,
          ),
        })
      }
    }
    continue end
  }
  output
}
