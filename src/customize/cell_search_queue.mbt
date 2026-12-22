// MoonRoute infrastructure, no OSRM source.

///|
priv trait SearchQueue {
  fn clear(Self) -> Unit
  fn empty(Self) -> Bool
  fn insert(Self, @base.NodeID, Int32, HeapData) -> Unit
  fn improve(Self, Int32, Int32, HeapData) -> Unit
  fn delete_min_index(Self) -> Int32
  fn index_if_was_inserted(Self, @base.NodeID) -> Int32
  fn node_at(Self, Int32) -> @base.NodeID
  fn weight_at(Self, Int32) -> Int32
  fn data_at(Self, Int32) -> HeapData
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn clear(self) {
  self.clear()
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn empty(self) {
  self.empty()
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn insert(
  self,
  node,
  weight,
  data,
) {
  self.insert(node, W::from_int(weight), data)
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn improve(
  self,
  slot,
  weight,
  data,
) {
  self.decrease_key_at(slot, W::from_int(weight))
  self.set_data_at(slot, data)
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn delete_min_index(
  self,
) {
  self.delete_min_index()
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn index_if_was_inserted(
  self,
  node,
) {
  self.index_if_was_inserted(node)
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn node_at(self, slot) {
  self.node_at(slot)
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn weight_at(
  self,
  slot,
) {
  self.weight_at(slot).to_int()
}

///|
impl[W : CellHeapWeight] SearchQueue for CellHeap[W] with fn data_at(self, slot) {
  self.data_at(slot)
}
