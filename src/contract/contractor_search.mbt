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
priv struct WitnessHeapIndex {
  stamps : Array[UInt32]
  slots : Array[Int32]
  mut generation : UInt32
  mut next_heap_slot : Int32
}

///|
let witness_heap_index : @ref.Ref[WitnessHeapIndex] = @ref.Ref::new({
  stamps: [],
  slots: [],
  generation: 0U,
  next_heap_slot: 0,
})

///|
fn begin_witness_search(node_count : Int32) -> UInt32 {
  let index = witness_heap_index.val
  for _ in index.stamps.length()..<node_count {
    index.stamps.push(0U)
    index.slots.push(-1)
  }
  index.generation += 1U
  if index.generation == 0U {
    for node in 0..<index.stamps.length() {
      index.stamps[node] = 0U
    }
    index.generation = 1U
  }
  index.generation
}

///|
fn relax_node(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool],
  graph : ContractorGraph,
  contractible : Array[Bool],
  index : WitnessHeapIndex,
  generation : UInt32,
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
    let node_index = to.to_int()
    if index.stamps[node_index] != generation {
      if !contractible[node_index] {
        continue
      }
      if heap.occupancy() >= RELAXED_NODE_LIMIT {
        return true
      }
      let heap_slot = index.next_heap_slot
      heap.insert(to, @base.to_alias(to_weight), false)
      index.next_heap_slot += 1
      index.stamps[node_index] = generation
      index.slots[node_index] = heap_slot
    } else {
      let heap_slot = index.slots[node_index]
      if to_weight < heap.weight_at(heap_slot).value() {
        heap.decrease_key_at(heap_slot, @base.to_alias(to_weight))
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
  let index = witness_heap_index.val
  let generation = begin_witness_search(graph.get_number_of_nodes())
  // Track record slots separately because settled nodes leave the active heap.
  index.next_heap_slot = heap.occupancy()
  for heap_slot in 0..<index.next_heap_slot {
    let indexed_node = heap.node_at(heap_slot).to_int()
    index.stamps[indexed_node] = generation
    index.slots[indexed_node] = heap_slot
  }
  if relax_node(
      heap,
      graph,
      contractible,
      index,
      generation,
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

    if relax_node(
        heap, graph, contractible, index, generation, node, node_weight, forbidden_node,
      ) {
      return
    }
  }
}
