// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_data_index.hpp

///|
test "shared data index resolves duplicate names in the last region" {
  let contiguous = @io.ContiguousDataLayout::new()
  contiguous.set_block(
    "/tiles/0/borders",
    @io.Block::with_byte_size(10UL, 40UL),
  )
  contiguous.set_block("/tiles/0/nodes", @io.Block::with_byte_size(2UL, 16UL))
  let tar = @io.TarDataLayout::new()
  tar.set_block("/tiles/0/nodes", @io.Block::new(3UL, 24UL, 17UL))
  tar.set_block("/tiles/1/nodes", @io.Block::new(4UL, 32UL, 41UL))
  let regions : Array[@io.AllocatedRegion] = [
    { memory_ptr: 65UL, layout: contiguous, },
    { memory_ptr: 1000UL, layout: tar, },
  ]
  let index = @io.SharedDataIndex::new(regions)
  regions[0] = regions[1]
  assert_eq(index.list("/tiles/"), ["/tiles/0", "/tiles/0", "/tiles/1"])
  assert_eq(index.list("/tiles/0/"), [
    "/tiles/0/borders", "/tiles/0/nodes", "/tiles/0/nodes",
  ])
  assert_eq(index.get_block_ptr("/tiles/0/borders"), 128UL)
  assert_eq(index.get_block_ptr("/tiles/0/nodes"), 1017UL)
  assert_eq(index.get_block_entries("/tiles/0/nodes"), 3UL)
  assert_eq(index.get_block_size("/tiles/0/nodes"), 24UL)
}

///|
test "empty shared data index reports the missing block name" {
  let index = @io.SharedDataIndex::default()
  assert_eq(index.list(""), [])
  try {
    let _ = index.get_block_ptr("missing")
    fail("expected missing block error")
  } catch {
    @base.Exception::Exception(message) => {
      assert_true(message.has_prefix("data block missing not found "))
      assert_true(message.contains("shared_data_index.mbt:"))
    }
    error => raise error
  }
}
