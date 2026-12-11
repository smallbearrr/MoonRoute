// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/extractor_callbacks.cpp

///|
test "lane descriptions reuse IDs and assign new IDs in sequence" {
  let descriptions : @model.LaneDescriptionMap = @ds.ConcurrentIDMap::new()
  assert_eq(descriptions.concurrent_find_or_add([]), 0U)
  assert_eq(
    descriptions.concurrent_find_or_add([@model.left, @model.straight]),
    1U,
  )
  assert_eq(
    descriptions.concurrent_find_or_add([@model.left, @model.straight]),
    1U,
  )
  assert_eq(descriptions.concurrent_find_or_add([@model.right]), 2U)
}
