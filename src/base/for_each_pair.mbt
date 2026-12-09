// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/for_each_pair.hpp

///|
pub fn[T] for_each_pair(
  items : ArrayView[T],
  function : (T, T) -> Unit,
) -> Unit {
  for index in 0..<(items.length() - 1) {
    function(items[index], items[index + 1])
  }
}
