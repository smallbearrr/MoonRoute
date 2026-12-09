// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/filtered_integer_range.hpp

///|
pub struct FilteredIntegerIterator {
  value : Int32
  end_value : Int32
  accepts : (Int32) -> Bool
}

///|
pub struct FilteredRange {
  first : Int32
  last : Int32
  accepts : (Int32) -> Bool
}

///|
pub fn filtered_irange(
  first : Int32,
  last : Int32,
  accepts : (Int32) -> Bool,
) -> FilteredRange {
  { first, last, accepts, }
}

///|
pub fn FilteredRange::begin(self : FilteredRange) -> FilteredIntegerIterator {
  let mut value = self.first
  while value < self.last && !(self.accepts)(value) {
    value += 1
  }
  { value, end_value: self.last, accepts: self.accepts, }
}

///|
pub fn FilteredRange::end(self : FilteredRange) -> FilteredIntegerIterator {
  { value: self.last, end_value: self.last, accepts: self.accepts, }
}

///|
pub fn FilteredIntegerIterator::is_end(self : FilteredIntegerIterator) -> Bool {
  self.value == self.end_value
}

///|
pub fn FilteredIntegerIterator::current(
  self : FilteredIntegerIterator,
) -> Int32 {
  self.value
}

///|
pub fn FilteredIntegerIterator::next(
  self : FilteredIntegerIterator,
) -> FilteredIntegerIterator {
  let mut value = self.value + 1
  while value < self.end_value && !(self.accepts)(value) {
    value += 1
  }
  { ..self, value, }
}

///|
pub fn FilteredRange::collect(self : FilteredRange) -> Array[Int32] {
  let values : Array[Int32] = []
  let mut iterator = self.begin()
  while !iterator.is_end() {
    values.push(iterator.current())
    iterator = iterator.next()
  }
  values
}
