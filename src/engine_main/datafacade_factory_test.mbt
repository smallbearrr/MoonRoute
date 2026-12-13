// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade_factory.hpp

///|
struct FactoryTestAllocator {
  index : @io.SharedDataIndex
}

///|
impl @engine_datafacade.ContiguousBlockAllocator for FactoryTestAllocator with fn get_index(
  self,
) {
  self.index
}

///|
test "factory rejects a profile block shorter than the serialized properties" {
  let layout = @io.TarDataLayout::new()
  layout.set_block("/common/properties", @io.Block::new(1UL, 1UL, 0UL))
  let index = @io.SharedDataIndex::new([{ memory_ptr: 0UL, layout, }])
  try {
    ignore(
      @engine_main.DataFacadeFactory::new_without_exclude_flags(
        FactoryTestAllocator::{ index, },
        (_, _, slot) => slot,
      ),
    )
    fail("expected a profile block size error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Invalid byte size for /common/properties")
    error => raise error
  }
}
