// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/guidance_processing.hpp

///|
test "bearing class keys reuse IDs for equal ordered bearings" {
  let first = @model.BearingClass::new()
  first.add(90)
  first.add(180)
  let equal = @model.BearingClass::new()
  equal.add(90)
  equal.add(180)
  assert_eq(first, equal)
  assert_eq(Hash::hash(first), Hash::hash(equal))

  let reversed = @model.BearingClass::new()
  reversed.add(180)
  reversed.add(90)
  let classes : @ds.ConcurrentIDMap[@model.BearingClass] = @ds.ConcurrentIDMap::new()
  assert_eq(classes.concurrent_find_or_add(first), 0U)
  assert_eq(classes.concurrent_find_or_add(reversed), 1U)
  assert_eq(classes.concurrent_find_or_add(equal), 0U)
}
