// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/graph_traits.hpp

///|
pub(open) trait HasDataMember {
  fn data(Self) -> Unit
}

///|
pub(open) trait HasTargetMember {
  fn target(Self) -> Unit
}

///|
pub(open) trait HasDataAndTargetMember: HasDataMember + HasTargetMember {}

///|
pub(open) trait HasFirstEdgeMember {
  fn first_edge(Self) -> Unit
}
