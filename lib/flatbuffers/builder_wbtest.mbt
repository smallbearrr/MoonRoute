// MoonRoute infrastructure, no OSRM source.

///|
test "replacement data controls length alignment and vector input" {
  let builder = Builder::new()
  let _ = builder.create_string("discard")
  let replacement : Array[Byte] = [1, 2, 3]
  builder.data = replacement
  assert_eq(builder.finished_size(), 3)
  assert_eq(builder.finished_bytes(), b"\x01\x02\x03")
  let vector = builder.create_vector_u8(replacement)
  assert_eq(vector.pos, 12U)
  assert_true(physical_equal(builder.data, replacement))
  assert_eq(
    builder.finished_bytes(),
    b"\x03\x00\x00\x00\x01\x02\x03\x00\x00\x01\x02\x03",
  )
  builder.start_table()
  builder.add_offset(0, vector)
  builder.finish(builder.end_table())
  assert_eq(root_table(builder.finished_bytes()[:]).vector_u8(0), [1, 2, 3])
}

///|
test "geometric growth copies a bounded amount at three scales" {
  for size in [1024, 10000, 100000] {
    let builder = Builder::new(initial_size=8)
    let compact = Builder::new_compact(initial_size=8)
    for writer in [builder, compact] {
      let vector = writer.create_vector_u8(Array::make(size, b'\x2a'))
      writer.start_table()
      writer.add_offset(0, vector)
      let root = writer.end_table()
      writer.finish(root)
    }
    let message_size = builder.finished_size()
    assert_eq(builder.data.length(), message_size)
    assert_true(compact.expansion_count > 0)
    assert_true(compact.moved_bytes < compact.storage.length().to_int64())
    assert_true(compact.storage.length() < message_size * 2)
    assert_eq(builder.finished_bytes(), compact.finished_bytes())
    assert_eq(root_table(builder.finished_bytes()[:]).vector_len(0), size)
  }
}

///|
test "growth saturates before signed capacity wraps" {
  assert_eq(growth_capacity(3, 10), 12)
  assert_eq(growth_capacity(0x3fff_ffff, 0x4000_0000), 0x7fff_fffe)
  assert_eq(growth_capacity(0x4000_0000, 0x4000_0001), 0x7fff_ffff)
  assert_eq(growth_capacity(1, 0x7fff_ffff), 0x7fff_ffff)
}

///|
test "vector payload sizes reject overflow before allocation" {
  assert_eq(vector_byte_count(0x4000_0001, 4), None)
  assert_eq(vector_byte_count(0x1fff_ffff, 4), Some(0x7fff_fffc))
  assert_eq(vector_byte_count(-1, 1), None)
  assert_eq(vector_byte_count(0, 8), Some(0))
}

///|
test "shared and distinct table descriptions use signed relative offsets" {
  let build = fn(builder : Builder) -> Bytes raise {
    let offsets = []
    for slot in [1, 1, 2] {
      builder.start_table()
      builder.add_u32(0, 17U, 0U)
      builder.add_u32(slot, 29U, 0U)
      offsets.push(builder.end_table())
    }
    let objects = builder.create_vector_offsets(offsets)
    builder.start_table()
    builder.add_offset(0, objects)
    builder.finish(builder.end_table())
    let bytes = builder.finished_bytes()
    let tables = root_table(bytes[:]).vector_tables(0)
    assert_eq(tables.length(), 3)
    let delta = fn(index : Int32) {
      read_u32(bytes[:], tables[index].at).reinterpret_as_int()
    }
    assert_eq(delta(0), 8)
    assert_true(delta(1) < 0)
    assert_eq(tables[0].at - delta(0), tables[1].at - delta(1))
    assert_eq(delta(2), 10)
    assert_eq(tables[1].get_u32(1, 0U), 29U)
    assert_eq(tables[2].get_u32(1, 0U), 0U)
    assert_eq(tables[2].get_u32(2, 0U), 29U)
    bytes
  }
  assert_eq(build(Builder::new()), build(Builder::new_compact(initial_size=1)))
}

