// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/algorithm_datafacade.hpp

///|
pub(all) struct CH {}

///|
pub(all) struct MLD {}

///|
pub using @ch_data {type EdgeData as CHEdgeData}

///|
pub using @ds {
  type FilteredEdgeRange as CHEdgeRange,
  type EdgeRange as MLDEdgeRange,
}

///|
pub using @mld_data {type EdgeBasedGraphEdgeData as MLDEdgeData}

///|
/// Scalar fields used by CH search and path unpacking.
#valtype
pub(all) struct CHEdgeValue {
  turn_id : UInt32
  shortcut : Bool
  weight : Int32
  duration : Int32
  forward : UInt32
  backward : UInt32
  distance : Float
}

///|
#valtype
pub(all) struct CHRoutingEdgeValue {
  edge : UInt32
  target : UInt32
  weight : Int32
  forward : UInt32
  backward : UInt32
}

///|
#valtype
pub struct CHEdgeSpan {
  first : Int32
  last : Int32
  priv bits : Bytes
  priv predicate : ((Int32) -> Bool)?
}

///|
pub fn CHEdgeSpan::accepts(self : Self, edge : Int32) -> Bool {
  match self.predicate {
    Some(accepts) => accepts(edge)
    None =>
      self.bits.is_empty() ||
      (self.bits[edge / 8].to_int() & (1 << (edge % 8))) != 0
  }
}

///|
pub(open) trait AlgorithmDataFacade {
  fn get_number_of_nodes(Self) -> UInt32
  fn get_number_of_edges(Self) -> UInt32
  fn get_out_degree(Self, edge_based_node_id : @base.NodeID) -> UInt32
  fn get_target(Self, edge_based_edge_id : @base.EdgeID) -> @base.NodeID
}

///|
pub(open) trait CHAlgorithmDataFacade: AlgorithmDataFacade {
  fn get_edge_data(Self, edge_based_edge_id : @base.EdgeID) -> CHEdgeData
  fn get_edge_data_value(Self, @base.EdgeID) -> CHEdgeValue = _
  fn get_routing_edge_data_value(Self, @base.EdgeID) -> CHEdgeValue = _
  fn visit_routing_edges(Self, @base.NodeID, (CHRoutingEdgeValue) -> Bool) -> Unit = _
  fn get_adjacent_edge_range(Self, edge_based_node_id : @base.NodeID) -> CHEdgeRange
  fn get_ch_edge_span(Self, @base.NodeID) -> CHEdgeSpan = _
  fn find_edge(
    Self,
    edge_based_node_from : @base.NodeID,
    edge_based_node_to : @base.NodeID,
  ) -> @base.EdgeID
  fn find_edge_in_either_direction(
    Self,
    edge_based_node_from : @base.NodeID,
    edge_based_node_to : @base.NodeID,
  ) -> @base.EdgeID
  fn find_edge_indicate_if_reverse(
    Self,
    edge_based_node_from : @base.NodeID,
    edge_based_node_to : @base.NodeID,
  ) -> (@base.EdgeID, Bool)
  fn find_smallest_edge(
    Self,
    edge_based_node_from : @base.NodeID,
    edge_based_node_to : @base.NodeID,
    filter : (CHEdgeData) -> Bool,
  ) -> @base.EdgeID
}

///|
impl CHAlgorithmDataFacade with fn get_edge_data_value(self, edge) {
  let data = self.get_edge_data(edge)
  {
    turn_id: data.turn_id,
    shortcut: data.shortcut,
    weight: data.weight.value(),
    duration: data.duration,
    forward: data.forward,
    backward: data.backward,
    distance: data.distance.value(),
  }
}

///|
/// Reads a CH edge after the caller has checked it with `get_ch_edge_span`.
impl CHAlgorithmDataFacade with fn get_routing_edge_data_value(self, edge) {
  self.get_edge_data_value(edge)
}

///|
/// Visits accepted CH edges in edge ID order and stops when the callback returns false.
impl CHAlgorithmDataFacade with fn visit_routing_edges(self, node, visit) {
  let span = self.get_ch_edge_span(node)
  for offset in span.first..<span.last {
    if !span.accepts(offset) {
      continue
    }
    let edge = offset.reinterpret_as_uint()
    let data = self.get_routing_edge_data_value(edge)
    let value = {
      edge,
      target: AlgorithmDataFacade::get_target(self, edge),
      weight: data.weight,
      forward: data.forward,
      backward: data.backward,
    }
    if !visit(value) {
      break
    }
  }
}

///|
impl CHAlgorithmDataFacade with fn get_ch_edge_span(self, node) {
  let range = self.get_adjacent_edge_range(node)
  {
    first: range.first,
    last: range.last,
    bits: b"",
    predicate: Some(range.accepts),
  }
}

///|
pub(open) trait MLDAlgorithmDataFacade: AlgorithmDataFacade {
  fn get_max_border_node_id(Self) -> @base.NodeID
  fn get_adjacent_edge_range(Self, edge_based_node_id : @base.NodeID) -> MLDEdgeRange
  fn find_edge(
    Self,
    edge_based_node_from : @base.NodeID,
    edge_based_node_to : @base.NodeID,
  ) -> @base.EdgeID
  fn get_node_weight(Self, edge_based_node_id : @base.NodeID) -> @base.EdgeWeight
  fn get_node_duration(Self, edge_based_node_id : @base.NodeID) -> @base.EdgeDuration
  fn get_node_distance(Self, edge_based_node_id : @base.NodeID) -> @base.EdgeDistance
  fn is_forward_edge(Self, edge_based_edge_id : @base.EdgeID) -> Bool
  fn is_backward_edge(Self, edge_based_edge_id : @base.EdgeID) -> Bool
  fn get_edge_data(Self, edge_based_edge_id : @base.EdgeID) -> MLDEdgeData
  fn get_edge_turn_id(Self, @base.EdgeID) -> UInt32 = _
  fn get_multi_level_partition(Self) -> @mld_data.MultiLevelPartitionView
  fn get_cell_storage(Self) -> @mld_data.CellStorageView
  fn get_cell_metric(Self) -> @mld_data.CellMetricView
  fn get_border_edge_range(
    Self,
    level : @base.LevelID,
    edge_based_node_id : @base.NodeID,
  ) -> MLDEdgeRange
}

///|
impl MLDAlgorithmDataFacade with fn get_edge_turn_id(self, edge) {
  self.get_edge_data(edge).base.turn_id
}
