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
pub(open) trait AlgorithmDataFacade {
  fn get_number_of_nodes(Self) -> UInt32
  fn get_number_of_edges(Self) -> UInt32
  fn get_out_degree(Self, edge_based_node_id : @base.NodeID) -> UInt32
  fn get_target(Self, edge_based_edge_id : @base.EdgeID) -> @base.NodeID
}

///|
pub(open) trait CHAlgorithmDataFacade: AlgorithmDataFacade {
  fn get_edge_data(Self, edge_based_edge_id : @base.EdgeID) -> CHEdgeData
  fn get_adjacent_edge_range(Self, edge_based_node_id : @base.NodeID) -> CHEdgeRange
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
  fn get_multi_level_partition(Self) -> @mld_data.MultiLevelPartitionView
  fn get_cell_storage(Self) -> @mld_data.CellStorageView
  fn get_cell_metric(Self) -> @mld_data.CellMetricView
  fn get_border_edge_range(
    Self,
    level : @base.LevelID,
    edge_based_node_id : @base.NodeID,
  ) -> MLDEdgeRange
}
