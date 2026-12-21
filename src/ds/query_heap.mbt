// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/query_heap.hpp

///|
/// Index storage owned by a heap. Return a negative index for missing nodes
/// or a candidate slot, which the heap validates against the stored node ID.
pub(all) struct QueryHeapIndexStorage[NodeID] {
  peek_index : (NodeID) -> Int32
  set : (NodeID, Int32) -> Unit
  clear : () -> Unit
}

///|
pub(open) trait QueryHeapNodeIndex {
  fn node_index(Self) -> Int64
}

///|
pub impl QueryHeapNodeIndex for Int32 with fn node_index(self) {
  self.to_int64()
}

///|
pub impl QueryHeapNodeIndex for UInt32 with fn node_index(self) {
  self.to_int64()
}

///|
pub struct ArrayStorage[NodeID] {
  positions : FixedArray[Int32]
  node_id_sample : NodeID?
}

///|
pub fn[NodeID] ArrayStorage::new(size : Int32) -> ArrayStorage[NodeID] {
  { positions: FixedArray::make(size, 0), node_id_sample: None, }
}

///|
#alias("_[_]")
pub fn[NodeID : QueryHeapNodeIndex] ArrayStorage::peek_index(
  self : ArrayStorage[NodeID],
  node : NodeID,
) -> Int32 {
  self.positions[node.node_index().to_int()]
}

///|
#alias("_[_]=_")
pub fn[NodeID : QueryHeapNodeIndex] ArrayStorage::set(
  self : ArrayStorage[NodeID],
  node : NodeID,
  index : Int32,
) -> Unit {
  self.positions[node.node_index().to_int()] = index
}

///|
/// Slot positions are retained between searches.
pub fn[NodeID] ArrayStorage::clear(_self : ArrayStorage[NodeID]) -> Unit {
  ()
}

///|
pub fn[NodeID : QueryHeapNodeIndex] ArrayStorage::as_index_storage(
  self : ArrayStorage[NodeID],
) -> QueryHeapIndexStorage[NodeID] {
  {
    peek_index: node => self.peek_index(node),
    set: (node, index) => self.set(node, index),
    clear: () => self.clear(),
  }
}

///|
pub struct UnorderedMapStorage[NodeID] {
  positions : Map[NodeID, Int32]
}

///|
pub fn[NodeID : Eq + Hash] UnorderedMapStorage::new(
  _size : Int32,
) -> UnorderedMapStorage[NodeID] {
  { positions: Map([]), }
}

///|
pub fn[NodeID : Eq + Hash] UnorderedMapStorage::peek_index(
  self : UnorderedMapStorage[NodeID],
  node : NodeID,
) -> Int32 {
  self.positions.get(node).unwrap_or(-1)
}

///|
#alias("_[_]")
pub fn[NodeID : Eq + Hash] UnorderedMapStorage::at(
  self : UnorderedMapStorage[NodeID],
  node : NodeID,
) -> Int32 {
  if self.positions.get(node) is Some(index) {
    index
  } else {
    self.positions[node] = 0
    0
  }
}

///|
#alias("_[_]=_")
pub fn[NodeID : Eq + Hash] UnorderedMapStorage::set(
  self : UnorderedMapStorage[NodeID],
  node : NodeID,
  index : Int32,
) -> Unit {
  self.positions[node] = index
}

///|
pub fn[NodeID] UnorderedMapStorage::clear(
  self : UnorderedMapStorage[NodeID],
) -> Unit {
  self.positions.clear()
}

///|
pub fn[NodeID : Eq + Hash] UnorderedMapStorage::as_index_storage(
  self : UnorderedMapStorage[NodeID],
) -> QueryHeapIndexStorage[NodeID] {
  {
    peek_index: node => self.peek_index(node),
    set: (node, index) => self.set(node, index),
    clear: () => self.clear(),
  }
}

///|
pub struct TwoLevelStorage[NodeID] {
  overlay_count : Int64
  base : QueryHeapIndexStorage[NodeID]
  overlay : QueryHeapIndexStorage[NodeID]
}

