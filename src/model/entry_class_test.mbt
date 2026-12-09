// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/entry_class.cpp

///|
test "unit_tests/util/entry_class.cpp::entry_class/entry_class_records_what_it_is_given" {
  let entries = @model.EntryClass()
  assert_true(entries.activate(0U))
  assert_true(entries.activate(@model.CAPACITY - 1U))
  assert_true(entries.allowsEntry(0U))
  assert_true(entries.allowsEntry(@model.CAPACITY - 1U))
  assert_false(entries.allowsEntry(1U))
}

///|
test "unit_tests/util/entry_class.cpp::entry_class/entry_class_answers_for_a_road_it_could_not_record" {
  let entries = @model.EntryClass()
  for index = 0U; index < @model.CAPACITY; index = index + 1U {
    assert_true(entries.activate(index))
  }
  assert_false(entries.activate(@model.CAPACITY))
  assert_false(entries.activate(151U))
  assert_false(entries.allowsEntry(@model.CAPACITY))
  assert_false(entries.allowsEntry(151U))
  assert_false(entries.allowsEntry(64U))
  assert_false(entries.allowsEntry(0xffffffffU))
  for index = 0U; index < @model.CAPACITY; index = index + 1U {
    assert_true(entries.allowsEntry(index))
  }
}

///|
test "entry_class compares and hashes enabled entries" {
  let empty = @model.EntryClass()
  let first = @model.EntryClass()
  let same_first = @model.EntryClass()
  let second = @model.EntryClass()
  assert_true(first.activate(3U))
  assert_true(same_first.activate(3U))
  assert_true(second.activate(4U))
  assert_eq(first, same_first)
  assert_true(first != second)
  assert_true(empty < first)
  assert_true(first < second)
  assert_eq(first.hash(), same_first.hash())
}
