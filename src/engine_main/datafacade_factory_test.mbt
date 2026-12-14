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
fn default_facade(factory : @engine_main.DataFacadeFactory[Int32]) -> Int32? {
  factory.get(@engine_api.BaseParameters::new())
}

///|
test "factory get is callable from a non-raising function" {
  assert_eq(default_facade(@engine_main.DataFacadeFactory::default()), None)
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

///|
test "factory reports eager build errors" {
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("duration")
  properties.set_class_name(0, "toll")
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 1)
  let bytes = @io.Bytewise::to_bytes(properties)
  let address = @sys.mem_alloc_zeroed(bytes.length().to_int64())
  defer @sys.mem_free(address)
  @sys.shm_write(address, 0, bytes, bytes.length())
  let layout = @io.TarDataLayout::new()
  layout.set_block(
    "/common/properties",
    @io.Block::with_byte_size(1UL, bytes.length().to_uint64()),
  )
  for slot in 0..<2 {
    layout.set_block(
      "/ch/metrics/duration/exclude/\{slot}/edge_filter",
      @io.Block::default(),
    )
  }
  let allocator = FactoryTestAllocator::{
    index: @io.SharedDataIndex::new([
      { memory_ptr: address.reinterpret_as_uint64(), layout, },
    ]),
  }
  let algorithm = @engine_types.algorithms()[0]
  try {
    ignore(
      @engine_main.DataFacadeFactory::new(
        allocator,
        (_, _, slot) => {
          if slot == 1 {
            raise @base.exception("fixture build failure")
          }
          slot
        },
        algorithm~,
      ),
    )
    fail("expected the eager constructor to report the build error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "fixture build failure")
    error => raise error
  }
}
