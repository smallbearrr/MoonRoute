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
#derive(Eq, Compare)
struct HeapData[Weight] {
  weight : Weight
  index : Int32
}

///|
pub struct QueryHeap[NodeID, Weight, Data] {
  nodes : Array[HeapNode[NodeID, Weight, Data]]
  heap : DAryHeap[HeapData[Weight]]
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
  let heap = { nodes: [], heap: DAryHeap::new(arity=4), indices: storage, }
  heap.clear()
  heap
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::clear(
  self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  self.heap.clear()
  self.nodes.clear()
  (self.indices.clear)()
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::size(
  self : QueryHeap[NodeID, Weight, Data],
) -> Int32 {
  self.heap.size()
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
  self.heap.empty()
}

///|
fn[NodeID, Weight, Data] QueryHeap::update_handle(
  self : QueryHeap[NodeID, Weight, Data],
  item : HeapData[Weight],
  handle : HeapHandle,
) -> Unit {
  self.nodes[item.index].handle = handle
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::insert(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  weight : Weight,
  data : Data,
) -> Unit {
  let index = self.nodes.length()
  self.nodes.push({ handle: self.size(), node, weight, data, })
  self.heap.emplace({ weight, index, }, (item, handle) => {
    self.update_handle(item, handle)
  })
  (self.indices.set)(node, index)
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::check_invariants(
  _self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  ()
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_data(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Data {
  self.get_heap_node(node).data
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::set_data(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  data : Data,
) -> Unit {
  self.get_heap_node(node).data = data
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> HeapNode[NodeID, Weight, Data] {
  self.nodes[(self.indices.peek_index)(node)]
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::get_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Weight {
  self.get_heap_node(node).weight
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::was_inserted(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Bool {
  self.get_heap_node_if_was_inserted(node) is Some(_)
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::was_removed(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> Bool {
  match self.get_heap_node_if_was_inserted(node) {
    Some(entry) => entry.was_removed()
    None => false
  }
}

///|
pub fn[NodeID : Eq, Weight, Data] QueryHeap::get_heap_node_if_was_inserted(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
) -> HeapNode[NodeID, Weight, Data]? {
  match self.nodes.get((self.indices.peek_index)(node)) {
    Some(entry) if entry.node == node => Some(entry)
    _ => None
  }
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::min(
  self : QueryHeap[NodeID, Weight, Data],
) -> NodeID {
  self.nodes[self.heap[0].index].node
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::min_key(
  self : QueryHeap[NodeID, Weight, Data],
) -> Weight {
  self.heap[0].weight
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::delete_min(
  self : QueryHeap[NodeID, Weight, Data],
) -> NodeID {
  self.delete_min_get_heap_node().node
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::delete_min_get_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
) -> HeapNode[NodeID, Weight, Data] {
  let node = self.nodes[self.heap[0].index]
  node.handle = INVALID_HANDLE
  self.heap.pop((item, handle) => self.update_handle(item, handle))
  node
}

///|
pub fn[NodeID, Weight, Data] QueryHeap::delete_all(
  self : QueryHeap[NodeID, Weight, Data],
) -> Unit {
  for node in self.nodes {
    node.handle = INVALID_HANDLE
  }
  self.heap.clear()
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::decrease_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : NodeID,
  weight : Weight,
) -> Unit {
  let entry = self.get_heap_node(node)
  entry.weight = weight
  self.decrease_key_heap_node(entry)
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::decrease_key_heap_node(
  self : QueryHeap[NodeID, Weight, Data],
  node : HeapNode[NodeID, Weight, Data],
) -> Unit {
  let index = self.heap[node.handle].index
  self.heap.decrease(node.handle, { weight: node.weight, index, }, (
    item,
    handle,
  ) => self.update_handle(item, handle))
}

///|
pub fn[NodeID, Weight : Compare, Data] QueryHeap::increase_key(
  self : QueryHeap[NodeID, Weight, Data],
  node : HeapNode[NodeID, Weight, Data],
) -> Unit {
  let index = self.heap[node.handle].index
  self.heap.increase(node.handle, { weight: node.weight, index, }, (
    item,
    handle,
  ) => self.update_handle(item, handle))
}
