// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_restriction_map.hpp

///|
pub(open) trait RestrictionIndexFilter {
  fn default() -> Self
  fn matches(Self, @model.TurnRestriction) -> Bool
}

///|
pub struct NodeRestrictionMap[Filter] {
  restriction_graph : RestrictionGraph
  index_filter : Filter
}

///|
pub fn[Filter : RestrictionIndexFilter] NodeRestrictionMap::new(
  restriction_graph : RestrictionGraph,
) -> NodeRestrictionMap[Filter] {
  { restriction_graph, index_filter: Filter::default(), }
}

///|
pub fn[Filter : RestrictionIndexFilter] NodeRestrictionMap::restrictions(
  self : NodeRestrictionMap[Filter],
  from : @base.NodeID,
  via : @base.NodeID,
) -> Iter[@model.TurnRestriction] {
  match self.restriction_graph.start_edge_to_node.get((from, via)) {
    Some(id) =>
      self.restriction_graph
      .get_restrictions(id)
      .iter()
      .filter(restriction => Filter::matches(self.index_filter, restriction))
    None => Iter::empty()
  }
}

///|
pub fn[Filter : RestrictionIndexFilter] NodeRestrictionMap::restrictions_to(
  self : NodeRestrictionMap[Filter],
  from : @base.NodeID,
  via : @base.NodeID,
  to : @base.NodeID,
) -> Iter[@model.TurnRestriction] {
  match self.restriction_graph.start_edge_to_node.get((from, via)) {
    Some(id) =>
      self.restriction_graph
      .get_restrictions(id)
      .iter()
      .filter(restriction => {
        Filter::matches(self.index_filter, restriction) &&
        restriction.is_turn_restricted(to)
      })
    None => Iter::empty()
  }
}

///|
pub(all) enum ConditionalOnly {
  ConditionalOnly
}

///|
pub impl RestrictionIndexFilter for ConditionalOnly with fn default() {
  ConditionalOnly::ConditionalOnly
}

///|
pub impl RestrictionIndexFilter for ConditionalOnly with fn matches(
  _,
  restriction,
) {
  !restriction.is_unconditional()
}

///|
pub(all) enum UnconditionalOnly {
  UnconditionalOnly
}

///|
pub impl RestrictionIndexFilter for UnconditionalOnly with fn default() {
  UnconditionalOnly::UnconditionalOnly
}

///|
pub impl RestrictionIndexFilter for UnconditionalOnly with fn matches(
  _,
  restriction,
) {
  restriction.is_unconditional()
}

///|
pub type RestrictionMap = NodeRestrictionMap[UnconditionalOnly]

///|
pub fn new_restriction_map(
  restriction_graph : RestrictionGraph,
) -> RestrictionMap {
  NodeRestrictionMap::new(restriction_graph)
}

///|
pub type ConditionalRestrictionMap = NodeRestrictionMap[ConditionalOnly]

///|
pub fn new_conditional_restriction_map(
  restriction_graph : RestrictionGraph,
) -> ConditionalRestrictionMap {
  NodeRestrictionMap::new(restriction_graph)
}
