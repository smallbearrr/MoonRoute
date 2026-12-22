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
// Only contraction needs a yes/no witness. Public searches leave limits
// empty so callers still receive the original distances and settled set.
priv struct WitnessTargets {
  limits : Array[Int32]
  mut remaining : UInt32
}

///|
fn relax_node(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool],
  graph : ContractorGraph,
  contractible : Array[Bool],
  node : @base.NodeID,
  node_weight : @base.EdgeWeight,
  forbidden_node : @base.NodeID,
  targets : WitnessTargets,
  relax_count : @ref.Ref[Int64]?,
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
    match relax_count {
      Some(count) => count.val += 1L
      None => ()
    }
    let to_weight = weight + slots.weights[edge]
    // The heap retains record slots after settlement and checks the node ID
    // on lookup, so stale positions from an earlier search are harmless.
    let heap_slot = heap.index_if_was_inserted(to)
    if heap_slot == @ds.INVALID_HANDLE {
      if !contractible[to.reinterpret_as_int()] {
        continue
      }
      if heap.occupancy() >= RELAXED_NODE_LIMIT {
        return true
      }
      heap.insert(to, @base.to_alias(to_weight), false)
    } else if to_weight < heap.weight_at(heap_slot).value() {
      heap.decrease_key_at(heap_slot, @base.to_alias(to_weight))
      // A path no longer than every through-edge for this target already
      // rules out all its shortcuts. Keep it in the queue as a transit node.
      if heap_slot < targets.limits.length() &&
        heap.data_at(heap_slot) &&
        to_weight <= targets.limits[heap_slot] {
        heap.set_data_at(heap_slot, false)
        targets.remaining -= 1U
        if targets.remaining == 0U {
          return true
        }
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
  search_with_counter(
    heap,
    graph,
    start,
    contractible,
    { limits: [], remaining: number_of_targets, },
    node_limit,
    weight_limit,
    forbidden_node,
    None,
  )
}

///|
fn search_with_counter(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool],
  graph : ContractorGraph,
  start : @base.NodeID,
  contractible : Array[Bool],
  targets : WitnessTargets,
  node_limit : Int32,
  weight_limit : @base.EdgeWeight,
  forbidden_node : @base.NodeID,
  relax_count : @ref.Ref[Int64]?,
) -> Unit {
  let mut nodes = 0
  if relax_node(
      heap,
      graph,
      contractible,
      start,
      @base.to_alias(0),
      forbidden_node,
      targets,
      relax_count,
    ) {
    return
  }
  while !heap.empty() {
    let slot = heap.delete_min_index()
    let node_weight = heap.weight_at(slot)
    nodes += 1
    if nodes > node_limit {
      return
    }
    if node_weight > weight_limit {
      return
    }

    if heap.data_at(slot) {
      if targets.remaining <= 1U {
        return
      }
      targets.remaining -= 1U
    }

    if relax_node(
        heap,
        graph,
        contractible,
        heap.node_at(slot),
        node_weight,
        forbidden_node,
        targets,
        relax_count,
      ) {
      return
    }
  }
}

///|
fn witness_relax_node(
  heap : WitnessHeap,
  graph : ContractorGraph,
  contractible : Array[Bool],
  node : @base.NodeID,
  node_weight : Int32,
  forbidden_node : @base.NodeID,
  targets : WitnessTargets,
  relax_count : @ref.Ref[Int64]?,
) -> Bool {
  let slots = graph.slots
  for edge in graph.begin_edges(node)..<graph.end_edges(node) {
    if (slots.flags[edge] & FORWARD_FLAG) == 0 {
      continue
    }
    let to = slots.targets[edge]
    if forbidden_node == to {
      continue
    }
    match relax_count {
      Some(count) => count.val += 1L
      None => ()
    }
    let to_weight = node_weight + slots.weights[edge]
    let heap_slot = heap.index_if_was_inserted(to)
    if heap_slot == @ds.INVALID_HANDLE {
      if !contractible[to.to_int()] {
        continue
      }
      if heap.occupancy() >= RELAXED_NODE_LIMIT {
        return true
      }
      heap.insert(to, to_weight, false)
    } else if to_weight < heap.weight_at(heap_slot) {
      heap.decrease_key_at(heap_slot, to_weight)
      if heap_slot < targets.limits.length() &&
        heap.data_at(heap_slot) &&
        to_weight <= targets.limits[heap_slot] {
        heap.set_data_at(heap_slot, false)
        targets.remaining -= 1U
        if targets.remaining == 0U {
          return true
        }
      }
    }
  }
  false
}

///|
fn witness_search_with_counter(
  heap : WitnessHeap,
  graph : ContractorGraph,
  start : @base.NodeID,
  contractible : Array[Bool],
  targets : WitnessTargets,
  node_limit : Int32,
  weight_limit : Int32,
  forbidden_node : @base.NodeID,
  relax_count : @ref.Ref[Int64]?,
) -> Unit {
  let mut nodes = 0
  if witness_relax_node(
      heap, graph, contractible, start, 0, forbidden_node, targets, relax_count,
    ) {
    return
  }
  while !heap.empty() {
    let slot = heap.delete_min_index()
    let node_weight = heap.weight_at(slot)
    nodes += 1
    if nodes > node_limit || node_weight > weight_limit {
      return
    }
    if heap.data_at(slot) {
      if targets.remaining <= 1U {
        return
      }
      targets.remaining -= 1U
    }
    if witness_relax_node(
        heap,
        graph,
        contractible,
        heap.node_at(slot),
        node_weight,
        forbidden_node,
        targets,
        relax_count,
      ) {
      return
    }
  }
}
