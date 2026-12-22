// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_customizer.hpp, include/util/query_heap.hpp, include/util/d_ary_heap.hpp

///|
#valtype
priv struct CellLabel {
  node : @base.NodeID
  weight : Int32
  data : HeapData
}

///|
/// Scan a bounded active set. After promotion, keep the heap until clear so
/// searches oscillating around this size pay the conversion cost only once.
const CELL_SCAN_LIMIT : Int32 = 32

///|
/// Slots are stable through settlement. Only the packed keys move in the heap.
priv struct CellQueue {
  positions : FixedArray[Int32]
  mut labels : FixedArray[CellLabel]
  mut handles : FixedArray[Int32]
  mut keys : FixedArray[UInt64]
  mut used : Int32
  mut size : Int32
  mut ordered : Bool
}

///|
fn CellQueue::new(nodes : Int32) -> CellQueue {
  {
    positions: FixedArray::make(nodes, 0),
    labels: [],
    handles: [],
    keys: [],
    used: 0,
    size: 0,
    ordered: false,
  }
}

///|
/// Bias signed weights so unsigned comparison orders by weight, then by slot.
fn cell_key(weight : Int32, slot : Int32) -> UInt64 {
  ((weight.reinterpret_as_uint() ^ 0x80000000U).to_uint64() << 32) |
  slot.to_uint64()
}

///|
fn[T] grow_queue_buffer(
  buffer : FixedArray[T],
  limit : Int32,
  initial : T,
) -> FixedArray[T] {
  let n = buffer.length()
  let capacity = n + (limit - n).min(n.max(CELL_SCAN_LIMIT))
  let next = FixedArray::make(capacity, initial)
  buffer.blit_to(next, len=n)
  next
}

///|
impl SearchQueue for CellQueue with fn clear(self) {
  self.used = 0
  self.size = 0
  self.ordered = false
}

///|
impl SearchQueue for CellQueue with fn empty(self) {
  self.size == 0
}

///|
impl SearchQueue for CellQueue with fn index_if_was_inserted(self, node) {
  // Previous searches may have used this slot for another node.
  let slot = self.positions[node.reinterpret_as_int()]
  if slot < self.used && self.labels[slot].node == node {
    slot
  } else {
    @ds.INVALID_HANDLE
  }
}

///|
impl SearchQueue for CellQueue with fn node_at(self, slot) {
  self.labels[slot].node
}

///|
impl SearchQueue for CellQueue with fn weight_at(self, slot) {
  self.labels[slot].weight
}

///|
impl SearchQueue for CellQueue with fn data_at(self, slot) {
  self.labels[slot].data
}

///|
fn CellQueue::sift_up(self : CellQueue, start : Int32, key : UInt64) -> Unit {
  let keys = self.keys
  let handles = self.handles
  let hole = for index = start; index > 0; {
    let parent = (index - 1) >> 2
    let other = keys[parent]
    if other <= key {
      break index
    }
    keys[index] = other
    handles[other.to_int()] = index
    continue parent
  } nobreak {
    index
  }
  keys[hole] = key
  handles[key.to_int()] = hole
}

///|
impl SearchQueue for CellQueue with fn insert(self, node, weight, data) {
  let slot = self.used
  let label : CellLabel = { node, weight, data, }
  let limit = self.positions.length()
  if slot == self.labels.length() {
    self.labels = grow_queue_buffer(self.labels, limit, label)
    self.handles = grow_queue_buffer(self.handles, limit, 0)
  }
  if self.size == self.keys.length() {
    self.keys = grow_queue_buffer(self.keys, limit, 0UL)
  }
  self.positions[node.reinterpret_as_int()] = slot
  self.labels[slot] = label
  self.used += 1
  if !self.ordered && self.size == CELL_SCAN_LIMIT {
    self.ordered = true
    // Sifting each prefix leaves the unprocessed suffix intact.
    for i in 0..<self.size {
      self.sift_up(i, self.keys[i])
    }
  }
  if self.ordered {
    self.sift_up(self.size, cell_key(weight, slot))
  } else {
    // A slot settled before promotion must not inherit an old handle.
    self.handles[slot] = @ds.INVALID_HANDLE
    self.keys[self.size] = cell_key(weight, slot)
  }
  self.size += 1
}

///|
impl SearchQueue for CellQueue with fn improve(self, slot, weight, data) {
  let prev = self.labels[slot]
  self.labels[slot] = { node: prev.node, weight, data, }
  if weight == prev.weight {
    return
  }
  if !self.ordered {
    let keys = self.keys
    for i in 0..<self.size {
      if keys[i].to_int() == slot {
        keys[i] = cell_key(weight, slot)
        break
      }
    }
    return
  }
  let handle = self.handles[slot]
  if handle != @ds.INVALID_HANDLE {
    self.sift_up(handle, cell_key(weight, slot))
  }
}

///|
/// Keep both the best key and its position in loop parameters. Mutable
/// locals in this inner scan can otherwise require boxes on the native backend.
fn minimum_key_index(
  keys : FixedArray[UInt64],
  first : Int32,
  end : Int32,
) -> Int32 {
  for i = first + 1, index = first, best = keys[first]; i < end; {
    let key = keys[i]
    if key < best {
      continue i + 1, i, key
    }
    continue i + 1, index, best
  } nobreak {
    index
  }
}

///|
impl SearchQueue for CellQueue with fn delete_min_index(self) {
  let keys = self.keys
  let size = self.size - 1
  if !self.ordered {
    let index = minimum_key_index(keys, 0, self.size)
    let slot = keys[index].to_int()
    keys[index] = keys[size]
    self.size = size
    return slot
  }
  let handles = self.handles
  let slot = keys[0].to_int()
  handles[slot] = @ds.INVALID_HANDLE
  self.size = size
  if size == 0 {
    return slot
  }
  let moving = keys[size]
  // Compute the last parent before multiplying a potentially large index.
  let hole = for index = 0; size > 1 && index <= (size - 2) >> 2; {
    let first = 4 * index + 1
    let end = first + (size - first).min(4)
    let best = minimum_key_index(keys, first, end)
    let key = keys[best]
    if moving <= key {
      break index
    }
    keys[index] = key
    handles[key.to_int()] = index
    continue best
  } nobreak {
    index
  }
  keys[hole] = moving
  handles[moving.to_int()] = hole
  slot
}
