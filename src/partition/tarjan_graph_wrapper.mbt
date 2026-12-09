// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/tarjan_graph_wrapper.hpp, src/partitioner/tarjan_graph_wrapper.cpp

///|
pub struct TarjanGraphWrapper {
  bisection_graph : BisectionGraph
}

///|
/// A half-open range of edge IDs.
pub struct EdgeIDRange {
  priv first : @base.EdgeID
  priv last : @base.EdgeID
}

///|
#derive(Eq)
pub struct EdgeIDIterator {
  priv position : @base.EdgeID
}

///|
pub fn TarjanGraphWrapper::new(graph : BisectionGraph) -> TarjanGraphWrapper {
  { bisection_graph: graph, }
}

///|
pub fn TarjanGraphWrapper::get_number_of_nodes(
  self : TarjanGraphWrapper,
) -> Int32 {
  self.bisection_graph.number_of_nodes()
}

///|
pub fn TarjanGraphWrapper::get_adjacent_edge_range(
  self : TarjanGraphWrapper,
  nid : @base.NodeID,
) -> EdgeIDRange {
  {
    first: self.bisection_graph.begin_edge_id(nid),
    last: self.bisection_graph.end_edge_id(nid),
  }
}

///|
pub fn TarjanGraphWrapper::get_target(
  self : TarjanGraphWrapper,
  eid : @base.EdgeID,
) -> @base.NodeID {
  self.bisection_graph.edge(eid).value.target
}

///|
pub fn EdgeIDRange::begin(self : EdgeIDRange) -> EdgeIDIterator {
  { position: self.first, }
}

///|
pub fn EdgeIDRange::end(self : EdgeIDRange) -> EdgeIDIterator {
  { position: self.last, }
}

///|
pub fn EdgeIDIterator::value(self : EdgeIDIterator) -> @base.EdgeID {
  self.position
}

///|
pub fn EdgeIDIterator::next(self : EdgeIDIterator) -> EdgeIDIterator {
  self.advance(1)
}

///|
pub fn EdgeIDIterator::previous(self : EdgeIDIterator) -> EdgeIDIterator {
  self.advance(-1)
}

///|
pub fn EdgeIDIterator::advance(
  self : EdgeIDIterator,
  offset : Int32,
) -> EdgeIDIterator {
  { position: self.position + offset.reinterpret_as_uint(), }
}

///|
pub fn EdgeIDIterator::distance(
  self : EdgeIDIterator,
  other : EdgeIDIterator,
) -> Int32 {
  (self.position - other.position).reinterpret_as_int()
}

///|
pub fn EdgeIDRange::front(self : EdgeIDRange) -> @base.EdgeID {
  self.first
}

///|
pub fn EdgeIDRange::back(self : EdgeIDRange) -> @base.EdgeID {
  self.last - 1U
}

///|
pub fn EdgeIDRange::size(self : EdgeIDRange) -> Int32 {
  (self.last - self.first).reinterpret_as_int()
}

///|
pub fn EdgeIDRange::iter(self : EdgeIDRange) -> Iter[@base.EdgeID] {
  let mut next = self.first
  Iter(
    () => {
      if next < self.last {
        let edge_id = next
        next += 1U
        Some(edge_id)
      } else {
        None
      }
    },
    size_hint=self.size(),
  )
}

///|
pub fn EdgeIDRange::to_array(self : EdgeIDRange) -> Array[@base.EdgeID] {
  self.iter().to_array()
}
