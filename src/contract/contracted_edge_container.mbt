// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contracted_edge_container.hpp

///|
pub(all) struct ContractedEdgeContainer {
  mut index : Int32
  mut flags : Array[Byte]
  mut edges : Array[@ch_data.QueryEdge]
}

///|
pub fn ContractedEdgeContainer::new() -> ContractedEdgeContainer {
  { index: 0, flags: [], edges: [], }
}

///|
fn compare_merge_edges(
  lhs : @ch_data.QueryEdge,
  rhs : @ch_data.QueryEdge,
) -> Int32 {
  if lhs.source != rhs.source {
    return lhs.source.compare(rhs.source)
  }
  if lhs.target != rhs.target {
    return lhs.target.compare(rhs.target)
  }
  if lhs.data.shortcut != rhs.data.shortcut {
    return lhs.data.shortcut.compare(rhs.data.shortcut)
  }
  if lhs.data.turn_id != rhs.data.turn_id {
    return lhs.data.turn_id.compare(rhs.data.turn_id)
  }
  if lhs.data.weight != rhs.data.weight {
    return lhs.data.weight.value().compare(rhs.data.weight.value())
  }
  if lhs.data.duration != rhs.data.duration {
    return lhs.data.duration.compare(rhs.data.duration)
  }
  if lhs.data.forward != rhs.data.forward {
    return lhs.data.forward.compare(rhs.data.forward)
  }
  lhs.data.backward.compare(rhs.data.backward)
}

///|
fn edges_merge_equal(
  lhs : @ch_data.QueryEdge,
  rhs : @ch_data.QueryEdge,
) -> Bool {
  compare_merge_edges(lhs, rhs) == 0
}

///|
pub fn ContractedEdgeContainer::insert(
  self : ContractedEdgeContainer,
  new_edges : Array[@ch_data.QueryEdge],
) -> Unit {
  self.edges = new_edges
  self.flags = Array::make(new_edges.length(), 255)
}

///|
pub fn ContractedEdgeContainer::filter(
  self : ContractedEdgeContainer,
  filter : Array[Bool],
  filter_index : Int32,
) -> Unit {
  let flag = (1U << filter_index).to_byte()
  for edge_index in 0..<self.edges.length() {
    let edge = self.edges[edge_index]
    let allowed = filter[edge.source.to_int()] && filter[edge.target.to_int()]
    self.flags[edge_index] = if allowed {
      self.flags[edge_index] | flag
    } else {
      let current = self.flags[edge_index].to_uint()
      let mask = flag.to_uint()
      if (current & mask) != 0 {
        (current - mask).to_byte()
      } else {
        self.flags[edge_index]
      }
    }
  }
}

///|
pub fn ContractedEdgeContainer::merge(
  self : ContractedEdgeContainer,
  new_edges : Array[@ch_data.QueryEdge],
) -> Unit {
  let flag = (1U << self.index).to_byte()
  self.index += 1

  let old_edges = self.edges
  let old_flags = self.flags
  // Store the first comparison field alongside the index so most comparisons
  // can avoid dereferencing edges. Keep the same input sequence and comparator
  // signs for the unstable sort, including equal keys with different distance.
  let order = Array::makei(old_edges.length(), index => {
    merge_order_entry(old_edges[index].source, index)
  })
  let mut old_index = 0
  for incoming, edge in new_edges {
    let mut matched = false
    while old_index < old_edges.length() {
      let comparison = compare_merge_edges(old_edges[old_index], edge)
      if comparison >= 0 {
        if comparison == 0 {
          old_flags[old_index] = old_flags[old_index] | flag
          matched = true
        }
        break
      }
      old_index += 1
    }
    if !matched {
      order.push(merge_order_entry(edge.source, incoming.lnot()))
    }
  }
  let edge_at = (entry : UInt64) => {
    let index = entry.to_uint().reinterpret_as_int()
    if index >= 0 {
      old_edges[index]
    } else {
      new_edges[index.lnot()]
    }
  }
  order.sort_by((lhs, rhs) => {
    let source_order = (lhs >> 32).compare(rhs >> 32)
    if source_order == 0 {
      compare_merge_edges(edge_at(lhs), edge_at(rhs))
    } else {
      source_order
    }
  })
  self.edges = order.map(edge_at)
  self.flags = order.map(entry => {
    let index = entry.to_uint().reinterpret_as_int()
    if index >= 0 {
      old_flags[index]
    } else {
      flag
    }
  })
}

///|
fn merge_order_entry(source : UInt32, index : Int32) -> UInt64 {
  (source.to_uint64() << 32) | index.reinterpret_as_uint().to_uint64()
}

///|
pub fn ContractedEdgeContainer::make_edge_filters(
  self : ContractedEdgeContainer,
) -> Array[Array[Bool]] {
  let filters : Array[Array[Bool]] = []
  for flag_index in 0..<self.index {
    let mask = (1U << flag_index).to_byte()
    let filter : Array[Bool] = []
    for flag in self.flags {
      filter.push((flag & mask) != 0)
    }
    filters.push(filter)
  }
  filters
}
