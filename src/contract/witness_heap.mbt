// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_heap.hpp, include/util/query_heap.hpp, src/contractor/graph_contractor.cpp, src/contractor/contractor_search.cpp

///|
priv struct WitnessHeap {
  nodes : Array[@base.NodeID]
  weights : Array[Int32]
  data : Array[Bool]
  handles : Array[Int32]
  heap : Array[UInt64]
  positions : FixedArray[Int32]
}

///|
fn WitnessHeap::new(node_count : Int32) -> WitnessHeap {
  {
    nodes: [],
    weights: [],
    data: [],
    handles: [],
    heap: [],
    positions: FixedArray::make(node_count, 0),
  }
}

///|
fn WitnessHeap::make_key(weight : Int32, slot : Int32) -> UInt64 {
  let ordered_weight = weight.reinterpret_as_uint() ^ 0x80000000U
  (ordered_weight.to_uint64() << 32) | slot.to_uint64()
}

///|
fn WitnessHeap::index_if_was_inserted(
  self : WitnessHeap,
  node : @base.NodeID,
) -> Int32 {
  let slot = self.positions[node.to_int()]
  if slot >= 0 && slot < self.nodes.length() && self.nodes[slot] == node {
    slot
  } else {
    @ds.INVALID_HANDLE
  }
}

///|
fn WitnessHeap::clear(self : WitnessHeap) -> Unit {
  self.heap.clear()
  self.nodes.clear()
  self.weights.clear()
  self.data.clear()
  self.handles.clear()
}

///|
fn WitnessHeap::empty(self : WitnessHeap) -> Bool {
  self.heap.is_empty()
}

///|
fn WitnessHeap::occupancy(self : WitnessHeap) -> Int32 {
  self.nodes.length()
}

///|
fn WitnessHeap::insert(
  self : WitnessHeap,
  node : @base.NodeID,
  weight : Int32,
  data : Bool,
) -> Unit {
  let slot = self.nodes.length()
  let handle = self.heap.length()
  self.nodes.push(node)
  self.weights.push(weight)
  self.data.push(data)
  self.handles.push(handle)
  self.positions[node.to_int()] = slot
  self.heap.push(WitnessHeap::make_key(weight, slot))
  self.sift_up(handle)
}

///|
fn WitnessHeap::set_heap_entry(
  self : WitnessHeap,
  handle : Int32,
  key : UInt64,
) -> Unit {
  self.heap[handle] = key
  let slot = key.to_uint().reinterpret_as_int()
  self.handles[slot] = handle
}

///|
fn WitnessHeap::sift_up(self : WitnessHeap, start : Int32) -> Unit {
  let moving = self.heap[start]
  let slot = moving.to_uint().reinterpret_as_int()
  let mut handle = start
  while handle > 0 {
    let parent = (handle - 1) / 4
    let parent_key = self.heap[parent]
    if moving < parent_key {
      self.set_heap_entry(handle, parent_key)
      handle = parent
    } else {
      break
    }
  }
  if handle != start {
    self.heap[handle] = moving
    self.handles[slot] = handle
  }
}

///|
fn WitnessHeap::sift_down(
  self : WitnessHeap,
  start : Int32,
  moving : UInt64,
) -> Unit {
  let mut handle = start
  let mut done = false
  while !done {
    let first = handle * 4 + 1
    if first >= self.heap.length() {
      done = true
    } else {
      let end = (first + 4).min(self.heap.length())
      let mut best = first
      let mut best_key = self.heap[first]
      let mut child = first + 1
      while child < end {
        let child_key = self.heap[child]
        if child_key < best_key {
          best = child
          best_key = child_key
        }
        child += 1
      }
      if best_key < moving {
        self.set_heap_entry(handle, best_key)
        handle = best
      } else {
        done = true
      }
    }
  }
  self.set_heap_entry(handle, moving)
}

///|
fn WitnessHeap::decrease_key_at(
  self : WitnessHeap,
  slot : Int32,
  weight : Int32,
) -> Unit {
  self.weights[slot] = weight
  let handle = self.handles[slot]
  if handle != @ds.INVALID_HANDLE {
    self.heap[handle] = WitnessHeap::make_key(weight, slot)
    self.sift_up(handle)
  }
}

///|
fn WitnessHeap::delete_min_index(self : WitnessHeap) -> Int32 {
  let minimum_slot = self.heap[0].to_uint().reinterpret_as_int()
  self.handles[minimum_slot] = @ds.INVALID_HANDLE
  let end = self.heap.length() - 1
  let moving = self.heap[end]
  self.heap.truncate(end)
  if end != 0 {
    self.sift_down(0, moving)
  }
  minimum_slot
}

///|
fn WitnessHeap::node_at(self : WitnessHeap, slot : Int32) -> @base.NodeID {
  self.nodes[slot]
}

///|
fn WitnessHeap::weight_at(self : WitnessHeap, slot : Int32) -> Int32 {
  self.weights[slot]
}

///|
fn WitnessHeap::data_at(self : WitnessHeap, slot : Int32) -> Bool {
  self.data[slot]
}

///|
fn WitnessHeap::set_data_at(
  self : WitnessHeap,
  slot : Int32,
  data : Bool,
) -> Unit {
  self.data[slot] = data
}

///|
fn WitnessHeap::get_key(self : WitnessHeap, node : @base.NodeID) -> Int32 {
  self.weights[self.index_if_was_inserted(node)]
}
