// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_datatype.hpp

///|
test "layout ordering, replacement and tar offsets" {
  let layout = @io.ContiguousDataLayout::new()
  let block = @io.Block::new(7UL, 3UL, 999UL)
  layout.set_block("z", block)
  layout.set_block("alphabet", block)
  layout.set_block("\u{10000}", block)
  layout.set_block("\u{e000}", block)
  assert_eq(layout.list(""), ["alphabet", "z", "\u{e000}", "\u{10000}"])
  assert_eq(layout.get_block_ptr(1UL, "alphabet"), 64UL)
  assert_eq(layout.get_block_ptr(1UL, "z"), 128UL)
  assert_eq(layout.get_size_of_layout(), 268UL)
  assert_true(layout.has_block("alphabet"))
  assert_false(layout.has_block("missing"))
  layout.set_block("alphabet", @io.Block::new(2UL, 64UL, 5UL))
  assert_eq(layout.get_block_entries("alphabet"), 2UL)
  assert_eq(layout.get_block_size("alphabet"), 64UL)
  assert_eq(layout.get_block_ptr(0UL, "z"), 64UL)
  assert_eq(layout.list("").length(), 4)
  try {
    let _ = layout.get_block_ptr(0UL, "missing")
    fail("expected missing block error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Could not find block missing")
    error => raise error
  }
  let tar : &@io.BaseDataLayout = @io.TarDataLayout::new()
  assert_eq(tar.get_size_of_layout(), 0UL)
  tar.set_block("entry", block)
  assert_eq(tar.get_size_of_layout(), 3UL)
  assert_eq(tar.get_block_ptr(100UL, "entry"), 1099UL)
  assert_eq(tar.get_block("entry"), block)
  try {
    let _ = tar.get_block_size("missing")
    fail("expected missing block error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Could not find block missing")
    error => raise error
  }
}

///|
test "layout serialization keeps order and existing entries" {
  let source = @io.ContiguousDataLayout::new()
  let first = @io.Block::new(20UL, 160UL, 512UL)
  let second = @io.Block::new(1UL, 4UL, 1024UL)
  source.set_block("z", second)
  source.set_block("alphabet", first)
  source.set_block("\u{feff}entry", first)
  let writer = @io.BufferWriter::new()
  @io.write(writer, source)
  let reader = @io.BufferReader::new(writer.get_buffer())
  assert_eq(reader.read_element_count64(), 3UL)
  assert_eq(reader.read_element_count64(), 8UL)
  let name : Array[Byte] = reader.read_into(width=8)
  assert_eq(Bytes::from_array(name[:]), b"alphabet")
  let entries : UInt64 = reader.read_into()
  let size : UInt64 = reader.read_into()
  let offset : UInt64 = reader.read_into()
  assert_eq((entries, size, offset), (20UL, 160UL, 512UL))
  let destination = @io.TarDataLayout::new()
  destination.set_block("extra", second)
  destination.set_block("alphabet", second)
  @io.read(@io.BufferReader::new(writer.get_buffer()), destination)
  assert_eq(destination.get_block("alphabet"), second)
  assert_eq(destination.get_block("z"), second)
  assert_eq(destination.get_block("\u{feff}entry"), first)
  assert_eq(destination.list(""), ["alphabet", "extra", "z", "\u{feff}entry"])
  let truncated = writer.get_buffer()[:20].to_owned()
  try {
    @io.read(@io.BufferReader::new(truncated), destination)
    fail("expected truncated buffer error")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
    error => raise error
  }
}

///|
test "shared regions keep mutable slots and byte names" {
  let regions = @io.SharedRegionRegister::new()
  let initial = regions.get_region(0)
  assert_true(initial.is_empty())
  assert_eq(initial.name.length(), @io.MAX_NAME_LENGTH + 1)
  assert_eq(initial.proj_id, 0)
  assert_eq(regions.find(""), 0)
  assert_eq(regions.find("missing"), @io.INVALID_REGION_ID)
  assert_eq(regions.register("first", 7), 0)
  assert_eq(initial.timestamp, 1UL)
  assert_eq(initial.proj_id, 7)
  assert_false(initial.is_empty())
  assert_eq(regions.register("second", 8), 1)
  assert_eq(regions.list(), [b"first", b"second"])
  initial.timestamp = 0UL
  assert_eq(regions.list(), [b"second"])
  assert_eq(regions.find("first"), 0)
  assert_eq(regions.register("replacement", 9), 0)
  assert_eq(initial.proj_id, 9)
  assert_eq(regions.find("first"), @io.INVALID_REGION_ID)
  let prefix = StringBuilder()
  for _ in 0..<253 {
    prefix.write_string("a")
  }
  let long_name = prefix.to_string() + "é"
  let long_name_id = regions.register(long_name, 10)
  assert_eq(long_name_id, 2)
  assert_eq(regions.find(prefix.to_string() + "ê"), 2)
  let stored = regions.get_region(2)
  assert_eq(stored.name[253], b'\xc3')
  assert_eq(stored.name[254], b'\x00')
  let listed_name = regions.list()[2]
  assert_eq(listed_name.length(), 254)
  assert_eq(listed_name[253], b'\xc3')
  assert_eq(regions.find_bytes(listed_name), long_name_id)
  assert_eq(regions.register("embedded\u0000suffix", 11), 3)
  assert_eq(regions.find("embedded\u0000different"), 3)
  assert_eq(regions.list()[3], b"embedded")
  assert_eq(@io.SharedRegionRegister::name(), "osrm-region")
}

///|
test "reused shared region keeps its name array" {
  let regions = @io.SharedRegionRegister::new()
  let id = regions.register("first", 7)
  assert_eq(id, 0)
  let region = regions.get_region(id)
  let name = region.name
  assert_eq(Bytes::from_array(name[:5]), b"first")
  region.timestamp = 0UL
  assert_eq(regions.register("second", 8), id)
  assert_eq(Bytes::from_array(name[:6]), b"second")
  assert_eq(name[6], b'\x00')
  region.timestamp = 0UL
  assert_eq(regions.register("x", 9), id)
  assert_eq(name[0], b'x')
  for index in 1..<name.length() {
    assert_eq(name[index], b'\x00')
  }
}

///|
test "shared region and key capacity exhaustion and reuse" {
  let regions = @io.SharedRegionRegister::new()
  for index in 0..<@io.MAX_SHARED_REGIONS {
    assert_eq(regions.register("region\{index}", 1), index.to_uint16())
  }
  assert_eq(regions.list().length(), @io.MAX_SHARED_REGIONS)
  try {
    let _ = regions.register("overflow", 1)
    fail("expected exhausted region error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(
        message, "No shared memory regions left. Could not register overflow.",
      )
    error => raise error
  }
  regions.get_region(255).timestamp = 0UL
  assert_eq(regions.register("reused", 9), 255)
  for index in 0..<@io.MAX_SHM_KEYS {
    assert_eq(regions.reserve_key(), index.to_uint16())
  }
  try {
    let _ = regions.reserve_key()
    fail("expected exhausted key error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Could not reserve a new SHM key. All keys are in use")
    error => raise error
  }
  regions.release_key(31)
  regions.release_key(7)
  assert_eq(regions.reserve_key(), 7)
  assert_eq(regions.reserve_key(), 31)
}
