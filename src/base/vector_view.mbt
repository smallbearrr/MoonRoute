// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/vector_view.hpp

///|
/// A random-access iterator with writable elements over a vector view.
/// Movement returns an iterator at the new position.
/// `value_type` and `reference` are represented directly by `T` because
/// MoonBit has no associated types. Its `data` and `index` fields are captured
/// when the iterator is made, so swapping a view does not retarget an iterator.
pub struct VectorViewIterator[T] {
  priv data : Array[T]
  priv index : Int32
}

///|
pub fn[T] VectorViewIterator::value(self : VectorViewIterator[T]) -> T {
  self.data[self.index]
}

///|
#alias("_[_]")
pub fn[T] VectorViewIterator::get(
  self : VectorViewIterator[T],
  offset : Int32,
) -> T {
  self.data[self.index + offset]
}

///|
pub fn[T] VectorViewIterator::set(
  self : VectorViewIterator[T],
  value : T,
) -> Unit {
  self.data[self.index] = value
}

///|
#alias("_[_]=_")
pub fn[T] VectorViewIterator::set_at(
  self : VectorViewIterator[T],
  offset : Int32,
  value : T,
) -> Unit {
  self.data[self.index + offset] = value
}

///|
pub fn[T] VectorViewIterator::next(
  self : VectorViewIterator[T],
) -> VectorViewIterator[T] {
  self.advance(1)
}

///|
pub fn[T] VectorViewIterator::previous(
  self : VectorViewIterator[T],
) -> VectorViewIterator[T] {
  self.advance(-1)
}

///|
pub fn[T] VectorViewIterator::advance(
  self : VectorViewIterator[T],
  offset : Int32,
) -> VectorViewIterator[T] {
  { data: self.data, index: self.index + offset, }
}

///|
pub fn[T] VectorViewIterator::difference(
  self : VectorViewIterator[T],
  other : VectorViewIterator[T],
) -> Int32 {
  self.index - other.index
}

///|
pub impl[T] Eq for VectorViewIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Compare for VectorViewIterator[T] with fn compare(self, other) {
  self.index.compare(other.index)
}

///|
/// A read-only random-access iterator corresponding to `const_iterator`.
/// Movement returns an iterator at the new position.
pub struct ConstVectorViewIterator[T] {
  priv data : Array[T]
  priv index : Int32
}

///|
pub fn[T] ConstVectorViewIterator::value(
  self : ConstVectorViewIterator[T],
) -> T {
  self.data[self.index]
}

///|
#alias("_[_]")
pub fn[T] ConstVectorViewIterator::get(
  self : ConstVectorViewIterator[T],
  offset : Int32,
) -> T {
  self.data[self.index + offset]
}

///|
pub fn[T] ConstVectorViewIterator::next(
  self : ConstVectorViewIterator[T],
) -> ConstVectorViewIterator[T] {
  self.advance(1)
}

///|
pub fn[T] ConstVectorViewIterator::previous(
  self : ConstVectorViewIterator[T],
) -> ConstVectorViewIterator[T] {
  self.advance(-1)
}

///|
pub fn[T] ConstVectorViewIterator::advance(
  self : ConstVectorViewIterator[T],
  offset : Int32,
) -> ConstVectorViewIterator[T] {
  { data: self.data, index: self.index + offset, }
}

///|
pub fn[T] ConstVectorViewIterator::difference(
  self : ConstVectorViewIterator[T],
  other : ConstVectorViewIterator[T],
) -> Int32 {
  self.index - other.index
}

///|
pub impl[T] Eq for ConstVectorViewIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Compare for ConstVectorViewIterator[T] with fn compare(self, other) {
  self.index.compare(other.index)
}

///|
/// A reverse iterator with writable elements.
/// Movement returns an iterator at the new position.
pub struct VectorViewReverseIterator[T] {
  priv data : Array[T]
  priv index : Int32
}

///|
pub fn[T] VectorViewReverseIterator::value(
  self : VectorViewReverseIterator[T],
) -> T {
  self.data[self.index]
}

///|
#alias("_[_]")
pub fn[T] VectorViewReverseIterator::get(
  self : VectorViewReverseIterator[T],
  offset : Int32,
) -> T {
  self.data[self.index - offset]
}

///|
pub fn[T] VectorViewReverseIterator::set(
  self : VectorViewReverseIterator[T],
  value : T,
) -> Unit {
  self.data[self.index] = value
}

///|
#alias("_[_]=_")
pub fn[T] VectorViewReverseIterator::set_at(
  self : VectorViewReverseIterator[T],
  offset : Int32,
  value : T,
) -> Unit {
  self.data[self.index - offset] = value
}

///|
pub fn[T] VectorViewReverseIterator::next(
  self : VectorViewReverseIterator[T],
) -> VectorViewReverseIterator[T] {
  { data: self.data, index: self.index - 1, }
}

