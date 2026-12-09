// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/remove_unconnected.hpp

///|
pub type Partition = Array[@base.CellID]

///|
pub(open) trait BoundaryGraph {
  fn get_number_of_nodes(Self) -> Int32
  fn get_adjacent_edge_range(Self, @base.NodeID) -> @base.IntegerRange
  fn get_edge_data(Self, Int32) -> &BoundaryEdgeData
  fn get_target(Self, Int32) -> @base.NodeID
}

///|
pub(open) trait BoundaryEdgeData {
  fn forward(Self) -> Bool
  fn backward(Self) -> Bool
}

///|
pub fn[Graph : BoundaryGraph] remove_unconnected_boundary_nodes(
  edge_based_graph : Graph,
  partitions : Array[Partition],
) -> Int32 {
  let mut num_unconnected = 0
  let mut could_not_fix = 0
  let mut level_index = partitions.length() - 1
  while level_index >= 0 {
    for node_index in 0..<BoundaryGraph::get_number_of_nodes(edge_based_graph) {
      let node = node_index.to_uint()
      let cell_id = partitions[level_index][node_index]
      let mut is_source = false
      let mut is_target = false
      let witnesses : Array[@base.NodeID] = []
      let range = BoundaryGraph::get_adjacent_edge_range(edge_based_graph, node)
      for edge in range.begin().value()..<range.end().value() {
        let data = BoundaryGraph::get_edge_data(edge_based_graph, edge)
        let target = BoundaryGraph::get_target(edge_based_graph, edge)
        let target_cell_id = partitions[level_index][target.to_int()]
        if target_cell_id == cell_id {
          is_source = is_source || BoundaryEdgeData::forward(data)
          is_target = is_target || BoundaryEdgeData::backward(data)
        } else {
          witnesses.push(target)
        }
      }
      if witnesses.length() > 0 && !is_source && !is_target {
        num_unconnected += 1
        if level_index < partitions.length() - 1 {
          witnesses.retain(target => {
            partitions[level_index + 1][node_index] ==
            partitions[level_index + 1][target.to_int()]
          })
        }
        if witnesses.length() == 0 {
          could_not_fix += 1
          continue
        }
        let mut best = witnesses[0]
        let mut best_induced = 2147483647
        for witness in witnesses {
          let mut induced = 0
          for edge in range.begin().value()..<range.end().value() {
            let target = BoundaryGraph::get_target(edge_based_graph, edge)
            let mut sublevel_index = level_index
            while sublevel_index >= 0 {
              if partitions[sublevel_index][target.to_int()] !=
                partitions[sublevel_index][witness.to_int()] {
                induced += 1
              }
              sublevel_index -= 1
            }
          }
          if induced < best_induced {
            best = witness
            best_induced = induced
          }
        }
        let mut sublevel_index = level_index
        while sublevel_index >= 0 {
          partitions[sublevel_index][node_index] = partitions[sublevel_index][best.to_int()]
          sublevel_index -= 1
        }
      }
    }
    level_index -= 1
  }
  if could_not_fix > 0 {
    @base.Log::new(@base.LogWarning)
    .write("Could not fix {could_not_fix} unconnected boundary nodes")
    .flush()
  }
  num_unconnected
}
