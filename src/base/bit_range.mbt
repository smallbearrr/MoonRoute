// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/bit_range.hpp

///|
pub(open) trait BitRangeData {
  fn to_bit_range_value(Self) -> UInt64
}

///|
pub impl BitRangeData for Byte with fn to_bit_range_value(value) {
  value.to_int().to_uint64()
}

///|
pub impl BitRangeData for UInt16 with fn to_bit_range_value(value) {
  value.to_uint64()
}

///|
pub impl BitRangeData for UInt32 with fn to_bit_range_value(value) {
  value.to_uint64()
}

///|
pub impl BitRangeData for UInt64 with fn to_bit_range_value(value) {
  value
}

///|
pub(all) struct BitIterator {
  mut value : UInt64
}

///|
pub fn BitIterator::value(self : BitIterator) -> Int32 {
  msb(self.value)
}

///|
pub fn BitIterator::next(self : BitIterator) -> BitIterator {
  let index = msb(self.value)
  { value: self.value ^ ((1UL : UInt64) << index), }
}

///|
pub fn BitIterator::is_end(self : BitIterator) -> Bool {
  self.value == 0
}

///|
pub(all) struct BitRange {
  value : UInt64
}

///|
pub fn[T : BitRangeData] make_bit_range(value : T) -> BitRange {
  { value: BitRangeData::to_bit_range_value(value), }
}

///|
pub fn BitRange::begin(self : BitRange) -> BitIterator {
  { value: self.value, }
}

///|
pub fn BitRange::end(_self : BitRange) -> BitIterator {
  { value: 0UL, }
}

///|
pub fn BitRange::size(self : BitRange) -> Int32 {
  let mut current = self.value
  let mut count = 0
  while current != 0 {
    current = current & (current - 1UL)
    count += 1
  }
  count
}

///|
pub fn BitRange::empty(self : BitRange) -> Bool {
  self.value == 0
}

///|
pub fn BitRange::front(self : BitRange) -> Int32 {
  msb(self.value)
}

///|
pub fn BitRange::difference_type(_self : BitRange) -> Int32 {
  0
}

///|
pub fn BitRange::reference(self : BitRange) -> Int32 {
  self.front()
}

///|
pub fn BitRange::value_type(self : BitRange) -> Int32 {
  self.front()
}

///|
pub fn BitRange::iterator_category(_self : BitRange) -> String {
  "forward_iterator_tag"
}