///|
pub fn[T] VectorViewReverseIterator::previous(
  self : VectorViewReverseIterator[T],
) -> VectorViewReverseIterator[T] {
  { data: self.data, index: self.index + 1, }
}

///|
/// Subtracts positions in reverse traversal order.
/// For a nonempty view, `rbegin().difference(rend())` is negative.
pub fn[T] VectorViewReverseIterator::difference(
  self : VectorViewReverseIterator[T],
  other : VectorViewReverseIterator[T],
) -> Int32 {
  other.index - self.index
}

///|
pub impl[T] Eq for VectorViewReverseIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Compare for VectorViewReverseIterator[T] with fn compare(
  self,
  other,
) {
  other.index.compare(self.index)
}

///|
/// A zero-copy view over an Array. The `ViewOrVector` conditional alias is
/// represented by this shared read-only view, while owning callers use Vector.
/// The `value_type` member maps directly to the type parameter `T`.
pub struct VectorView[T] {
  priv mut data : Array[T]
  priv mut offset : Int32
  priv mut length : Int32
}

///|
pub fn[T] VectorView::new(
  data : Array[T],
  offset~ : Int32 = 0,
  length~ : Int32 = -1,
) -> VectorView[T] {
  let actual_length = if length < 0 { data.length() - offset } else { length }
  { data, offset, length: actual_length, }
}

///|
pub fn[T] VectorView::copy(self : VectorView[T]) -> VectorView[T] {
  { data: self.data, offset: self.offset, length: self.length, }
}

///|
pub fn[T] VectorView::reset(
  self : VectorView[T],
  data : Array[T],
  offset : Int32,
  length : Int32,
) -> Unit {
  self.data = data
  self.offset = offset
  self.length = length
}

///|
pub fn[T] VectorView::reset_all(
  self : VectorView[T],
  data : Array[T],
  length : Int32,
) -> Unit {
  self.reset(data, 0, length)
}

///|
pub fn[T] VectorView::reset_length(
  self : VectorView[T],
  length : Int32,
) -> Unit {
  self.length = length
}

///|
pub fn[T] VectorView::size(self : VectorView[T]) -> Int32 {
  self.length
}

///|
pub fn[T] VectorView::empty(self : VectorView[T]) -> Bool {
  self.length == 0
}

///|
#alias("_[_]")
pub fn[T] VectorView::get(self : VectorView[T], index : Int32) -> T {
  guard index >= 0 && index < self.length else {
    abort("vector view index out of bounds")
  }
  self.data[self.offset + index]
}

///|
#alias("_[_]=_")
pub fn[T] VectorView::set(
  self : VectorView[T],
  index : Int32,
  value : T,
) -> Unit {
  guard index >= 0 && index < self.length else {
    abort("vector view index out of bounds")
  }
  self.data[self.offset + index] = value
}

///|
pub fn[T] VectorView::at(self : VectorView[T], index : Int32) -> T {
  self[index]
}

///|
pub fn[T] VectorView::front(self : VectorView[T]) -> T {
  self[0]
}

///|
pub fn[T] VectorView::back(self : VectorView[T]) -> T {
  self[self.length - 1]
}

///|
pub fn[T] VectorView::data(self : VectorView[T]) -> ArrayView[T] {
  self.data[self.offset:self.offset + self.length]
}

///|
pub fn[T] VectorView::begin(self : VectorView[T]) -> VectorViewIterator[T] {
  { data: self.data, index: self.offset, }
}

///|
pub fn[T] VectorView::end(self : VectorView[T]) -> VectorViewIterator[T] {
  { data: self.data, index: self.offset + self.length, }
}

///|
pub fn[T] VectorView::cbegin(
  self : VectorView[T],
) -> ConstVectorViewIterator[T] {
  { data: self.data, index: self.offset, }
}

///|
pub fn[T] VectorView::cend(self : VectorView[T]) -> ConstVectorViewIterator[T] {
  { data: self.data, index: self.offset + self.length, }
}

///|
pub fn[T] VectorView::rbegin(
  self : VectorView[T],
) -> VectorViewReverseIterator[T] {
  { data: self.data, index: self.offset + self.length - 1, }
}

///|
pub fn[T] VectorView::rend(
  self : VectorView[T],
) -> VectorViewReverseIterator[T] {
  { data: self.data, index: self.offset - 1, }
}

///|
pub fn[T] VectorView::resize(
  self : VectorView[T],
  length : Int32,
) -> Unit raise Exception {
  guard length <= self.length else {
    raise Exception::Exception("Trying to resize a view to a larger size.")
  }
  self.length = length
}

///|
pub fn[T] VectorView::swap(self : VectorView[T], other : VectorView[T]) -> Unit {
  let data = self.data
  let offset = self.offset
  let length = self.length
  self.data = other.data
  self.offset = other.offset
  self.length = other.length
  other.data = data
  other.offset = offset
  other.length = length
}

///|
/// An owning vector used where `ViewOrVector` selects `std::vector`.
pub struct Vector[T] {
  priv data : Array[T]
}