///|
test "initial capacities and compact reset" {
  assert_eq(Builder::new(initial_size=23).data.capacity(), 23)
  assert_eq(Builder::new_compact().storage.length(), 64)
  assert_eq(Builder::new_compact(initial_size=0).storage.length(), 64)
  assert_eq(Builder::new_compact(initial_size=-1).storage.length(), 64)
  let builder = Builder::new_compact(initial_size=3)
  assert_eq(builder.storage.length(), 3)
  let _ = builder.create_string("abc")
  let storage = builder.storage
  assert_true(builder.expansion_count > 0)
  builder.reset()
  assert_true(physical_equal(storage, builder.storage))
  assert_eq(builder.cursor, storage.length())
  assert_eq(builder.expansion_count, 0)
  assert_eq(builder.moved_bytes, 0L)
}

///|
fn build_table_batch(builder : Builder, count : Int32) -> Bytes {
  let vector = builder.create_vector_u8(Array::make(count, b'\x2a'))
  let children : Array[Offset] = Array(capacity=count)
  for i in 0..<count {
    builder.start_table()
    builder.add_u32(0, i.reinterpret_as_uint() + 1, 0U)
    builder.add_u32(1, 42U, 0U)
    children.push(builder.end_table())
  }
  let objects = builder.create_vector_offsets(children)
  builder.start_table()
  builder.add_offset(0, vector)
  builder.add_offset(1, objects)
  builder.finish(builder.end_table())
  builder.finished_bytes()
}

///|
fn measure_table_batch(count : Int32, round : Int32) -> UInt32 raise {
  let cpu_start = @sys.spmd_cpu_time_microseconds()
  let start = @bench.monotonic_clock_start()
  let builder = Builder::new_compact(initial_size=1)
  let data = builder.data
  let snapshot = build_table_batch(builder, count)
  let size = builder.finished_size()
  let wall_us = @bench.monotonic_clock_end(start)
  let cpu_end = @sys.spmd_cpu_time_microseconds()
  let cpu_us = match (cpu_start, cpu_end) {
    (Some(before), Some(after)) => (after - before).to_string()
    _ => "unavailable"
  }
  // Check the complete snapshot outside the timed construction interval.
  let mut checksum = 2166136261U
  for byte in snapshot {
    checksum = (checksum ^ byte.to_uint()) * 16777619U
  }
  assert_true(physical_equal(data, builder.data))
  assert_eq(data.length(), 0)
  assert_eq(builder.vtables.length(), 1)
  assert_eq(size, count * 17 + 32)
  assert_eq(snapshot.length(), size)
  // All writes are aligned here. Each output byte is copied in once,
  // including the vector and the one shared vtable. Each table's initial
  // zero offset is overwritten once. Reallocation moves the live suffix.
  let writes = size + 4 * (count + 1)
  let copied = builder.moved_bytes + (writes + snapshot.length()).to_int64()
  let capacity = builder.storage.length()
  assert_true(builder.expansion_count > 1)
  assert_true(capacity >= size && capacity < size * 2)
  assert_true(copied < 5L * size.to_int64())
  println(
    "scale=\{count} round=\{round} wall_us=\{wall_us} cpu_us=\{cpu_us} bytes=\{size} growths=\{builder.expansion_count} moved=\{builder.moved_bytes} peak=\{capacity} copied=\{copied} checksum=\{checksum}",
  )
  let root = root_table(snapshot[:])
  assert_eq(root.vector_len(0), count)
  assert_eq(root.vector_len(1), count)
  let items = root.vector_tables(1)
  assert_eq(items[0].get_u32(0, 0U), 1U)
  assert_eq(items[count - 1].get_u32(0, 0U), count.reinterpret_as_uint())
  assert_eq(items[count - 1].get_u32(1, 0U), 42U)
  checksum
}

///|
test "compact copies include every small field, backpatch, growth and snapshot" {
  for count in [1000, 10000, 100000] {
    let checksum = measure_table_batch(count, 1)
    for round in 2..<=3 {
      assert_eq(measure_table_batch(count, round), checksum)
    }
  }
}
