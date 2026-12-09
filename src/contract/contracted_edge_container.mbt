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
fn edge_precedes(lhs : @ch_data.QueryEdge, rhs : @ch_data.QueryEdge) -> Bool {
  if lhs.source != rhs.source {
    return lhs.source < rhs.source
  }
  if lhs.target != rhs.target {
    return lhs.target < rhs.target
  }
  if lhs.data.shortcut != rhs.data.shortcut {
    return lhs.data.shortcut < rhs.data.shortcut
  }
  if lhs.data.turn_id != rhs.data.turn_id {
    return lhs.data.turn_id < rhs.data.turn_id
  }
  if lhs.data.weight != rhs.data.weight {
    return lhs.data.weight < rhs.data.weight
  }
  if lhs.data.duration != rhs.data.duration {
    return lhs.data.duration < rhs.data.duration
  }
  if lhs.data.forward != rhs.data.forward {
    return lhs.data.forward < rhs.data.forward
  }
  lhs.data.backward < rhs.data.backward
}

///|
fn edges_merge_equal(
  lhs : @ch_data.QueryEdge,
  rhs : @ch_data.QueryEdge,
) -> Bool {
  !edge_precedes(lhs, rhs) && !edge_precedes(rhs, lhs)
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

  let kept_edges : Array[@ch_data.QueryEdge] = []
  let mut old_index = 0
  for edge in new_edges {
    while old_index < self.edges.length() &&
          edge_precedes(self.edges[old_index], edge) {
      old_index += 1
    }
    if old_index < self.edges.length() &&
      edges_merge_equal(edge, self.edges[old_index]) {
      self.flags[old_index] = self.flags[old_index] | flag
    } else {
      kept_edges.push(edge)
    }
  }

  let ordered : Array[(@ch_data.QueryEdge, Byte)] = []
  for edge_index in 0..<self.edges.length() {
    ordered.push((self.edges[edge_index], self.flags[edge_index]))
  }
  for edge in kept_edges {
    ordered.push((edge, flag))
  }
  ordered.sort_by((lhs, rhs) => {
    if edge_precedes(lhs.0, rhs.0) {
      -1
    } else if edge_precedes(rhs.0, lhs.0) {
      1
    } else {
      0
    }
  })
  self.edges = []
  self.flags = []
  for (edge, edge_flags) in ordered {
    self.edges.push(edge)
    self.flags.push(edge_flags)
  }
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