///|
pub fn[NodeID : QueryHeapNodeIndex + Eq + Hash] TwoLevelStorage::new(
  number_of_nodes : Int32,
  number_of_overlay_nodes : Int32,
) -> TwoLevelStorage[NodeID] {
  let base : UnorderedMapStorage[NodeID] = UnorderedMapStorage::new(
    number_of_nodes,
  )
  let overlay : ArrayStorage[NodeID] = ArrayStorage::new(
    number_of_overlay_nodes,
  )
  TwoLevelStorage::new_with_storages(
    number_of_overlay_nodes,
    base.as_index_storage(),
    overlay.as_index_storage(),
  )
}

///|
pub fn[NodeID] TwoLevelStorage::new_with_storages(
  number_of_overlay_nodes : Int32,
  base : QueryHeapIndexStorage[NodeID],
  overlay : QueryHeapIndexStorage[NodeID],
) -> TwoLevelStorage[NodeID] {
  { overlay_count: number_of_overlay_nodes.to_int64(), base, overlay, }
}

///|
fn[NodeID : QueryHeapNodeIndex] TwoLevelStorage::storage_for(
  self : TwoLevelStorage[NodeID],
  node : NodeID,
) -> QueryHeapIndexStorage[NodeID] {
  let index = node.node_index()
  if index >= 0 && index < self.overlay_count {
    self.overlay
  } else {
    self.base
  }
}

///|
#alias("_[_]")
pub fn[NodeID : QueryHeapNodeIndex] TwoLevelStorage::peek_index(
  self : TwoLevelStorage[NodeID],
  node : NodeID,
) -> Int32 {
  (self.storage_for(node).peek_index)(node)
}

///|
#alias("_[_]=_")
pub fn[NodeID : QueryHeapNodeIndex] TwoLevelStorage::set(
  self : TwoLevelStorage[NodeID],
  node : NodeID,
  index : Int32,
) -> Unit {
  (self.storage_for(node).set)(node, index)
}

///|
pub fn[NodeID] TwoLevelStorage::clear(self : TwoLevelStorage[NodeID]) -> Unit {
  (self.base.clear)()
  (self.overlay.clear)()
}

///|
pub fn[NodeID : QueryHeapNodeIndex] TwoLevelStorage::as_index_storage(
  self : TwoLevelStorage[NodeID],
) -> QueryHeapIndexStorage[NodeID] {
  {
    peek_index: node => self.peek_index(node),
    set: (node, index) => self.set(node, index),
    clear: () => self.clear(),
  }
}

///|
pub(all) struct HeapNode[NodeID, Weight, Data] {
  mut handle : HeapHandle
  node : NodeID
  mut weight : Weight
  mut data : Data
}

///|
pub fn[NodeID, Weight, Data] HeapNode::was_removed(
  self : HeapNode[NodeID, Weight, Data],
) -> Bool {
  self.handle == INVALID_HANDLE
}

///|
#valtype
pub(all) struct QueryHeapEntry[Weight] {
  weight : Weight?
  index : Int32
}

///|
pub struct QueryHeap[NodeID, Weight, Data] {
  nodes : Array[NodeID]
  weights : Array[Weight]
  data : Array[Data]
  handles : Array[HeapHandle]
  heap : Array[QueryHeapEntry[Weight]]
  indices : QueryHeapIndexStorage[NodeID]
}

