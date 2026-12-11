// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/filtered_graph.hpp

///|
pub type Graph[Data] = StaticGraph[Data]

///|
/// Range type corresponding to FilteredGraphImpl::EdgeRange.
pub type FilteredEdgeRange = @base.FilteredRange

///|
pub struct FilteredGraphImpl[Data] {
  graph : Graph[Data]
  edge_filter : Array[Bool]
}

///|
pub fn[Data] FilteredGraphImpl::default() -> FilteredGraphImpl[Data] {
  { graph: StaticGraph::empty(), edge_filter: [], }
}

///|
pub fn[Data] FilteredGraphImpl::new(
  graph : Graph[Data],
  edge_filter : Array[Bool],
) -> FilteredGraphImpl[Data] {
  @base.assertion(
    edge_filter.length() == 0 ||
    edge_filter.length() == graph.get_number_of_edges(),
    "edge filter size must match graph edge count",
  )
  { graph, edge_filter: edge_filter.copy(), }
}

///|
pub fn[Data] FilteredGraphImpl::with_predicate(
  graph : Graph[Data],
  filter : (EdgeIterator) -> Bool,
) -> FilteredGraphImpl[Data] {
  let edge_filter = Array::makei(graph.get_number_of_edges(), index => {
    filter(index.reinterpret_as_uint())
  })
  { graph, edge_filter, }
}

///|
pub fn[Data] FilteredGraphImpl::get_number_of_nodes(
  self : FilteredGraphImpl[Data],
) -> Int32 {
  self.graph.get_number_of_nodes()
}

///|
pub fn[Data] FilteredGraphImpl::get_number_of_edges(
  self : FilteredGraphImpl[Data],
) -> Int32 {
  self.graph.get_number_of_edges()
}

///|
pub fn[Data] FilteredGraphImpl::get_out_degree(
  self : FilteredGraphImpl[Data],
  node : NodeIterator,
) -> Int32 {
  let mut degree = 0
  for edge in self.graph.get_adjacent_edge_range(node).to_array() {
    if self.edge_filter_is_enabled(edge.reinterpret_as_uint()) {
      degree += 1
    }
  }
  degree
}

///|
pub fn[Data] FilteredGraphImpl::get_target(
  self : FilteredGraphImpl[Data],
  edge : EdgeIterator,
) -> NodeIterator {
  @base.assertion(
    self.edge_filter_is_enabled(edge),
    "cannot access a filtered edge",
  )
  self.graph.get_target(edge)
}

///|
pub fn[Data] FilteredGraphImpl::get_edge_data(
  self : FilteredGraphImpl[Data],
  edge : EdgeIterator,
) -> Data {
  @base.assertion(
    self.edge_filter_is_enabled(edge),
    "cannot access a filtered edge",
  )
  self.graph.get_edge_data(edge)
}

///|
pub fn[Data] FilteredGraphImpl::get_adjacent_edge_range(
  self : FilteredGraphImpl[Data],
  node : NodeIterator,
) -> FilteredEdgeRange {
  @base.filtered_irange(
    self.graph.begin_edges(node).reinterpret_as_int(),
    self.graph.end_edges(node).reinterpret_as_int(),
    edge => self.edge_filter_is_enabled(edge.reinterpret_as_uint()),
  )
}

///|
pub fn[Data] FilteredGraphImpl::find_edge(
  self : FilteredGraphImpl[Data],
  from : NodeIterator,
  to : NodeIterator,
) -> EdgeIterator {
  let range = self.get_adjacent_edge_range(from)
  for edge in range.collect() {
    let edge_id = edge.reinterpret_as_uint()
    if self.get_target(edge_id) == to {
      return edge_id
    }
  }
  @base.SPECIAL_EDGEID
}

///|
pub fn[Data : StaticGraphWeight] FilteredGraphImpl::find_smallest_edge(
  self : FilteredGraphImpl[Data],
  from : NodeIterator,
  to : NodeIterator,
  filter : (Data) -> Bool raise?,
) -> EdgeIterator raise? {
  let mut smallest_edge = @base.SPECIAL_EDGEID
  let mut smallest_weight = @base.invalid_edge_weight
  for edge in self.get_adjacent_edge_range(from).collect() {
    let edge_id = edge.reinterpret_as_uint()
    let target = self.get_target(edge_id)
    if target == to {
      let data = self.get_edge_data(edge_id)
      let weight = StaticGraphWeight::weight(data)
      if weight < smallest_weight && filter(data) {
        smallest_edge = edge_id
        smallest_weight = weight
      }
    }
  }
  smallest_edge
}

///|
pub fn[Data] FilteredGraphImpl::find_edge_in_either_direction(
  self : FilteredGraphImpl[Data],
  from : NodeIterator,
  to : NodeIterator,
) -> EdgeIterator {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    edge
  } else {
    self.find_edge(to, from)
  }
}

///|
pub fn[Data] FilteredGraphImpl::find_edge_indicate_if_reverse(
  self : FilteredGraphImpl[Data],
  from : NodeIterator,
  to : NodeIterator,
  reverse~ : Bool = false,
) -> (EdgeIterator, Bool) {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    (edge, reverse)
  } else {
    let reverse_edge = self.find_edge(to, from)
    if reverse_edge != @base.SPECIAL_EDGEID {
      (reverse_edge, true)
    } else {
      (reverse_edge, reverse)
    }
  }
}

///|
pub fn[Data] FilteredGraphImpl::renumber(
  self : FilteredGraphImpl[Data],
  old_to_new_node : ArrayView[NodeIterator],
) -> Unit {
  self.graph.renumber(old_to_new_node)
}

///|
fn[Data] FilteredGraphImpl::edge_filter_is_enabled(
  self : FilteredGraphImpl[Data],
  edge : EdgeIterator,
) -> Bool {
  self.edge_filter.length() == 0 || self.edge_filter[edge.reinterpret_as_int()]
}

///|
pub type FilteredGraphContainer[Data] = FilteredGraphImpl[Data]

///|
pub type FilteredGraphView[Data] = FilteredGraphImpl[Data]
