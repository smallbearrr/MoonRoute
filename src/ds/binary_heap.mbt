// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/binary_heap.hpp

///|
pub struct BinaryHeap[T] {
  values : Array[T]
}

///|
pub fn[T] BinaryHeap::new() -> BinaryHeap[T] {
  { values: [], }
}

///|
pub fn[T] BinaryHeap::empty(self : BinaryHeap[T]) -> Bool {
  self.values.is_empty()
}

///|
pub fn[T] BinaryHeap::size(self : BinaryHeap[T]) -> Int32 {
  self.values.length()
}

///|
pub fn[T] BinaryHeap::top(self : BinaryHeap[T]) -> T? {
  self.values.get(0)
}

///|
pub fn[T : Compare] BinaryHeap::emplace(
  self : BinaryHeap[T],
  value : T,
) -> Unit {
  self.values.push(value)
  let mut index = self.values.length() - 1
  while index > 0 {
    let parent = (index - 1) / 2
    if self.values[parent] < self.values[index] {
      let value = self.values[parent]
      self.values[parent] = self.values[index]
      self.values[index] = value
      index = parent
    } else {
      break
    }
  }
}

///|
pub fn[T : Compare] BinaryHeap::pop(self : BinaryHeap[T]) -> Unit {
  guard self.values.pop() is Some(last) else { return }
  let length = self.values.length()
  if length == 0 {
    return
  }
  // Move the hole down, preferring the right child on a tie, then sift
  // the saved tail back up using a strict comparison.
  let mut hole = 0
  while hole < length / 2 {
    let left = 2 * hole + 1
    let right = left + 1
    let child = if right < length && !(self.values[right] < self.values[left]) {
      right
    } else {
      left
    }
    self.values[hole] = self.values[child]
    hole = child
  }
  while hole > 0 {
    let parent = (hole - 1) / 2
    if !(self.values[parent] < last) {
      break
    }
    self.values[hole] = self.values[parent]
    hole = parent
  }
  self.values[hole] = last
}

///|
pub fn[T] BinaryHeap::clear(self : BinaryHeap[T]) -> Unit {
  self.values.clear()
}
