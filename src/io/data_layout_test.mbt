// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/storage/data_layout.cpp

///|
test "unit_tests/storage/data_layout.cpp::data_layout/layout_write_test" {
  let layout : &@io.BaseDataLayout = @io.ContiguousDataLayout::new()
  let block_1 = @io.Block::with_byte_size(20UL, 160UL)
  let block_2 = @io.Block::with_byte_size(1UL, 4UL)
  let block_3 = @io.Block::with_byte_size(100UL, 2UL)
  layout.set_block("block1", block_1)
  layout.set_block("block2", block_2)
  layout.set_block("block3", block_3)
  let layout_size = layout.get_size_of_layout()
  assert_true(
    layout_size > block_1.byte_size + block_2.byte_size + block_3.byte_size,
  )
  assert_eq(layout.get_block_size("block1"), block_1.byte_size)
  assert_eq(layout.get_block_size("block2"), block_2.byte_size)
  assert_eq(layout.get_block_size("block3"), block_3.byte_size)
  // Exercise every possible byte alignment of the buffer origin.
  for alignment in 0..<64 {
    let smallest_address = 4096UL + alignment.to_uint64()
    let biggest_address = smallest_address + layout_size
    let block_1_ptr = layout.get_block_ptr(smallest_address, "block1")
    let block_2_ptr = layout.get_block_ptr(smallest_address, "block2")
    let block_3_ptr = layout.get_block_ptr(smallest_address, "block3")
    assert_true(smallest_address <= block_1_ptr)
    assert_true(
      biggest_address > block_1_ptr + layout.get_block_entries("block1") * 8UL,
    )
    assert_true(smallest_address < block_2_ptr)
    assert_true(
      biggest_address > block_2_ptr + layout.get_block_entries("block2") * 4UL,
    )
    assert_true(smallest_address < block_3_ptr)
    let block_3_entries = layout.get_block_entries("block3") / 64UL
    assert_true(biggest_address > block_3_ptr + block_3_entries * 8UL)
  }
}

///|
test "unit_tests/storage/data_layout.cpp::data_layout/layout_list_test" {
  let layout : &@io.BaseDataLayout = @io.ContiguousDataLayout::new()
  let block_1 = @io.Block::with_byte_size(20UL, 160UL)
  let block_2 = @io.Block::with_byte_size(1UL, 4UL)
  let block_3 = @io.Block::with_byte_size(100UL, 2UL)
  layout.set_block("/ch/edge_filter/block1", block_1)
  layout.set_block("/ch/edge_filter/block2", block_2)
  layout.set_block("/ch/edge_filter/block3", block_3)
  layout.set_block("/mld/metrics/0/durations", block_2)
  layout.set_block("/mld/metrics/0/weights", block_3)
  layout.set_block("/mld/metrics/1/durations", block_2)
  layout.set_block("/mld/metrics/1/weights", block_3)
  let results_1 = layout.list("/ch/edge_filter")
  let results_2 = layout.list("/ch/edge_filter/")
  let results_3 = layout.list("/ch/")
  let results_4 = layout.list("/mld/metrics")
  let results_5 = layout.list("/mld/metrics/")
  let results_6 = layout.list("/mld/")
  let results_7 = layout.list("")
  assert_eq(results_7.length(), 7)
  assert_eq(results_1, [
    "/ch/edge_filter/block1", "/ch/edge_filter/block2", "/ch/edge_filter/block3",
  ])
  assert_eq(results_2, [
    "/ch/edge_filter/block1", "/ch/edge_filter/block2", "/ch/edge_filter/block3",
  ])
  assert_eq(results_3, ["/ch/edge_filter"])
  assert_eq(results_4, [
    "/mld/metrics/0/durations", "/mld/metrics/0/weights", "/mld/metrics/1/durations",
    "/mld/metrics/1/weights",
  ])
  assert_eq(results_5, ["/mld/metrics/0", "/mld/metrics/1"])
  assert_eq(results_6, ["/mld/metrics"])
}
