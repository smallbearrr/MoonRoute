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
  let slots = graph.slots
  let weight = node_weight.value()
  for edge in graph.begin_edges(node)..<graph.end_edges(node) {
    if (slots.flags[edge] & FORWARD_FLAG) == 0 {
      continue
    }
    let to = slots.targets[edge]
    if forbidden_node == to {
      continue
    }
    let to_weight = weight + slots.weights[edge]
    match heap.get_heap_node_if_was_inserted(to) {
      None => {
        if !contractible[to.to_int()] {
          continue
        }
        if heap.occupancy() >= RELAXED_NODE_LIMIT {
          return true
        }
        heap.insert(to, @base.to_alias(to_weight), false)
      }
      Some(to_heap_node) =>
        if to_weight < to_heap_node.weight.value() {
          to_heap_node.weight = @base.to_alias(to_weight)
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
    let heap_node = heap.delete_min_get_heap_node()
    let node = heap_node.node
    let node_weight = heap_node.weight
    nodes += 1
    if nodes > node_limit {
      return
    }
    if node_weight > weight_limit {
      return
    }

    if heap_node.data {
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
