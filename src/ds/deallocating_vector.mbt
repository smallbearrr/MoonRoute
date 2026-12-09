// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/deallocating_vector.hpp

///|
const DEALLOCATING_VECTOR_BLOCK_BYTES : Int32 = 8388608

///|
/// Supplies the element's byte width for block capacity calculations.
/// Custom element types can implement this trait or supply a width explicitly.
pub(open) trait DeallocatingVectorElement {
  fn element_size(Self?) -> Int32
  fn copy_value(Self) -> Self
}

///|
pub impl DeallocatingVectorElement for Byte with fn element_size(_) {
  1
}

///|
pub impl DeallocatingVectorElement for Byte with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Bool with fn element_size(_) {
  1
}

///|
pub impl DeallocatingVectorElement for Bool with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Int16 with fn element_size(_) {
  2
}

///|
pub impl DeallocatingVectorElement for Int16 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for UInt16 with fn element_size(_) {
  2
}

///|
pub impl DeallocatingVectorElement for UInt16 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Int32 with fn element_size(_) {
  4
}

///|
pub impl DeallocatingVectorElement for Int32 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for UInt32 with fn element_size(_) {
  4
}

///|
pub impl DeallocatingVectorElement for UInt32 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Float with fn element_size(_) {
  4
}

///|
pub impl DeallocatingVectorElement for Float with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Int64 with fn element_size(_) {
  8
}

///|
pub impl DeallocatingVectorElement for Int64 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for UInt64 with fn element_size(_) {
  8
}

///|
pub impl DeallocatingVectorElement for UInt64 with fn copy_value(self) {
  self
}

///|
pub impl DeallocatingVectorElement for Double with fn element_size(_) {
  8
}

///|
pub impl DeallocatingVectorElement for Double with fn copy_value(self) {
  self
}

///|
pub(all) struct ConstDeallocatingVectorIteratorState[T] {
  index : Int32
  bucket_list : DeallocatingVector[T]?
}

///|
pub(all) struct DeallocatingVectorIteratorState[T] {
  index : Int32
  bucket_list : DeallocatingVector[T]?
}

///|
pub struct ConstDeallocatingVectorIterator[T] {
  state : ConstDeallocatingVectorIteratorState[T]
}

///|
pub struct DeallocatingVectorIterator[T] {
  state : DeallocatingVectorIteratorState[T]
}

///|
pub struct DeallocatingVector[T] {
  priv mut buckets : Array[Array[T]]
  priv mut elements_per_block : Int32
  priv mut current_size : Int32
}

///|
pub fn[T : DeallocatingVectorElement] DeallocatingVector::new() -> DeallocatingVector[
  T,
] {
  DeallocatingVector::new_with_element_size(
    DeallocatingVectorElement::element_size((None : T?)),
  )
}

///|
pub fn[T] DeallocatingVector::new_with_element_size(
  element_size : Int32,
) -> DeallocatingVector[T] {
  guard element_size > 0 && element_size <= DEALLOCATING_VECTOR_BLOCK_BYTES else {
    panic()
  }
  {
    buckets: [[]],
    elements_per_block: DEALLOCATING_VECTOR_BLOCK_BYTES / element_size,
    current_size: 0,
  }
}

///|
pub fn[T] DeallocatingVector::size(self : DeallocatingVector[T]) -> Int32 {
  self.current_size
}

///|
pub fn[T] DeallocatingVector::capacity(self : DeallocatingVector[T]) -> Int32 {
  self.buckets.length() * self.elements_per_block
}

///|
pub fn[T] DeallocatingVector::push_back(
  self : DeallocatingVector[T],
  value : T,
) -> Unit {
  let block = self.current_size / self.elements_per_block
  let offset = self.current_size % self.elements_per_block
  if block == self.buckets.length() {
    self.buckets.push([])
  }
  let bucket = self.buckets[block]
  if offset == bucket.length() {
    bucket.push(value)
  } else {
    bucket[offset] = value
  }
  self.current_size += 1
}

///|
pub fn[T] DeallocatingVector::emplace_back(
  self : DeallocatingVector[T],
  value : T,
) -> Unit {
  self.push_back(value)
}

///|
pub fn[T] DeallocatingVector::append(
  self : DeallocatingVector[T],
  first : DeallocatingVectorIterator[T],
  last : DeallocatingVectorIterator[T],
) -> Unit {
  self.append_const_range(first.as_const(), last.as_const())
}

///|
pub fn[T] DeallocatingVector::append_view(
  self : DeallocatingVector[T],
  values : ArrayView[T],
) -> Unit {
  for value in values {
    self.push_back(value)
  }
}

