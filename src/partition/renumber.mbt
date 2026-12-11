// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/renumber.hpp, src/partitioner/renumber.cpp

///|
fn highest_border_levels(
  graph : @mld_data.DynamicEdgeBasedGraph,
  partitions : Array[Partition],
) -> Array[Int32] {
  let node_count = graph.get_number_of_nodes()
  let border_levels = Array::make(node_count, 0)
  for level_index in 0..<partitions.length() {
    let partition = partitions[level_index]
    for node_index in 0..<node_count {
      let node = node_index.reinterpret_as_uint()
      let edge_range = graph.get_adjacent_edge_range(node)
      for edge in edge_range.begin().value()..<edge_range.end().value() {
        let target = graph.get_target(edge.reinterpret_as_uint())
        if partition[node_index] != partition[target.reinterpret_as_int()] {
          border_levels[node_index] = level_index + 1
          border_levels[target.reinterpret_as_int()] = level_index + 1
        }
      }
    }
  }
  border_levels
}

///|
pub fn make_permutation(
  graph : @mld_data.DynamicEdgeBasedGraph,
  partitions : Array[Partition],
) -> Array[@base.NodeID] {
  let node_count = graph.get_number_of_nodes()
  let border_levels = highest_border_levels(graph, partitions)
  let ordering = Array::makei(node_count, index => index)
  ordering.sort_by((lhs, rhs) => {
    let border_order = border_levels[rhs].compare(border_levels[lhs])
    if border_order != 0 {
      border_order
    } else {
      let mut partition_index = partitions.length() - 1
      let mut cell_order = 0
      while partition_index >= 0 && cell_order == 0 {
        cell_order = partitions[partition_index][lhs].compare(
          partitions[partition_index][rhs],
        )
        partition_index -= 1
      }
      if cell_order != 0 {
        cell_order
      } else {
        lhs.compare(rhs)
      }
    }
  })
  @base.ordering_to_permutation(ordering[:]).map(index => {
    index.reinterpret_as_uint()
  })
}

///|
fn permutation_as_indices(
  permutation : ArrayView[@base.NodeID],
) -> Array[Int32] {
  permutation.map(node => node.reinterpret_as_int())
}

///|
pub fn[T] renumber_dynamic_graph(
  graph : @ds.DynamicGraph[T],
  permutation : ArrayView[@base.NodeID],
) -> Unit raise @base.Exception {
  graph.renumber(permutation)
}

///|
pub fn[T] renumber_static_graph(
  graph : @ds.StaticGraph[T],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  graph.renumber(permutation)
}

///|
pub fn renumber_dynamic_edge_based_graph(
  graph : @mld_data.DynamicEdgeBasedGraph,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise @base.Exception {
  graph.renumber(permutation)
}

///|
pub fn renumber_edge_based_node_data_container(
  node_data : @model.EdgeBasedNodeDataContainer,
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  let indices = permutation_as_indices(permutation)
  node_data.renumber(indices[:])
}

///|
pub fn renumber_partitions(
  partitions : Array[Partition],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  let indices = permutation_as_indices(permutation)
  for partition in partitions {
    @base.inplace_permutation(partition, indices[:])
  }
}

///|
pub fn renumber_edge_based_node_segments(
  segments : @base.VectorView[@model.EdgeBasedNodeSegment],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  for index in 0..<segments.size() {
    let segment = segments[index]
    // BOOST_ASSERT(segment.forward_segment_id.enabled);
    let forward_segment_id = {
      ..segment.forward_segment_id,
      id: permutation[segment.forward_segment_id.id.reinterpret_as_int()],
    }
    let reverse_segment_id = if segment.reverse_segment_id.enabled {
      {
        ..segment.reverse_segment_id,
        id: permutation[segment.reverse_segment_id.id.reinterpret_as_int()],
      }
    } else {
      segment.reverse_segment_id
    }
    segments[index] = { ..segment, forward_segment_id, reverse_segment_id, }
  }
}

///|
pub fn renumber_nbg_to_ebg_mapping(
  mapping : Array[@model.NBGToEBG],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  for index, item in mapping {
    let backward_ebg_node = if item.backward_ebg_node != @base.SPECIAL_NODEID {
      permutation[item.backward_ebg_node.reinterpret_as_int()]
    } else {
      item.backward_ebg_node
    }
    let forward_ebg_node = if item.forward_ebg_node != @base.SPECIAL_NODEID {
      permutation[item.forward_ebg_node.reinterpret_as_int()]
    } else {
      item.forward_ebg_node
    }
    mapping[index] = { ..item, backward_ebg_node, forward_ebg_node, }
  }
}

///|
pub fn renumber_node_ids(
  node_ids : Array[@base.NodeID],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  for index, node_id in node_ids {
    if node_id != @base.SPECIAL_NODEID {
      node_ids[index] = permutation[node_id.reinterpret_as_int()]
    }
  }
}

///|
pub fn renumber_maneuver_overrides(
  maneuver_overrides : Array[@model.StorageManeuverOverride],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  for index, maneuver_override in maneuver_overrides {
    if maneuver_override.start_node != @base.SPECIAL_NODEID {
      maneuver_overrides[index] = {
        ..maneuver_override,
        start_node: permutation[maneuver_override.start_node.reinterpret_as_int()],
      }
    }
  }
}
