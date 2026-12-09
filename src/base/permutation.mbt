// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/permutation.hpp

///|
pub fn ordering_to_permutation(ordering : ArrayView[Int32]) -> Array[Int32] {
  let permutation = Array::make(ordering.length(), 0)
  for index in 0..<ordering.length() {
    permutation[ordering[index]] = index
  }
  permutation
}

///|
pub fn[T] inplace_permutation(
  values : Array[T],
  old_to_new : ArrayView[Int32],
) -> Unit {
  let size = values.length()
  let replaced = Array::make(size, false)
  for index in 0..<size {
    if !replaced[index] {
      if old_to_new[index] == index {
        replaced[index] = true
      } else {
        let mut buffer = values[index]
        let mut old_index = index
        let mut new_index = old_to_new[old_index]
        while new_index != index {
          replaced[old_index] = true
          let temporary = values[new_index]
          values[new_index] = buffer
          buffer = temporary
          old_index = new_index
          new_index = old_to_new[old_index]
        }
        replaced[old_index] = true
        values[index] = buffer
      }
    }
  }
}
