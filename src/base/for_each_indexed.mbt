// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/for_each_indexed.hpp

///|
pub fn[T] for_each_indexed(
  items : ArrayView[T],
  function : (Int32, T) -> Unit,
) -> Unit {
  for index, item in items {
    function(index, item)
  }
}
