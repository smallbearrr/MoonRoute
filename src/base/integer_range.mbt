// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/integer_range.hpp

///|
pub struct IntegerIterator {
  value : Int32
}

///|
pub struct IntegerRange {
  first : Int32
  last : Int32
}

///|
pub fn irange(first : Int32, last : Int32) -> IntegerRange {
  { first, last, }
}

///|
pub fn IntegerRange::begin(self : IntegerRange) -> IntegerIterator {
  { value: self.first, }
}

///|
pub fn IntegerRange::end(self : IntegerRange) -> IntegerIterator {
  { value: self.last, }
}

///|
pub fn IntegerRange::front(self : IntegerRange) -> Int32 {
  self.first
}

///|
pub fn IntegerRange::back(self : IntegerRange) -> Int32 {
  self.last - 1
}

///|
pub fn IntegerRange::size(self : IntegerRange) -> Int32 {
  self.last - self.first
}

///|
pub fn IntegerIterator::value(self : IntegerIterator) -> Int32 {
  self.value
}

///|
pub fn IntegerIterator::next(self : IntegerIterator) -> IntegerIterator {
  { value: self.value + 1, }
}

///|
pub fn IntegerIterator::previous(self : IntegerIterator) -> IntegerIterator {
  { value: self.value - 1, }
}

///|
pub fn IntegerIterator::advance(
  self : IntegerIterator,
  offset : Int32,
) -> IntegerIterator {
  { value: self.value + offset, }
}

///|
pub fn IntegerIterator::distance(
  self : IntegerIterator,
  other : IntegerIterator,
) -> Int32 {
  self.value - other.value
}

///|
pub fn IntegerRange::to_array(self : IntegerRange) -> Array[Int32] {
  let values : Array[Int32] = []
  for value in self.first..<self.last {
    values.push(value)
  }
  values
}