///|
pub fn[T] Vector::new(data~ : Array[T] = []) -> Vector[T] {
  { data, }
}

///|
pub fn[T] Vector::view(self : Vector[T]) -> VectorView[T] {
  VectorView::new(self.data)
}

///|
pub fn[T] Vector::size(self : Vector[T]) -> Int32 {
  self.data.length()
}

///|
pub fn[T] Vector::empty(self : Vector[T]) -> Bool {
  self.data.length() == 0
}

///|
#alias("_[_]")
pub fn[T] Vector::get(self : Vector[T], index : Int32) -> T {
  self.data[index]
}

///|
#alias("_[_]=_")
pub fn[T] Vector::set(self : Vector[T], index : Int32, value : T) -> Unit {
  self.data[index] = value
}

///|
pub fn[T] Vector::push(self : Vector[T], value : T) -> Unit {
  self.data.push(value)
}

///|
pub type InternalOrExternalVector[T] = Vector[T]

///|
/// Use this marker as the generic constraint corresponding to the
/// `is_view_or_vector` compile-time predicate.
pub trait IsViewOrVector {}

///|
pub impl[T] IsViewOrVector for Vector[T]

///|
pub impl[T] IsViewOrVector for VectorView[T]

///|
/// A packed bool view matching the bit ordering of the original bool specialization.
pub type Word = UInt64

///|
pub struct BoolReference {
  words : Array[UInt64]
  bit : Int32
}

///|
pub fn BoolReference::get(self : BoolReference) -> Bool {
  let bucket = self.bit / 64
  let mask = 1UL << (self.bit % 64)
  (self.words[bucket] & mask) != 0UL
}

///|
pub fn BoolReference::set(self : BoolReference, value : Bool) -> Unit {
  let bucket = self.bit / 64
  let mask = 1UL << (self.bit % 64)
  if value {
    self.words[bucket] = self.words[bucket] | mask
  } else {
    self.words[bucket] = self.words[bucket] & (@uint64.MAX_VALUE ^ mask)
  }
}

///|
pub impl Eq for BoolReference with fn equal(self, other) {
  physical_equal(self.words, other.words) && self.bit == other.bit
}

///|
pub struct PackedBoolVectorView {
  priv mut words : Array[UInt64]
  priv mut bit_offset : Int32
  priv mut length : Int32
}

///|
pub fn PackedBoolVectorView::new(
  words : Array[UInt64],
  length : Int32,
  bit_offset~ : Int32 = 0,
) -> PackedBoolVectorView {
  { words, bit_offset, length, }
}

///|
pub fn PackedBoolVectorView::size(self : PackedBoolVectorView) -> Int32 {
  self.length
}

///|
pub fn PackedBoolVectorView::empty(self : PackedBoolVectorView) -> Bool {
  self.length == 0
}

///|
fn PackedBoolVectorView::reference(
  self : PackedBoolVectorView,
  index : Int32,
) -> BoolReference {
  guard index >= 0 && index < self.length else {
    abort("packed bool view index out of bounds")
  }
  { words: self.words, bit: self.bit_offset + index, }
}

///|
pub fn PackedBoolVectorView::at(
  self : PackedBoolVectorView,
  index : Int32,
) -> Bool {
  self.reference(index).get()
}

///|
#alias("_[_]")
pub fn PackedBoolVectorView::get(
  self : PackedBoolVectorView,
  index : Int32,
) -> BoolReference {
  self.reference(index)
}

///|
#alias("_[_]=_")
pub fn PackedBoolVectorView::set(
  self : PackedBoolVectorView,
  index : Int32,
  value : Bool,
) -> Unit {
  self.reference(index).set(value)
}

///|
pub fn PackedBoolVectorView::reset(
  self : PackedBoolVectorView,
  words : Array[UInt64],
  bit_offset : Int32,
  length : Int32,
) -> Unit {
  self.words = words
  self.bit_offset = bit_offset
  self.length = length
}

///|
pub fn PackedBoolVectorView::reset_length(
  self : PackedBoolVectorView,
  length : Int32,
) -> Unit {
  self.length = length
}

///|
pub fn PackedBoolVectorView::data(
  self : PackedBoolVectorView,
) -> ArrayView[UInt64] {
  let word_offset = self.bit_offset / 64
  self.words[word_offset:]
}

///|
pub fn PackedBoolVectorView::resize(
  self : PackedBoolVectorView,
  length : Int32,
) -> Unit raise Exception {
  guard length <= self.length else {
    raise Exception::Exception("Trying to resize a view to a larger size.")
  }
  self.length = length
}

///|
pub fn PackedBoolVectorView::swap(
  self : PackedBoolVectorView,
  other : PackedBoolVectorView,
) -> Unit {
  let words = self.words
  let bit_offset = self.bit_offset
  let length = self.length
  self.words = other.words
  self.bit_offset = other.bit_offset
  self.length = other.length
  other.words = words
  other.bit_offset = bit_offset
  other.length = length
}
