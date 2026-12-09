// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/d_ary_heap.hpp

///|
pub type HeapHandle = Int32

///|
pub const INVALID_HANDLE : HeapHandle = -1

///|
pub struct DAryHeap[T] {
  heap : Array[T]
  arity : Int32
}

///|
pub fn[T] DAryHeap::new(arity~ : Int32 = 2) -> DAryHeap[T] {
  { heap: [], arity, }
}

///|
pub fn[T] DAryHeap::size(self : DAryHeap[T]) -> Int32 {
  self.heap.length()
}

///|
pub fn[T] DAryHeap::empty(self : DAryHeap[T]) -> Bool {
  self.heap.is_empty()
}

///|
pub fn[T] DAryHeap::top(self : DAryHeap[T]) -> T? {
  self.heap.get(0)
}

///|
#alias("_[_]")
pub fn[T] DAryHeap::at(self : DAryHeap[T], handle : HeapHandle) -> T {
  self.heap[handle]
}

///|
pub fn[T : Compare] DAryHeap::emplace(
  self : DAryHeap[T],
  value : T,
  reorder : (T, HeapHandle) -> Unit,
) -> Unit {
  self.heap.push(value)
  let mut index = self.heap.length() - 1
  while index > 0 {
    let parent = (index - 1) / self.arity
    if self.heap[index] < self.heap[parent] {
      let tmp = self.heap[parent]
      self.heap[parent] = self.heap[index]
      self.heap[index] = tmp
      reorder(self.heap[index], index)
      index = parent
    } else {
      break
    }
  }
  reorder(self.heap[index], index)
}

///|
pub fn[T : Compare] DAryHeap::decrease(
  self : DAryHeap[T],
  handle : HeapHandle,
  value : T,
  reorder : (T, HeapHandle) -> Unit,
) -> Unit {
  self.heap[handle] = value
  let mut index = handle
  while index > 0 {
    let parent = (index - 1) / self.arity
    if self.heap[index] < self.heap[parent] {
      let tmp = self.heap[parent]
      self.heap[parent] = self.heap[index]
      self.heap[index] = tmp
      reorder(self.heap[index], index)
      index = parent
    } else {
      break
    }
  }
  reorder(self.heap[index], index)
}

///|
pub fn[T : Compare] DAryHeap::increase(
  self : DAryHeap[T],
  handle : HeapHandle,
  value : T,
  reorder : (T, HeapHandle) -> Unit,
) -> Unit {
  self.heap[handle] = value
  self.heapify_down(handle, reorder)
}

///|
fn[T : Compare] DAryHeap::heapify_down(
  self : DAryHeap[T],
  start : HeapHandle,
  reorder : (T, HeapHandle) -> Unit,
) -> Unit {
  let mut index = start
  let mut done = false
  while !done {
    let first = index * self.arity + 1
    if first >= self.heap.length() {
      done = true
    } else {
      let mut best = first
      for child in (first + 1)..<(first + self.arity) {
        if child < self.heap.length() && self.heap[child] < self.heap[best] {
          best = child
        }
      }
      if self.heap[best] < self.heap[index] {
        let tmp = self.heap[index]
        self.heap[index] = self.heap[best]
        self.heap[best] = tmp
        reorder(self.heap[index], index)
        index = best
      } else {
        done = true
      }
    }
  }
  reorder(self.heap[index], index)
}

///|
pub fn[T : Compare] DAryHeap::pop(
  self : DAryHeap[T],
  reorder : (T, HeapHandle) -> Unit,
) -> Unit {
  match self.heap.pop() {
    Some(last) =>
      if !self.heap.is_empty() {
        self.heap[0] = last
        self.heapify_down(0, reorder)
      }
    None => ()
  }
}

///|
pub fn[T] DAryHeap::clear(self : DAryHeap[T]) -> Unit {
  self.heap.clear()
}
