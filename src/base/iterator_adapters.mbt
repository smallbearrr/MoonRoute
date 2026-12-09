// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/iterator_adapters.hpp

///|
pub struct FunctionInputIterator[T] {
  read : () -> T
}

///|
pub struct FunctionOutputIterator[T] {
  write : (T) -> Unit
}

///|
pub struct PermutationIterator[T] {
  values : ArrayView[T]
  indices : ArrayView[Int32]
  position : Int32
}

///|
pub fn[T] make_function_input_iterator(
  read : () -> T,
) -> FunctionInputIterator[T] {
  { read, }
}

///|
pub fn[T] FunctionInputIterator::value(self : FunctionInputIterator[T]) -> T {
  (self.read)()
}

///|
pub fn[T] FunctionInputIterator::next(
  self : FunctionInputIterator[T],
) -> FunctionInputIterator[T] {
  self
}

///|
pub fn[T] make_function_output_iterator(
  write : (T) -> Unit,
) -> FunctionOutputIterator[T] {
  { write, }
}

///|
pub fn[T] FunctionOutputIterator::assign(
  self : FunctionOutputIterator[T],
  value : T,
) -> Unit {
  (self.write)(value)
}

///|
pub fn[T] FunctionOutputIterator::next(
  self : FunctionOutputIterator[T],
) -> FunctionOutputIterator[T] {
  self
}

///|
pub fn[T] make_permutation_iterator(
  values : ArrayView[T],
  indices : ArrayView[Int32],
  position : Int32,
) -> PermutationIterator[T] {
  { values, indices, position, }
}

///|
pub fn[T] PermutationIterator::value(self : PermutationIterator[T]) -> T {
  self.values[self.indices[self.position]]
}

///|
pub fn[T] PermutationIterator::next(
  self : PermutationIterator[T],
) -> PermutationIterator[T] {
  { ..self, position: self.position + 1, }
}

///|
pub fn[T] PermutationIterator::previous(
  self : PermutationIterator[T],
) -> PermutationIterator[T] {
  { ..self, position: self.position - 1, }
}

///|
pub fn[T] PermutationIterator::advance(
  self : PermutationIterator[T],
  offset : Int32,
) -> PermutationIterator[T] {
  { ..self, position: self.position + offset, }
}
