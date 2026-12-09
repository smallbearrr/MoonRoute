// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/group_by.hpp

///|
pub fn[T] group_by(
  items : ArrayView[T],
  predicate : (T) -> Bool,
  function : (Int32, Int32) -> Unit,
) -> Unit {
  let length = items.length()
  if length == 0 {
    return
  }
  let mut start = 0
  let mut last_matches = predicate(items[0])
  for index in 1..<length {
    let matches = predicate(items[index])
    if matches != last_matches {
      function(start, index)
      start = index
      last_matches = matches
    }
  }
  function(start, length)
}
