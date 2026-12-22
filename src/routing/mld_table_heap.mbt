// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/query_heap.hpp, include/engine/search_engine_data.hpp

///|
// The public heap owns the insertion slots throughout the request. Only the
// frontier and node lookup have a different representation during the search.
priv struct MLDTableHeap {
  slots : @engine_types.ManyToManyMLDQueryHeap
  keys : Array[UInt64]
  index : @engine_types.MLDIndex
}

///|
fn MLDTableHeap::new(
  engine : @engine_types.MLDSearchEngineData,
  nodes : Int32,
  boundary : Int32,
) -> MLDTableHeap {
  engine.initialize_or_clear_many_to_many_thread_local_storage(nodes, boundary)
  {
    slots: engine.many_to_many_heap.unwrap(),
    keys: [],
    index: @engine_types.MLDIndex::new(nodes, boundary),
  }
}

///|
fn MLDTableHeap::clear(self : MLDTableHeap) -> Unit {
  self.keys.clear()
  self.index.clear()
  self.slots.nodes.clear()
  self.slots.weights.clear()
  self.slots.data.clear()
  self.slots.handles.clear()
}

///|
// Publish only the final search. Replaying slots in order preserves the
// last mapping for duplicate seeds. Copy live entries in handle order so a
// caller can continue an early-terminated search with ordinary heap methods.
fn MLDTableHeap::finish(self : MLDTableHeap) -> Unit {
  let slots = self.slots
  for slot, node in slots.nodes {
    (slots.indices.set)(node, slot)
  }
  slots.heap.reserve_capacity(self.keys.length())
  for key in self.keys {
    let index = key.to_int()
    slots.heap.push({ weight: Some(slots.weights[index]), index, })
  }
}

///|
fn MLDTableHeap::size(self : MLDTableHeap) -> Int32 {
  self.keys.length()
}

///|
fn MLDTableHeap::occupancy(self : MLDTableHeap) -> Int32 {
  self.slots.nodes.length()
}

///|
// Flipping the sign bit orders all signed weights as unsigned values.
// The low word breaks ties by insertion order and survives decreases.
#inline
fn table_heap_key(weight : Int32, slot : Int32) -> UInt64 {
  ((weight.reinterpret_as_uint() ^ 0x80000000U).to_uint64() << 32) |
  slot.to_uint64()
}

///|
#inline
fn MLDTableHeap::place(
  self : MLDTableHeap,
  handle : Int32,
  key : UInt64,
) -> Unit {
  self.keys[handle] = key
  self.slots.handles[key.to_int()] = handle
}

///|
fn MLDTableHeap::sift_up(
  self : MLDTableHeap,
  start : Int32,
  key : UInt64,
) -> Unit {
  let mut hole = start
  while hole > 0 {
    let parent = (hole - 1) >> 2
    let above = self.keys[parent]
    if above <= key {
      break
    }
    self.place(hole, above)
    hole = parent
  }
  self.place(hole, key)
}

///|
fn MLDTableHeap::insert(
  self : MLDTableHeap,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
) -> Unit {
  let slots = self.slots
  let slot = self.occupancy()
  if slot == slots.nodes.capacity() {
    let capacity = slot + (slot / 2).max(32)
    slots.nodes.reserve_capacity(capacity)
    slots.weights.reserve_capacity(capacity)
    slots.data.reserve_capacity(capacity)
    slots.handles.reserve_capacity(capacity)
  }
  let handle = self.size()
  let key = table_heap_key(weight.value(), slot)
  slots.nodes.push(node)
  slots.weights.push(weight)
  slots.data.push(data)
  slots.handles.push(handle)
  self.index.set(node, slot)
  self.keys.push(key)
  self.sift_up(handle, key)
}

///|
fn MLDTableHeap::delete_min_index(self : MLDTableHeap) -> Int32 {
  let keys = self.keys
  let slot = keys[0].to_int()
  self.slots.handles[slot] = @ds.INVALID_HANDLE
  let end = keys.length() - 1
  let last = keys[end]
  keys.truncate(end)
  if end > 0 {
    let mut hole = 0
    // A hole has children exactly when 4 * hole + 1 < end.
    while hole < (end + 2) / 4 {
      let first = hole * 4 + 1
      let mut best = first
      let mut smallest = keys[first]
      for child in (first + 1)..<(first + 4).min(end) {
        let key = keys[child]
        if key < smallest {
          best = child
          smallest = key
        }
      }
      if last <= smallest {
        break
      }
      self.place(hole, smallest)
      hole = best
    }
    self.place(hole, last)
  }
  slot
}
