// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/dist_table_wrapper.hpp

///|
pub struct DistTableWrapper[T] {
  priv table : Array[T]
  priv number_of_nodes : Int32
}

///|
pub struct Iterator[T] {
  priv cursor : ConstIterator[T]
}

///|
pub struct ConstIterator[T] {
  priv table : Array[T]
  priv index : Int32
}

///|
pub fn[T] DistTableWrapper::new(
  table : Array[T],
  number_of_nodes : Int32,
) -> DistTableWrapper[T] {
  { table: table.copy(), number_of_nodes, }
}

///|
pub fn[T] DistTableWrapper::get_number_of_nodes(
  self : DistTableWrapper[T],
) -> Int32 {
  self.number_of_nodes
}

///|
pub fn[T] DistTableWrapper::size(self : DistTableWrapper[T]) -> Int32 {
  self.table.length()
}

///|
fn[T] DistTableWrapper::index(
  self : DistTableWrapper[T],
  from : @base.NodeID,
  to : @base.NodeID,
) -> Int32? {
  let nodes = self.number_of_nodes.to_int64()
  guard from.to_int64() < nodes && to.to_int64() < nodes else { return None }
  let index = from.to_int64() * nodes + to.to_int64()
  guard index < self.table.length().to_int64() else { return None }
  Some(index.to_int())
}

///|
pub fn[T] DistTableWrapper::get(
  self : DistTableWrapper[T],
  from : @base.NodeID,
  to : @base.NodeID,
) -> T {
  guard self.index(from, to) is Some(index) else {
    abort("distance table index out of bounds")
  }
  self.table[index]
}

///|
#alias("_[_]")
pub fn[T] DistTableWrapper::at(
  self : DistTableWrapper[T],
  nodes : (@base.NodeID, @base.NodeID),
) -> T {
  let (from, to) = nodes
  self.get(from, to)
}

///|
pub fn[T] DistTableWrapper::get_checked(
  self : DistTableWrapper[T],
  from : @base.NodeID,
  to : @base.NodeID,
) -> T raise @base.Exception {
  guard self.index(from, to) is Some(index) else {
    raise @base.exception("distance table index out of bounds")
  }
  self.table[index]
}

///|
pub fn[T] DistTableWrapper::set_value(
  self : DistTableWrapper[T],
  from : @base.NodeID,
  to : @base.NodeID,
  value : T,
) -> Unit {
  guard self.index(from, to) is Some(index) else {
    abort("distance table index out of bounds")
  }
  self.table[index] = value
}

///|
#alias("_[_]=_")
pub fn[T] DistTableWrapper::set_at(
  self : DistTableWrapper[T],
  nodes : (@base.NodeID, @base.NodeID),
  value : T,
) -> Unit {
  let (from, to) = nodes
  self.set_value(from, to, value)
}

///|
pub fn[T] DistTableWrapper::set_checked(
  self : DistTableWrapper[T],
  from : @base.NodeID,
  to : @base.NodeID,
  value : T,
) -> Unit raise @base.Exception {
  guard self.index(from, to) is Some(index) else {
    raise @base.exception("distance table index out of bounds")
  }
  self.table[index] = value
}

///|
pub fn[T] DistTableWrapper::begin(self : DistTableWrapper[T]) -> Iterator[T] {
  { cursor: self.const_begin(), }
}

///|
pub fn[T] DistTableWrapper::end(self : DistTableWrapper[T]) -> Iterator[T] {
  { cursor: self.const_end(), }
}

///|
pub fn[T] DistTableWrapper::const_begin(
  self : DistTableWrapper[T],
) -> ConstIterator[T] {
  { table: self.table, index: 0, }
}

///|
pub fn[T] DistTableWrapper::const_end(
  self : DistTableWrapper[T],
) -> ConstIterator[T] {
  { table: self.table, index: self.table.length(), }
}

///|
pub fn[T] DistTableWrapper::iter(self : DistTableWrapper[T]) -> Iter[T] {
  self.table.iter()
}

///|
pub fn[T : Compare] DistTableWrapper::get_index_of_max_value(
  self : DistTableWrapper[T],
) -> @base.NodeID {
  let mut index = 0
  for i in 1..<self.table.length() {
    if self.table[index] < self.table[i] {
      index = i
    }
  }
  index.to_uint()
}

///|
pub fn[T] DistTableWrapper::get_table(self : DistTableWrapper[T]) -> Array[T] {
  self.table.copy()
}

///|
pub fn[T] ConstIterator::value(self : ConstIterator[T]) -> T {
  self.table[self.index]
}

///|
pub fn[T] ConstIterator::advance(
  self : ConstIterator[T],
  offset : Int32,
) -> ConstIterator[T] {
  { ..self, index: self.index + offset, }
}

///|
pub fn[T] ConstIterator::next(self : ConstIterator[T]) -> ConstIterator[T] {
  self.advance(1)
}

///|
pub fn[T] ConstIterator::distance(
  self : ConstIterator[T],
  other : ConstIterator[T],
) -> Int32 {
  other.index - self.index
}

///|
pub impl[T] Eq for ConstIterator[T] with fn equal(self, other) {
  physical_equal(self.table, other.table) && self.index == other.index
}

///|
pub fn[T] Iterator::as_const(self : Iterator[T]) -> ConstIterator[T] {
  self.cursor
}

///|
pub fn[T] Iterator::value(self : Iterator[T]) -> T {
  self.cursor.value()
}

///|
pub fn[T] Iterator::set(self : Iterator[T], value : T) -> Unit {
  self.cursor.table[self.cursor.index] = value
}

///|
pub fn[T] Iterator::advance(self : Iterator[T], offset : Int32) -> Iterator[T] {
  { cursor: self.cursor.advance(offset), }
}

///|
pub fn[T] Iterator::next(self : Iterator[T]) -> Iterator[T] {
  self.advance(1)
}

///|
pub fn[T] Iterator::distance(self : Iterator[T], other : Iterator[T]) -> Int32 {
  self.cursor.distance(other.cursor)
}

///|
pub impl[T] Eq for Iterator[T] with fn equal(self, other) {
  self.cursor == other.cursor
}
