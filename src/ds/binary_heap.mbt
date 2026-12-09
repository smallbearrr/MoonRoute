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
  let last = self.values.pop()
  if !self.values.is_empty() {
    match last {
      Some(value) => self.values[0] = value
      None => ()
    }
    let mut index = 0
    let mut done = false
    while !done {
      let left = index * 2 + 1
      if left >= self.values.length() {
        done = true
      } else {
        let right = left + 1
        let child = if right < self.values.length() &&
          self.values[left] < self.values[right] {
          right
        } else {
          left
        }
        if self.values[index] < self.values[child] {
          let value = self.values[index]
          self.values[index] = self.values[child]
          self.values[child] = value
          index = child
        } else {
          done = true
        }
      }
    }
  }
}

///|
pub fn[T] BinaryHeap::clear(self : BinaryHeap[T]) -> Unit {
  self.values.clear()
}