///|
pub fn[T] DeallocatingVector::append_range(
  self : DeallocatingVector[T],
  first : DeallocatingVectorIterator[T],
  last : DeallocatingVectorIterator[T],
) -> Unit {
  self.append_const_range(first.as_const(), last.as_const())
}

///|
pub fn[T] DeallocatingVector::append_const_range(
  self : DeallocatingVector[T],
  first : ConstDeallocatingVectorIterator[T],
  last : ConstDeallocatingVectorIterator[T],
) -> Unit {
  let distance = last.distance(first)
  for offset in 0..<distance {
    self.push_back(first[offset])
  }
}

///|
pub fn[T] DeallocatingVector::reserve(
  _self : DeallocatingVector[T],
  _capacity : Int32,
) -> Unit {
  ()
}

///|
pub fn[T : Default] DeallocatingVector::resize(
  self : DeallocatingVector[T],
  new_size : Int32,
) -> Unit {
  guard new_size >= 0 else { panic() }
  if new_size < self.current_size {
    let last_block = new_size / self.elements_per_block
    let last_offset = new_size % self.elements_per_block
    self.buckets.truncate(last_block + 1)
    if last_offset == 0 {
      self.buckets[last_block].clear()
    } else {
      self.buckets[last_block].truncate(last_offset)
    }
  } else if new_size > self.current_size {
    let last_block = (new_size - 1) / self.elements_per_block
    for block in (self.current_size / self.elements_per_block)..<=last_block {
      if block == self.buckets.length() {
        self.buckets.push([])
      }
      let bucket = self.buckets[block]
      let length = (new_size - block * self.elements_per_block).min(
        self.elements_per_block,
      )
      if bucket.length() < length {
        bucket.resize(length, Default::default())
      }
    }
  }
  self.current_size = new_size
}

///|
pub fn[T] DeallocatingVector::clear(self : DeallocatingVector[T]) -> Unit {
  self.buckets = []
  self.current_size = 0
}

///|
pub fn[T] DeallocatingVector::swap(
  self : DeallocatingVector[T],
  other : DeallocatingVector[T],
) -> Unit {
  let buckets = self.buckets
  let size = self.current_size
  let elements_per_block = self.elements_per_block
  self.buckets = other.buckets
  self.current_size = other.current_size
  self.elements_per_block = other.elements_per_block
  other.buckets = buckets
  other.current_size = size
  other.elements_per_block = elements_per_block
}

///|
pub fn[T] swap(
  lhs : DeallocatingVector[T],
  rhs : DeallocatingVector[T],
) -> Unit {
  lhs.swap(rhs)
}

///|
pub fn[T : DeallocatingVectorElement] DeallocatingVector::copy(
  self : DeallocatingVector[T],
) -> DeallocatingVector[T] {
  {
    buckets: self.buckets.map(bucket => {
      bucket.map(value => DeallocatingVectorElement::copy_value(value))
    }),
    elements_per_block: self.elements_per_block,
    current_size: self.current_size,
  }
}

///|
pub fn[T] DeallocatingVector::back(self : DeallocatingVector[T]) -> T {
  self[self.current_size - 1]
}

///|
fn[T] DeallocatingVector::contains_index(
  self : DeallocatingVector[T],
  index : Int32,
) -> Bool {
  index >= 0 && index < self.current_size
}

///|
#alias("_[_]")
pub fn[T] DeallocatingVector::get(
  self : DeallocatingVector[T],
  index : Int32,
) -> T {
  guard self.contains_index(index) else { abort("vector index out of bounds") }
  self.buckets[index / self.elements_per_block][index % self.elements_per_block]
}

///|
#alias("_[_]=_")
pub fn[T] DeallocatingVector::set(
  self : DeallocatingVector[T],
  index : Int32,
  value : T,
) -> Unit {
  guard self.contains_index(index) else { abort("vector index out of bounds") }
  self.buckets[index / self.elements_per_block][index % self.elements_per_block] = value
}

///|
pub fn[T] DeallocatingVector::get_checked(
  self : DeallocatingVector[T],
  index : Int32,
) -> T raise Failure {
  guard self.contains_index(index) else {
    raise Failure(
      "vector index \{index} out of bounds for size \{self.current_size}",
    )
  }
  self[index]
}

///|
pub fn[T] DeallocatingVector::set_checked(
  self : DeallocatingVector[T],
  index : Int32,
  value : T,
) -> Unit raise Failure {
  guard self.contains_index(index) else {
    raise Failure(
      "vector index \{index} out of bounds for size \{self.current_size}",
    )
  }
  self[index] = value
}

///|
pub fn[T] DeallocatingVector::begin(
  self : DeallocatingVector[T],
) -> DeallocatingVectorIterator[T] {
  DeallocatingVectorIterator::new(index=0, bucket_list=self)
}

