// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/concepts.hpp

///|
/// Marks an algorithm supported by the engine.
pub trait IsRoutingAlgorithm {}

///|
pub impl IsRoutingAlgorithm for Algorithm

///|
pub(open) trait RoutingAlgorithm: IsRoutingAlgorithm {
  fn name(Self) -> String
  fn identifier(Self) -> String
  fn has_alternative_path_search(Self) -> Bool
  fn has_shortest_path_search(Self) -> Bool
  fn has_direct_shortest_path_search(Self) -> Bool
  fn has_map_matching(Self) -> Bool
  fn has_many_to_many_search(Self) -> Bool
  fn supports_distance_annotation_type(Self) -> Bool
  fn has_get_tile_turns(Self) -> Bool
  fn has_exclude_flags(Self) -> Bool
}

///|
pub impl RoutingAlgorithm for Algorithm with fn name(self) {
  name(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn identifier(self) {
  identifier(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_alternative_path_search(
  self,
) {
  has_alternative_path_search(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_shortest_path_search(self) {
  has_shortest_path_search(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_direct_shortest_path_search(
  self,
) {
  has_direct_shortest_path_search(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_map_matching(self) {
  has_map_matching(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_many_to_many_search(self) {
  has_many_to_many_search(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn supports_distance_annotation_type(
  self,
) {
  supports_distance_annotation_type(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_get_tile_turns(self) {
  has_get_tile_turns(self)
}

///|
pub impl RoutingAlgorithm for Algorithm with fn has_exclude_flags(self) {
  has_exclude_flags(self)
}
