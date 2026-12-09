// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/reorder_first_last.hpp

///|
pub fn[T] reorder_first_last(
  values : Array[T],
  n : Int32,
  compare : (T, T) -> Bool,
) -> Unit {
  let length = values.length()
  reorder_first_last_iterators(
    0,
    length,
    n,
    index => values[index],
    (index, value) => values[index] = value,
    compare,
  )
}

///|
pub fn[T] reorder_first_last_iterators(
  first : Int32,
  last : Int32,
  n : Int32,
  read : (Int32) -> T,
  write : (Int32, T) -> Unit,
  compare : (T, T) -> Bool,
) -> Unit {
  let length = last - first
  if n == 0 || length < 2 {
    return
  }
  select_nth(first, last, first + n - 1, read, write, compare)
  select_nth(first + n, last, last - n, read, write, compare)
}

///|
fn[T] select_nth(
  start : Int32,
  end : Int32,
  target : Int32,
  read : (Int32) -> T,
  write : (Int32, T) -> Unit,
  compare : (T, T) -> Bool,
) -> Unit {
  let mut lower = start
  let mut upper = end
  while lower < upper {
    let pivot = read(lower + (upper - lower) / 2)
    let mut less_end = lower
    let mut scan = lower
    let mut greater_start = upper
    while scan < greater_start {
      let value = read(scan)
      if compare(value, pivot) {
        let displaced = read(less_end)
        write(less_end, value)
        write(scan, displaced)
        less_end += 1
        scan += 1
      } else if compare(pivot, value) {
        greater_start -= 1
        let displaced = read(greater_start)
        write(greater_start, value)
        write(scan, displaced)
      } else {
        scan += 1
      }
    }
    if target < less_end {
      upper = less_end
    } else if target >= greater_start {
      lower = greater_start
    } else {
      return
    }
  }
}