///|
pub fn[T] DeallocatingVector::end(
  self : DeallocatingVector[T],
) -> DeallocatingVectorIterator[T] {
  DeallocatingVectorIterator::new(index=self.size(), bucket_list=self)
}

///|
pub fn[T] DeallocatingVector::const_begin(
  self : DeallocatingVector[T],
) -> ConstDeallocatingVectorIterator[T] {
  self.begin().as_const()
}

///|
pub fn[T] DeallocatingVector::const_end(
  self : DeallocatingVector[T],
) -> ConstDeallocatingVectorIterator[T] {
  self.end().as_const()
}

///|
pub fn[T] DeallocatingVectorIterator::new(
  index~ : Int32 = -1,
  bucket_list? : DeallocatingVector[T],
) -> DeallocatingVectorIterator[T] {
  { state: { index, bucket_list, }, }
}

///|
pub fn[T] DeallocatingVectorIterator::as_const(
  self : DeallocatingVectorIterator[T],
) -> ConstDeallocatingVectorIterator[T] {
  { state: { index: self.state.index, bucket_list: self.state.bucket_list, }, }
}

///|
pub fn[T] DeallocatingVectorIterator::value(
  self : DeallocatingVectorIterator[T],
) -> T {
  self[0]
}

///|
#alias("_[_]")
pub fn[T] DeallocatingVectorIterator::at(
  self : DeallocatingVectorIterator[T],
  offset : Int32,
) -> T {
  self.as_const()[offset]
}

///|
#alias("_[_]=_")
pub fn[T] DeallocatingVectorIterator::set(
  self : DeallocatingVectorIterator[T],
  offset : Int32,
  value : T,
) -> Unit {
  guard self.state.bucket_list is Some(vector) else {
    abort("invalid vector iterator index")
  }
  vector[self.state.index + offset] = value
}

///|
pub fn[T] DeallocatingVectorIterator::next(
  self : DeallocatingVectorIterator[T],
) -> DeallocatingVectorIterator[T] {
  self.advance(1)
}

///|
pub fn[T] DeallocatingVectorIterator::previous(
  self : DeallocatingVectorIterator[T],
) -> DeallocatingVectorIterator[T] {
  self.advance(-1)
}

///|
pub fn[T] DeallocatingVectorIterator::advance(
  self : DeallocatingVectorIterator[T],
  offset : Int32,
) -> DeallocatingVectorIterator[T] {
  { state: { ..self.state, index: self.state.index + offset, }, }
}

///|
pub fn[T] DeallocatingVectorIterator::distance(
  self : DeallocatingVectorIterator[T],
  other : DeallocatingVectorIterator[T],
) -> Int32 {
  self.state.index - other.state.index
}

///|
pub impl[T] Eq for DeallocatingVectorIterator[T] with fn equal(self, other) {
  self.state.index == other.state.index
}

///|
pub fn[T] ConstDeallocatingVectorIterator::new(
  index~ : Int32 = -1,
  bucket_list? : DeallocatingVector[T],
) -> ConstDeallocatingVectorIterator[T] {
  { state: { index, bucket_list, }, }
}

///|
pub fn[T] ConstDeallocatingVectorIterator::value(
  self : ConstDeallocatingVectorIterator[T],
) -> T {
  self[0]
}

///|
#alias("_[_]")
pub fn[T] ConstDeallocatingVectorIterator::at(
  self : ConstDeallocatingVectorIterator[T],
  offset : Int32,
) -> T {
  guard self.state.bucket_list is Some(vector) else {
    abort("invalid vector iterator index")
  }
  vector[self.state.index + offset]
}

///|
pub fn[T] ConstDeallocatingVectorIterator::next(
  self : ConstDeallocatingVectorIterator[T],
) -> ConstDeallocatingVectorIterator[T] {
  self.advance(1)
}

///|
pub fn[T] ConstDeallocatingVectorIterator::previous(
  self : ConstDeallocatingVectorIterator[T],
) -> ConstDeallocatingVectorIterator[T] {
  self.advance(-1)
}

///|
pub fn[T] ConstDeallocatingVectorIterator::advance(
  self : ConstDeallocatingVectorIterator[T],
  offset : Int32,
) -> ConstDeallocatingVectorIterator[T] {
  { state: { ..self.state, index: self.state.index + offset, }, }
}

///|
pub fn[T] ConstDeallocatingVectorIterator::distance(
  self : ConstDeallocatingVectorIterator[T],
  other : ConstDeallocatingVectorIterator[T],
) -> Int32 {
  self.state.index - other.state.index
}

///|
pub impl[T] Eq for ConstDeallocatingVectorIterator[T] with fn equal(self, other) {
  self.state.index == other.state.index
}
