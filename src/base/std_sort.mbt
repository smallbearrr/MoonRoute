// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/alternative_path_mld.cpp

///|
const STD_SORT_THRESHOLD : Int32 = 16

///|
/// Sorts in place with the libstdc++ 13 ordering, including the permutation
/// of equivalent elements. The comparator must define a strict weak ordering.
pub fn[T] std_sort(arr : Array[T], less : (T, T) -> Bool) -> Unit {
  let length = arr.length()
  if length < 2 {
    return
  }
  let depth = 2 * msb(length.to_uint64())
  std_sort_introsort(arr, 0, length, depth, less)

  // The leftmost partition contains a minimum, which becomes the sentinel
  // for the unguarded insertion pass over the rest of the array.
  let guarded_end = length.min(STD_SORT_THRESHOLD)
  for index in 1..<guarded_end {
    if less(arr[index], arr[0]) {
      let value = arr[index]
      for position = index; position > 0; position = position - 1 {
        arr[position] = arr[position - 1]
      }
      arr[0] = value
    } else {
      std_sort_linear_insert(arr, index, less)
    }
  }
  for index in guarded_end..<length {
    std_sort_linear_insert(arr, index, less)
  }
}

///|
fn[T] std_sort_linear_insert(
  arr : Array[T],
  index : Int32,
  less : (T, T) -> Bool,
) -> Unit {
  let value = arr[index]
  let mut position = index
  while less(value, arr[position - 1]) {
    arr[position] = arr[position - 1]
    position -= 1
  }
  arr[position] = value
}

///|
fn[T] std_sort_introsort(
  arr : Array[T],
  first : Int32,
  last : Int32,
  depth : Int32,
  less : (T, T) -> Bool,
) -> Unit {
  let mut end = last
  let mut remaining_depth = depth
  while end - first > STD_SORT_THRESHOLD {
    if remaining_depth == 0 {
      std_sort_heap_sort(arr, first, end, less)
      return
    }
    remaining_depth -= 1
    let cut = std_sort_partition(arr, first, end, less)
    std_sort_introsort(arr, cut, end, remaining_depth, less)
    end = cut
  }
}

///|
fn[T] std_sort_partition(
  arr : Array[T],
  first : Int32,
  last : Int32,
  less : (T, T) -> Bool,
) -> Int32 {
  let left = first + 1
  let middle = first + (last - first) / 2
  let right = last - 1
  // The order of these comparisons determines which median is taken on ties.
  let median = if less(arr[left], arr[middle]) {
    if less(arr[middle], arr[right]) {
      middle
    } else if less(arr[left], arr[right]) {
      right
    } else {
      left
    }
  } else if less(arr[left], arr[right]) {
    left
  } else if less(arr[middle], arr[right]) {
    right
  } else {
    middle
  }
  arr.swap(first, median)
  let pivot = arr[first]
  let mut low = left
  let mut high = last
  for ;; {
    while less(arr[low], pivot) {
      low += 1
    }
    high -= 1
    while less(pivot, arr[high]) {
      high -= 1
    }
    if low >= high {
      return low
    }
    arr.swap(low, high)
    low += 1
  }
}

///|
fn[T] std_sort_heap_sort(
  arr : Array[T],
  first : Int32,
  last : Int32,
  less : (T, T) -> Bool,
) -> Unit {
  let length = last - first
  for root = (length - 2) / 2; root >= 0; root = root - 1 {
    std_sort_adjust_heap(arr, first, root, length, arr[first + root], less)
  }
  for size = length - 1; size > 0; size = size - 1 {
    let value = arr[first + size]
    arr[first + size] = arr[first]
    std_sort_adjust_heap(arr, first, 0, size, value, less)
  }
}

///|
fn[T] std_sort_adjust_heap(
  arr : Array[T],
  first : Int32,
  root : Int32,
  length : Int32,
  value : T,
  less : (T, T) -> Bool,
) -> Unit {
  // Promote the larger child down to a leaf, choosing the right child on
  // ties. Then move the saved value back up as far as the heap permits.
  let mut hole = root
  while hole < (length - 1) / 2 {
    let right = 2 * hole + 2
    let child = if less(arr[first + right], arr[first + right - 1]) {
      right - 1
    } else {
      right
    }
    arr[first + hole] = arr[first + child]
    hole = child
  }
  if length % 2 == 0 && hole == (length - 2) / 2 {
    let left = 2 * hole + 1
    arr[first + hole] = arr[first + left]
    hole = left
  }
  while hole > root {
    let parent = (hole - 1) / 2
    if !less(arr[first + parent], value) {
      break
    }
    arr[first + hole] = arr[first + parent]
    hole = parent
  }
  arr[first + hole] = value
}
