// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/range_table.cpp

///|
fn range_table_check_construction(
  lengths : Array[UInt32],
  offsets : Array[UInt32],
) -> Unit raise {
  assert_eq(lengths.length(), offsets.length() - 1)
  let table = @ds.RangeTable::new(lengths, block_size=16)
  for index in 0..<lengths.length() {
    let range = table.get_range(index.to_uint())
    assert_eq(range.front(), offsets[index])
    assert_eq(range.back() + 1U, offsets[index + 1])
  }
}

///|
fn range_table_lengths_and_offsets(
  count : Int32,
) -> (Array[UInt32], Array[UInt32]) {
  let lengths : Array[UInt32] = []
  let offsets : Array[UInt32] = [0U]
  for index in 0..<count {
    let length = (index + 1).to_uint()
    lengths.push(length)
    offsets.push(offsets.last().unwrap() + length)
  }
  (lengths, offsets)
}

///|
test "unit_tests/util/range_table.cpp::range_table/construction_test" {
  range_table_check_construction([1U], [0U, 1U])
  let (almost_full, almost_full_offsets) = range_table_lengths_and_offsets(16)
  range_table_check_construction(almost_full, almost_full_offsets)
  let (full, full_offsets) = range_table_lengths_and_offsets(17)
  range_table_check_construction(full, full_offsets)
  let (over_full, over_full_offsets) = range_table_lengths_and_offsets(18)
  range_table_check_construction(over_full, over_full_offsets)
  let (multiple, multiple_offsets) = range_table_lengths_and_offsets(170)
  range_table_check_construction(multiple, multiple_offsets)
}

///|
test "range table binds existing encoded storage" {
  let blocks : Array[@ds.BlockT] = [[7]]
  let table = @ds.RangeTable::new_encoded(block_size=1, [0U], blocks, 7U)
  let range = table.get_range(0U)
  assert_eq(range.front(), 0U)
  assert_eq(range.back() + 1U, 7U)
  blocks[0][0] = 5
  assert_eq(table.get_range(0U).back() + 1U, 5U)
  let wide = @ds.RangeTable::new_encoded(
    block_size=1,
    [0x7fffffffU],
    [[2]],
    0x80000001U,
  )
  assert_eq(wide.get_range(0U).iter().collect(), [0x7fffffffU, 0x80000000U])
}
