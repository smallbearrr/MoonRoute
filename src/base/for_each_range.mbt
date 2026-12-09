// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/for_each_range.hpp

///|
pub fn[T, K : Eq] for_each_range(
  items : ArrayView[(K, T)],
  function : (Int32, Int32) -> Unit,
) -> Unit {
  let length = items.length()
  let mut start = 0
  while start < length {
    let key = items[start].0
    let mut end = start + 1
    while end < length && items[end].0 == key {
      end += 1
    }
    function(start, end)
    start = end
  }
}
