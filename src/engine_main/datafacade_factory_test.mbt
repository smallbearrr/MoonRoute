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
test "factory reads the mapped profile and selects facades by exclusion mask" {
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("routability")
  properties.set_class_name(0, "toll")
  properties.set_class_name(1, "ferry")
  properties.set_class_name(2, "toll")
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 2)
  properties.set_excludable_classes(2, 6)
  let bytes = @io.Bytewise::to_bytes(properties)
  let offset = 64
  let segment = @sys.sysv_shmget(0, (offset + bytes.length()).to_int64(), true)
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  let address = @sys.sysv_shmat(segment, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  @sys.shm_write(address, offset, bytes, bytes.length())

  let layout = @io.TarDataLayout::new()
  layout.set_block(
    "/common/properties",
    @io.Block::new(1UL, bytes.length().to_uint64(), offset.to_uint64()),
  )
  for slot in ["0", "+1extra", "02"] {
    layout.set_block(
      "/ch/metrics/routability/exclude/\{slot}/edges",
      @io.Block::new(0UL, 0UL, 0UL),
    )
  }
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  let allocator = FactoryTestAllocator::{ index, }
  let algorithms = @engine_types.algorithms()
  let build_facade = (
    owner : FactoryTestAllocator,
    metric : String,
    slot : Int32,
  ) => {
    assert_true(physical_equal(owner, allocator))
    assert_eq(metric, "routability")
    slot
  }
  let factory = @engine_main.DataFacadeFactory::new(
    allocator,
    build_facade,
    algorithm=algorithms[0],
  )
  let tile : @engine_api.TileParameters = { x: 0U, y: 0U, z: 0U, }
  let empty = @engine_api.BaseParameters::new()
  let ferry = @engine_api.BaseParameters::new(exclude=["ferry"])
  assert_eq(factory.get_tile(tile), Some(0))
  assert_eq(factory.get(empty), Some(0))
  assert_eq(factory.get(ferry), Some(1))
  assert_eq(
    factory.get(
      @engine_api.BaseParameters::new(exclude=["ferry", "toll", "toll"]),
    ),
    Some(2),
  )
  assert_eq(
    factory.get(@engine_api.BaseParameters::new(exclude=["toll"])),
    None,
  )
  assert_eq(
    factory.get(@engine_api.BaseParameters::new(exclude=["unknown"])),
    None,
  )

  let single = @engine_main.DataFacadeFactory::new_without_exclude_flags(
    allocator, build_facade,
  )
  assert_eq(single.get_tile(tile), Some(0))
  assert_eq(single.get(empty), Some(0))
  assert_eq(single.get(ferry), None)
  let default : @engine_main.DataFacadeFactory[Int32] = @engine_main.DataFacadeFactory::default()
  assert_eq(default.get_tile(tile), None)
  assert_eq(default.get(empty), None)

  try {
    ignore(
      @engine_main.DataFacadeFactory::new(
        allocator,
        build_facade,
        algorithm=algorithms[1],
      ),
    )
    fail("expected a missing metric error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(
        message, "Could not find any metrics for MLD in the data. Did you load the right dataset?",
      )
    error => raise error
  }

  properties.set_class_name(0, "")
  properties.set_excludable_classes(1, 4)
  properties.set_excludable_classes(2, @model.INVALID_CLASS_DATA)
  let bytes = @io.Bytewise::to_bytes(properties)
  @sys.shm_write(address, offset, bytes, bytes.length())
  let toll_layout = @io.TarDataLayout::new()
  toll_layout.set_block(
    "/common/properties",
    layout.get_block("/common/properties"),
  )
  for algorithm in ["ch", "mld"] {
    for slot in 0..<2 {
      toll_layout.set_block(
        "/\{algorithm}/metrics/routability/exclude/\{slot}/edges",
        @io.Block::new(0UL, 0UL, 0UL),
      )
    }
  }
  let toll_index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout: toll_layout, },
  ])
  let toll_allocator = FactoryTestAllocator::{ index: toll_index, }
  let toll = @engine_api.BaseParameters::new(exclude=["toll"])
  for algorithm in algorithms {
    let factory = @engine_main.DataFacadeFactory::new(
      toll_allocator,
      (_, _, slot) => slot,
      algorithm~,
    )
    assert_eq(factory.get(empty), Some(0))
    assert_eq(factory.get(toll), Some(1))
  }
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
