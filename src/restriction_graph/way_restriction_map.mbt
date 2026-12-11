// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/way_restriction_map.hpp, src/extractor/way_restriction_map.cpp

///|
pub(all) struct ViaEdge {
  from : @base.NodeID
  to : @base.NodeID
}

///|
pub struct WayRestrictionMap {
  restriction_graph : RestrictionGraph
}

///|
pub fn WayRestrictionMap::new(
  restriction_graph : RestrictionGraph,
) -> WayRestrictionMap {
  { restriction_graph, }
}

///|
pub fn WayRestrictionMap::is_via_way_edge(
  self : WayRestrictionMap,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Bool {
  self.restriction_graph.via_edge_to_node.contains((from, to))
}

///|
pub fn WayRestrictionMap::number_of_duplicated_nodes(
  self : WayRestrictionMap,
) -> Int32 {
  self.restriction_graph.num_via_nodes
}

///|
pub fn WayRestrictionMap::duplicated_via_edges(
  self : WayRestrictionMap,
) -> Array[ViaEdge] {
  let result = Array::make(self.number_of_duplicated_nodes(), ViaEdge::{
    from: 0,
    to: 0,
  })
  for entry in self.restriction_graph.via_edge_to_node.iter() {
    let (from, to) = entry.0
    for id in entry.1 {
      result[id.to_int()] = { from, to, }
    }
  }
  result
}

///|
pub fn WayRestrictionMap::duplicated_node_ids(
  self : WayRestrictionMap,
  from : @base.NodeID,
  to : @base.NodeID,
) -> Array[@base.DuplicatedNodeID] {
  match self.restriction_graph.via_edge_to_node.get((from, to)) {
    Some(ids) => ids.copy()
    None => []
  }
}

///|
pub fn WayRestrictionMap::is_restricted(
  self : WayRestrictionMap,
  duplicated_node : @base.DuplicatedNodeID,
  to : @base.NodeID,
) -> Bool {
  // BOOST_ASSERT(duplicated_node < restriction_graph.num_via_nodes);
  self.restriction_graph
  .get_restrictions(duplicated_node)
  .iter()
  .any((restriction : @model.TurnRestriction) => {
    restriction.is_turn_restricted(to)
  })
}

///|
pub fn WayRestrictionMap::get_restrictions(
  self : WayRestrictionMap,
  duplicated_node : @base.DuplicatedNodeID,
  to : @base.NodeID,
) -> Array[@model.TurnRestriction] raise @base.Exception {
  // BOOST_ASSERT(duplicated_node < restriction_graph.num_via_nodes);
  let result = self.restriction_graph
    .get_restrictions(duplicated_node)
    .iter()
    .filter((restriction : @model.TurnRestriction) => {
      restriction.is_turn_restricted(to)
    })
    .to_array()
  if result.is_empty() {
    raise @base.exception(
      "Asking for the restriction of an unrestricted turn. Check with `IsRestricted` before calling GetRestriction",
    )
  }
  result
}

///|
pub fn WayRestrictionMap::remap_if_restriction_start(
  self : WayRestrictionMap,
  edge_based_node : @base.NodeID,
  node_based_from : @base.NodeID,
  node_based_via : @base.NodeID,
  node_based_to : @base.NodeID,
  number_of_edge_based_nodes : @base.NodeID,
) -> @base.NodeID {
  match
    self.restriction_graph.start_edge_to_node.get(
      (node_based_from, node_based_via),
    ) {
    Some(id) => {
      for edge in self.restriction_graph.get_edges(id) {
        if edge.node_based_to == node_based_to {
          return number_of_edge_based_nodes -
            self.number_of_duplicated_nodes().reinterpret_as_uint() +
            edge.target.to_int().reinterpret_as_uint()
        }
      }
      edge_based_node
    }
    None => edge_based_node
  }
}

///|
pub fn WayRestrictionMap::remap_if_restriction_via(
  self : WayRestrictionMap,
  edge_based_target_node : @base.NodeID,
  edge_based_via_node : @base.NodeID,
  node_based_to : @base.NodeID,
  number_of_edge_based_nodes : @base.NodeID,
) -> @base.NodeID {
  let duplicated_node_id = edge_based_via_node +
    self.number_of_duplicated_nodes().reinterpret_as_uint() -
    number_of_edge_based_nodes
  // BOOST_ASSERT(duplicated_node_id < restriction_graph.num_via_nodes);
  for edge in self.restriction_graph.get_edges(duplicated_node_id.to_uint64()) {
    if edge.node_based_to == node_based_to {
      return number_of_edge_based_nodes -
        self.number_of_duplicated_nodes().reinterpret_as_uint() +
        edge.target.to_int().reinterpret_as_uint()
    }
  }
  edge_based_target_node
}