///|
pub fn[NodeID : QueryHeapNodeIndex, Weight, Data] QueryHeap::new(
  number_of_nodes : Int32,
) -> QueryHeap[NodeID, Weight, Data] {
  let storage : ArrayStorage[NodeID] = ArrayStorage::new(number_of_nodes)
  QueryHeap::new_with_index_storage(storage.as_index_storage())
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::new_with_index_storage(
  storage : QueryHeapIndexStorage[NodeID],
) -> QueryHeap[NodeID, Weight, Data] {
  let heap = {
    nodes: [],
    weights: [],
    data: [],
    handles: [],
    heap: [],
    indices: storage,
  }
  heap.clear()
  heap
}

///|
fn[NodeID, Weight, Data] QueryHeap::reserve(
  self : QueryHeap[NodeID, Weight, Data],
  capacity : Int32,
) -> Unit {
  self.nodes.reserve_capacity(capacity)
  self.weights.reserve_capacity(capacity)
  self.data.reserve_capacity(capacity)
  self.handles.reserve_capacity(capacity)
  self.heap.reserve_capacity(capacity)
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::clear(
  self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  self.heap.clear()
  self.nodes.clear()
  self.weights.clear()
  self.data.clear()
  self.handles.clear()
  (self.indices.clear)()
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::size(
  self : QueryHeap[NodeID, Weight, Data],
) -> Int32 {
  self.heap.length()
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::occupancy(
  self : QueryHeap[NodeID, Weight, Data],
) -> Int32 {
  self.nodes.length()
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::empty(
  self : QueryHeap[NodeID, Weight, Data],
) -> Bool {
  self.heap.is_empty()
}

///|
fn[NodeID, Weight : Compare, Data] QueryHeap::less(
  self : QueryHeap[NodeID, Weight, Data],
  left : Int32,
  right : Int32,
) -> Bool {
  query_heap_entry_less(self.heap[left], self.heap[right])
}

///|
fn[Weight : Compare] query_heap_entry_less(
  left : QueryHeapEntry[Weight],
  right : QueryHeapEntry[Weight],
) -> Bool {
  match (left.weight, right.weight) {
    (Some(left_weight), Some(right_weight)) => {
      let order = left_weight.compare(right_weight)
      order < 0 || (order == 0 && left.index < right.index)
    }
    _ => false
  }
}

///|
fn[NodeID, Weight, Data] QueryHeap::set_heap_entry(
  self : QueryHeap[NodeID, Weight, Data],
  handle : Int32,
  entry : QueryHeapEntry[Weight],
) -> Unit {
  self.heap[handle] = entry
  self.handles[entry.index] = handle
}

///|
fn[NodeID, Weight : Compare, Data] QueryHeap::sift_up(
  self : QueryHeap[NodeID, Weight, Data],
  start : Int32,
) -> Unit {
  let mut index = start
  let moving = self.heap[start]
  while index > 0 {
    let parent = (index - 1) / 4
    let parent_entry = self.heap[parent]
    if query_heap_entry_less(moving, parent_entry) {
      self.set_heap_entry(index, parent_entry)
      index = parent
    } else {
      break
    }
  }
  if index != start {
    self.set_heap_entry(index, moving)
  }
}

///|
fn[NodeID, Weight : Compare, Data] QueryHeap::sift_down(
  self : QueryHeap[NodeID, Weight, Data],
  start : Int32,
  moving : QueryHeapEntry[Weight],
  write_at_start : Bool,
) -> Unit {
  let mut index = start
  let mut done = false
  while !done {
    let first = index * 4 + 1
    if first >= self.heap.length() {
      done = true
    } else {
      let end = (first + 4).min(self.heap.length())
      let mut best = first
      let mut best_entry = self.heap[first]
      let mut child = first + 1
      while child < end {
        let child_entry = self.heap[child]
        if query_heap_entry_less(child_entry, best_entry) {
          best = child
          best_entry = child_entry
        }
        child += 1
      }
      if query_heap_entry_less(best_entry, moving) {
        self.set_heap_entry(index, best_entry)
        index = best
      } else {
        done = true
      }
    }
  }
  if index != start || write_at_start {
    self.set_heap_entry(index, moving)
  }
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::insert(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  weight : Weight,
  data : Data,
) -> Unit {
  let index = self.nodes.length()
  let handle = self.heap.length()
  // Reserve the parallel arrays together when a search exceeds its previous peak.
  if index == self.nodes.capacity() {
    self.reserve(index + (index / 2).max(32))
  }
  self.nodes.push(node)
  self.weights.push(weight)
  self.data.push(data)
  self.handles.push(handle)
  self.heap.push({ weight: Some(weight), index, })
  (self.indices.set)(node, index)
  self.sift_up(handle)
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::check_invariants(
  self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  for handle in 0..<self.heap.length() {
    let entry = self.heap[handle]
    let index = entry.index
    @base.assertion(self.handles[index] == handle, "invalid heap handle")
    if handle > 0 {
      @base.assertion(
        !self.less(handle, (handle - 1) / 4),
        "invalid heap order",
      )
    }
  }
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_data(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Data {
  self.data[(self.indices.peek_index)(node)]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::set_data(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  data : Data,
) -> Unit {
  self.data[(self.indices.peek_index)(node)] = data
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> HeapNode[NodeID, Weight, Data] {
  let index = (self.indices.peek_index)(node)
  {
    handle: self.handles[index],
    node: self.nodes[index],
    weight: self.weights[index],
    data: self.data[index],
  }
}

///|
/// Return the slot of an inserted node or `INVALID_HANDLE` if absent.
/// Slots remain valid after settlement and expire when the heap is cleared.
pub fn[NodeID : Eq, Weight, Data] QueryHeap::index_if_was_inserted(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Int32 {
  let index = (self.indices.peek_index)(node)
  if index >= 0 && index < self.nodes.length() && self.nodes[index] == node {
    index
  } else {
    INVALID_HANDLE
  }
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::node_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
) -> NodeID {
  self.nodes[index]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::weight_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
) -> Weight {
  self.weights[index]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::data_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
) -> Data {
  self.data[index]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::set_data_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
  data : Data,
) -> Unit {
  self.data[index] = data
}

///|
/// Update a slot with an equal or smaller key. Settled slots stay settled.
pub fn[NodeID, Weight : Compare, Data] QueryHeap::decrease_key_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
  weight : Weight,
) -> Unit {
  self.weights[index] = weight
  let handle = self.handles[index]
  self.heap[handle] = { weight: Some(weight), index, }
  self.sift_up(handle)
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Weight {
  self.weights[(self.indices.peek_index)(node)]
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::was_inserted(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Bool {
  self.index_if_was_inserted(node) != INVALID_HANDLE
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::was_removed(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Bool {
  let index = self.index_if_was_inserted(node)
  index != INVALID_HANDLE && self.was_removed_at(index)
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::was_removed_at(
  self : QueryHeap[NodeID, Weight, Data],
  index : Int32,
) -> Bool {
  self.handles[index] == INVALID_HANDLE
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::get_heap_node_if_was_inserted(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> HeapNode[NodeID, Weight, Data]? {
  let index = self.index_if_was_inserted(node)
  if index == INVALID_HANDLE {
    None
  } else {
    Some({
      handle: self.handles[index],
      node: self.nodes[index],
      weight: self.weights[index],
      data: self.data[index],
    })
  }
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::min(
  self : QueryHeap[NodeID, Weight, Data],
) -> NodeID {
  self.nodes[self.heap[0].index]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::min_key(
  self : QueryHeap[NodeID, Weight, Data],
) -> Weight {
  self.heap[0].weight.unwrap()
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::delete_min(
  self : QueryHeap[NodeID, Weight, Data],
) -> NodeID {
  let index = self.delete_min_index()
  self.nodes[index]
}

///|
/// Settle the minimum and return its slot for reading without a heap node object.
pub fn[NodeID, Weight : Compare, Data] QueryHeap::delete_min_index(
  self : QueryHeap[NodeID, Weight, Data],
) -> Int32 {
  let index = self.heap[0].index
  self.handles[index] = INVALID_HANDLE
  let end = self.heap.length() - 1
  let last = self.heap[end]
  self.heap.truncate(end)
  if end != 0 {
    self.sift_down(0, last, true)
  }
  index
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::delete_min_get_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
) -> HeapNode[NodeID, Weight, Data] {
  let index = self.delete_min_index()
  {
    handle: INVALID_HANDLE,
    node: self.nodes[index],
    weight: self.weights[index],
    data: self.data[index],
  }
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::delete_all(
  self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  for index in 0..<self.handles.length() {
    self.handles[index] = INVALID_HANDLE
  }
  self.heap.clear()
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::decrease_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  weight : Weight,
) -> Unit {
  let index = (self.indices.peek_index)(node)
  self.decrease_key_at(index, weight)
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::decrease_key_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
  node : HeapNode[NodeID, Weight, Data],
) -> Unit {
  let index = (self.indices.peek_index)(node.node)
  self.weights[index] = node.weight
  self.data[index] = node.data
  let handle = self.handles[index]
  self.heap[handle] = { weight: Some(node.weight), index, }
  self.sift_up(handle)
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::increase_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : HeapNode[NodeID, Weight, Data],
) -> Unit {
  let index = (self.indices.peek_index)(node.node)
  self.weights[index] = node.weight
  self.data[index] = node.data
  let handle = self.handles[index]
  self.heap[handle] = { weight: Some(node.weight), index, }
  self.sift_down(handle, self.heap[handle], false)
}
