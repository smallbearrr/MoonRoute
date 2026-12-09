// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/index_priority_queue.hpp

///|
const NO_INDEX : Int32 = -1

///|
/// A binary heap of indices into externally stored items.
pub struct IndexPriorityQueue {
  // Heap slots start at one. positions[heap[slot]] is the inverse mapping.
  priv heap : FixedArray[Int32]
  priv positions : FixedArray[Int32]
  priv compare : (Int32, Int32) -> Bool
  priv mut count : Int32
}

///|
/// The comparator returns true when its first item should come before its second.
pub fn IndexPriorityQueue::new(
  size : Int32,
  compare : (Int32, Int32) -> Bool,
) -> IndexPriorityQueue {
  {
    heap: FixedArray::make(size + 1, 0),
    positions: FixedArray::make(size + 1, NO_INDEX),
    compare,
    count: 0,
  }
}

///|
pub fn IndexPriorityQueue::insert(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  debug_assert(() => !self.contains(index))
  self.count += 1
  self.positions[index] = self.count
  self.heap[self.count] = index
  self.swim(self.count)
}

///|
pub fn IndexPriorityQueue::pop(self : IndexPriorityQueue) -> Int32 {
  debug_assert(() => !self.empty())
  let index = self.top()
  let last = self.count
  self.count -= 1
  self.exchange(1, last)
  self.sink(1)
  self.positions[index] = NO_INDEX
  self.heap[last] = NO_INDEX
  index
}

///|
pub fn IndexPriorityQueue::remove(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  let slot = self.positions[index]
  let last = self.count
  self.count -= 1
  self.exchange(slot, last)
  self.swim(slot)
  self.sink(slot)
  self.positions[index] = NO_INDEX
}

///|
pub fn IndexPriorityQueue::decrease(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  let slot = self.positions[index]
  debug_assert(() => slot != NO_INDEX)
  self.swim(slot)
}

///|
pub fn IndexPriorityQueue::increase(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  let slot = self.positions[index]
  if slot != NO_INDEX {
    self.sink(slot)
  }
}

///|
pub fn IndexPriorityQueue::update(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  let slot = self.positions[index]
  if slot != NO_INDEX {
    self.swim(slot)
    self.sink(self.positions[index])
  }
}

///|
pub fn IndexPriorityQueue::insert_or_decrease(
  self : IndexPriorityQueue,
  index : Int32,
) -> Unit {
  if self.contains(index) {
    self.decrease(index)
  } else {
    self.insert(index)
  }
}

///|
pub fn IndexPriorityQueue::top(self : IndexPriorityQueue) -> Int32 {
  self.heap[1]
}

///|
pub fn IndexPriorityQueue::contains(
  self : IndexPriorityQueue,
  index : Int32,
) -> Bool {
  self.positions[index] != NO_INDEX
}

///|
pub fn IndexPriorityQueue::empty(self : IndexPriorityQueue) -> Bool {
  self.count == 0
}

///|
pub fn IndexPriorityQueue::size(self : IndexPriorityQueue) -> Int32 {
  self.count
}

///|
fn IndexPriorityQueue::precedes(
  self : IndexPriorityQueue,
  left : Int32,
  right : Int32,
) -> Bool {
  (self.compare)(self.heap[left], self.heap[right])
}

///|
fn IndexPriorityQueue::swim(self : IndexPriorityQueue, start : Int32) -> Unit {
  let mut slot = start
  while slot > 1 && self.precedes(slot, slot / 2) {
    self.exchange(slot, slot / 2)
    slot = slot / 2
  }
}

///|
fn IndexPriorityQueue::sink(self : IndexPriorityQueue, start : Int32) -> Unit {
  let mut slot = start
  while slot <= self.count / 2 {
    let mut child = slot * 2
    if child < self.count && self.precedes(child + 1, child) {
      child += 1
    }
    if !self.precedes(child, slot) {
      break
    }
    self.exchange(slot, child)
    slot = child
  }
}

///|
fn IndexPriorityQueue::exchange(
  self : IndexPriorityQueue,
  left : Int32,
  right : Int32,
) -> Unit {
  let left_index = self.heap[left]
  let right_index = self.heap[right]
  self.heap[left] = right_index
  self.heap[right] = left_index
  self.positions[right_index] = left
  self.positions[left_index] = right
}
