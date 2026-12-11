// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/turn_path_filter.hpp, src/extractor/turn_path_filter.cpp

///|
pub(open) trait TurnRelation {
  fn turn_path(Self) -> @model.TurnPath
  fn set_turn_path(Self, @model.TurnPath) -> Unit
  fn name() -> String
}

///|
pub impl TurnRelation for @model.TurnRestriction with fn turn_path(self) {
  self.turn_path
}

///|
pub impl TurnRelation for @model.TurnRestriction with fn set_turn_path(
  self,
  path,
) {
  self.turn_path = path
}

///|
pub impl TurnRelation for @model.TurnRestriction with fn name() {
  "turn restriction"
}

///|
pub impl TurnRelation for @model.UnresolvedManeuverOverride with fn turn_path(
  self,
) {
  self.turn_path
}

///|
pub impl TurnRelation for @model.UnresolvedManeuverOverride with fn set_turn_path(
  self,
  path,
) {
  self.turn_path = path
}

///|
pub impl TurnRelation for @model.UnresolvedManeuverOverride with fn name() {
  "maneuver override"
}

///|
fn is_valid_edge(
  graph : @model.NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  let edge = @model.find_edge(graph, from, to)
  if edge == @base.SPECIAL_EDGEID {
    false
  } else {
    !@model.get_edge_data(graph, edge).reversed
  }
}

///|
fn is_valid_node_path(
  graph : @model.NodeBasedDynamicGraph,
  path : @model.ViaNodePath,
) -> Bool {
  is_valid_edge(graph, path.from, path.via) &&
  is_valid_edge(graph, path.via, path.to)
}

///|
fn is_valid_way_path(
  graph : @model.NodeBasedDynamicGraph,
  path : @model.ViaWayPath,
) -> Bool {
  if !path.valid() {
    return false
  }
  if !is_valid_edge(graph, path.from, path.via[0]) {
    return false
  }
  for index in 1..<path.via.length() {
    if !is_valid_edge(graph, path.via[index - 1], path.via[index]) {
      return false
    }
  }
  is_valid_edge(graph, path.via[path.via.length() - 1], path.to)
}

///|
fn[T : TurnRelation] is_invalid_turn_relation(
  graph : @model.NodeBasedDynamicGraph,
  relation : T,
) -> Bool {
  match relation.turn_path() {
    NodePath(path) => !is_valid_node_path(graph, path)
    WayPath(path) => !is_valid_way_path(graph, path)
  }
}

///|
pub fn[T : TurnRelation] remove_invalid_turn_paths(
  turn_relations : Array[T],
  graph : @model.NodeBasedDynamicGraph,
) -> Array[T] {
  let valid_relations : Array[T] = []
  for relation in turn_relations {
    if !is_invalid_turn_relation(graph, relation) {
      valid_relations.push(relation)
    }
  }
  valid_relations
}
