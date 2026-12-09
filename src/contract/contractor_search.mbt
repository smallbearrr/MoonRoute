// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_search.hpp, src/contractor/contractor_search.cpp

///|
pub const SIMULATION_SEARCH_SPACE_SIZE : Int32 = 1000

///|
pub const FULL_SEARCH_SPACE_SIZE : Int32 = 2000

///|
pub const HASH_MAP_CAPACITY : Int32 = 1 << 13

///|
pub const RELAXED_NODE_LIMIT : Int32 = HASH_MAP_CAPACITY * 3 / 4

///|
fn relax_node(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool],
  graph : ContractorGraph,
  contractible : Array[Bool],
  node : @base.NodeID,
  node_weight : @base.EdgeWeight,
  forbidden_node : @base.NodeID,
) -> Bool {
  let edge_range = graph.get_adjacent_edge_range(node)
  for edge in edge_range.first..<edge_range.last {
    let edge_data = graph.get_edge_data(edge.to_uint())
    if !edge_data.forward {
      continue
    }
    let to = graph.get_target(edge.to_uint())
    if forbidden_node == to {
      continue
    }
    let to_weight = node_weight + edge_data.weight
    match heap.get_heap_node_if_was_inserted(to) {
      None => {
        if !contractible[to.to_int()] {
          continue
        }
        if heap.occupancy() >= RELAXED_NODE_LIMIT {
          return true
        }
        heap.insert(to, to_weight, false)
      }
      Some(to_heap_node) =>
        if to_weight < to_heap_node.weight {
          to_heap_node.weight = to_weight
          heap.decrease_key_heap_node(to_heap_node)
        }
    }
  }
  false
}

///|
pub fn search(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool],
  graph : ContractorGraph,
  start : @base.NodeID,
  contractible : Array[Bool],
  number_of_targets : UInt32,
  node_limit : Int32,
  weight_limit : @base.EdgeWeight,
  forbidden_node : @base.NodeID,
) -> Unit {
  let mut nodes = 0
  let mut number_of_targets_found : UInt32 = 0
  if relax_node(
      heap,
      graph,
      contractible,
      start,
      @base.to_alias(0),
      forbidden_node,
    ) {
    return
  }
  while !heap.empty() {
    let node = heap.delete_min()
    let node_weight = heap.get_key(node)
    nodes += 1
    if nodes > node_limit {
      return
    }
    if node_weight > weight_limit {
      return
    }

    if heap.get_data(node) {
      number_of_targets_found += 1
      if number_of_targets_found >= number_of_targets {
        return
      }
    }

    if relax_node(heap, graph, contractible, node, node_weight, forbidden_node) {
      return
    }
  }
}
