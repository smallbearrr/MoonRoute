// MoonRoute infrastructure, no OSRM source.

///|
test "empty root table bytes" {
  let builder = Builder::new()
  builder.start_table()
  let root = builder.end_table()
  builder.finish(root)
  // The empty table has a four-byte table body and a four-byte vtable. The root offset is eight because the root pointer precedes both. The table points back four bytes to its vtable.
  let expected = Bytes::from_array(
    [
      b'\x08', b'\x00', b'\x00', b'\x00', b'\x04', b'\x00', b'\x04', b'\x00', b'\x04',
      b'\x00', b'\x00', b'\x00',
    ][:],
  )
  assert_eq(builder.finished_bytes(), expected)
}

///|
test "one byte root field bytes" {
  let builder = Builder::new()
  builder.start_table()
  builder.add_u8(0, b'\x07', b'\x00')
  let root = builder.end_table()
  builder.finish(root)
  // The table aligns its four-byte offset, then stores the byte at field offset seven. The root pointer lands on the aligned table after the vtable and two bytes of final padding.
  let expected = Bytes::from_array(
    [
      b'\x0c', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x06', b'\x00', b'\x08',
      b'\x00', b'\x07', b'\x00', b'\x06', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
      b'\x00', b'\x07',
    ][:],
  )
  assert_eq(builder.finished_bytes(), expected)
}

///|
test "string and unsigned root fields bytes" {
  let builder = Builder::new()
  let text = builder.create_string("x")
  builder.start_table()
  builder.add_u32(1, 42U, 0U)
  builder.add_offset(0, text)
  let root = builder.end_table()
  builder.finish(root)
  // The table vtable has length eight and object size twelve. Its two entries are four and eight bytes from the table start. The string offset is eight bytes forward from its slot.
  let expected = Bytes::from_array(
    [
      b'\x0c', b'\x00', b'\x00', b'\x00', b'\x08', b'\x00', b'\x0c', b'\x00', b'\x04',
      b'\x00', b'\x08', b'\x00', b'\x08', b'\x00', b'\x00', b'\x00', b'\x08', b'\x00',
      b'\x00', b'\x00', b'\x2a', b'\x00', b'\x00', b'\x00', b'\x01', b'\x00', b'\x00',
      b'\x00', b'x', b'\x00', b'\x00', b'\x00',
    ][:],
  )
  assert_eq(builder.finished_bytes(), expected)
  let table = root_table(builder.finished_bytes()[:])
  assert_eq(table.get_u32(1, 0U), 42U)
  assert_eq(table.get_string(0), Some("x"))
}

///|
test "defaults and forced default fields" {
  let ordinary = Builder::new()
  ordinary.start_table()
  ordinary.add_bool(0, false, false)
  let ordinary_root = ordinary.end_table()
  ordinary.finish(ordinary_root)
  let forced = Builder::new()
  forced.force_defaults(true)
  forced.start_table()
  forced.add_bool(0, false, false)
  let forced_root = forced.end_table()
  forced.finish(forced_root)
  assert_true(forced.finished_size() > ordinary.finished_size())
  let table = root_table(forced.finished_bytes()[:])
  assert_false(table.get_bool(0, true))
}

///|
test "scalar vector round trips" {
  let builder = Builder::new()
  let booleans = builder.create_vector_bool([true, false, true])
  let short_values = builder.create_vector_i16([-2, 5])
  let ushort_values = builder.create_vector_u16([3, 65530])
  let words = builder.create_vector_u32([7U, 4000000000U])
  let wide = builder.create_vector_u64([1UL, 9000000000UL])
  let singles = builder.create_vector_f32([1.25, -4.5])
  let doubles = builder.create_vector_f64([1.25, -4.5])
  builder.start_table()
  builder.add_offset(0, booleans)
  builder.add_offset(1, short_values)
  builder.add_offset(2, ushort_values)
  builder.add_offset(3, words)
  builder.add_offset(4, wide)
  builder.add_offset(5, singles)
  builder.add_offset(6, doubles)
  let root = builder.end_table()
  builder.finish(root)
  let table = root_table(builder.finished_bytes()[:])
  assert_eq(table.vector_bool(0), [true, false, true])
  assert_eq(table.vector_i16(1), [-2, 5])
  assert_eq(table.vector_u16(2), [3, 65530])
  assert_eq(table.vector_u32(3), [7U, 4000000000U])
  assert_eq(table.vector_u64(4), [1UL, 9000000000UL])
  assert_eq(table.vector_f32(5), [1.25, -4.5])
  assert_eq(table.vector_f64(6), [1.25, -4.5])
}

///|
test "empty string and empty vector round trip" {
  let builder = Builder::new()
  let empty_string = builder.create_string("")
  let empty_vector = builder.create_vector_bool([])
  builder.start_table()
  builder.add_offset(0, empty_string)
  builder.add_offset(1, empty_vector)
  let root = builder.end_table()
  builder.finish(root)
  let table = root_table(builder.finished_bytes()[:])
  assert_eq(table.get_string(0), Some(""))
  assert_eq(table.vector_len(1), 0)
  assert_eq(table.vector_bool(1), [])
}

///|
test "table vector and shared vtable round trip" {
  let builder = Builder::new()
  builder.start_table()
  let first = builder.end_table()
  builder.start_table()
  let second = builder.end_table()
  let objects = builder.create_vector_offsets([first, second])
  builder.start_table()
  builder.add_offset(0, objects)
  let root = builder.end_table()
  builder.finish(root)
  let table = root_table(builder.finished_bytes()[:])
  let items = table.vector_tables(0)
  assert_eq(items.length(), 2)
  assert_eq(items[0].get_u32(0, 17U), 17U)
  assert_eq(items[1].get_u32(0, 29U), 29U)
}

///|
test "shared vtable avoids a duplicate table description" {
  let builder = Builder::new()
  builder.start_table()
  let first = builder.end_table()
  builder.start_table()
  let second = builder.end_table()
  let objects = builder.create_vector_offsets([first, second])
  builder.start_table()
  builder.add_offset(0, objects)
  let root = builder.end_table()
  builder.finish(root)
  // Reusing the first four-byte vtable keeps this two-table buffer at forty-four bytes.
  assert_eq(builder.finished_size(), 44)
}

///|
test "wide scalar and struct alignment" {
  let builder = Builder::new()
  builder.start_table()
  builder.add_u64(0, 0x1122334455667788UL, 0UL)
  let root = builder.end_table()
  builder.finish(root)
  let table = root_table(builder.finished_bytes()[:])
  assert_eq(table.get_u64(0, 0UL), 0x1122334455667788UL)
  assert_eq(builder.finished_size() % 8, 0)
}

///|
test "malformed root offsets return read errors" {
  let short = Bytes::from_array([b'\x00', b'\x00'][:])
  let bad_root = Bytes::from_array([b'\x00', b'\x00', b'\x00', b'\x00'][:])
  let valid_builder = Builder::new()
  valid_builder.start_table()
  let valid_root = valid_builder.end_table()
  valid_builder.finish(valid_root)
  let truncated = valid_builder.finished_bytes()[:11].to_owned()
  let short_failed = try {
    let _ = root_table(short[:])
    false
  } catch {
    ReadError(_) => true
  }
  let offset_failed = try {
    let _ = root_table(bad_root[:])
    false
  } catch {
    ReadError(_) => true
  }
  let truncated_failed = try {
    let _ = root_table(truncated[:])
    false
  } catch {
    ReadError(_) => true
  }
  assert_true(short_failed)
  assert_true(offset_failed)
  assert_true(truncated_failed)
}

///|
test "fixed sequence scalar combinations round trip" {
  let mut seed = 0x12345678U
  for _ in 0..<24 {
    seed = seed * 1664525U + 1013904223U
    let word = seed
    let flag = (word & 1U) != 0U
    seed = seed * 1664525U + 1013904223U
    let short_value : Int16 = if (seed & 1U) == 0U { 123 } else { -321 }
    seed = seed * 1664525U + 1013904223U
    let wide_value = (seed.to_uint64() << 32) | (word ^ seed).to_uint64()
    let builder = Builder::new(initial_size=64)
    builder.start_table()
    builder.add_u32(0, word, 0U)
    builder.add_bool(1, flag, false)
    builder.add_i16(2, short_value, 0)
    builder.add_u64(3, wide_value, 0UL)
    let root = builder.end_table()
    builder.finish(root)
    let table = root_table(builder.finished_bytes()[:])
    assert_eq(table.get_u32(0, 0U), word)
    assert_eq(table.get_bool(1, false), flag)
    assert_eq(table.get_i16(2, 0), short_value)
    assert_eq(table.get_u64(3, 0UL), wide_value)
  }
}

///|
test "growth preserves offsets and finished snapshots" {
  let builder = Builder::new(initial_size=8)
  let text = builder.create_string("stable")
  let payload = Array::makei(10000, index => (index % 251).to_byte())
  let vector = builder.create_vector_u8(payload)
  builder.start_table()
  builder.add_offset(0, text)
  builder.add_offset(1, vector)
  let root = builder.end_table()
  builder.finish(root)
  let snapshot = builder.finished_bytes()
  let table = root_table(snapshot[:])
  assert_eq(table.get_string(0), Some("stable"))
  assert_eq(table.vector_u8(1), payload)
  builder.reset()
  let empty = builder.finished_bytes()
  assert_eq(empty.length(), 0)
  assert_true(snapshot.length() > 10000)
  let snapshot_again = root_table(snapshot[:])
  assert_eq(snapshot_again.get_string(0), Some("stable"))
}

///|
test "public data is the logical message snapshot" {
  let builder = Builder::new(initial_size=128)
  assert_eq(builder.data.length(), 0)
  let text = builder.create_string("logical")
  assert_eq(builder.data.length(), builder.finished_size())
  assert_eq(Bytes::from_array(builder.data[:]), builder.finished_bytes())
  builder.start_table()
  builder.add_offset(0, text)
  let root = builder.end_table()
  builder.finish(root)
  assert_eq(builder.data.length(), builder.finished_size())
  assert_eq(Bytes::from_array(builder.data[:]), builder.finished_bytes())
  let first = builder.finished_bytes()
  builder.finish(root)
  let repeated = builder.finished_bytes()
  assert_eq(root_table(first[:]).get_string(0), Some("logical"))
  assert_eq(root_table(repeated[:]).get_string(0), Some("logical"))
  builder.reset()
  assert_eq(builder.data.length(), 0)
  assert_eq(builder.finished_size(), 0)
}

///|
test "expanded scalar struct and nested table offsets" {
  let builder = Builder::new(initial_size=8)
  let payload = builder.create_vector_u8(
    Array::makei(2048, i => (i % 239).to_byte()),
  )
  let child_struct = Bytes::from_array(
    [b'\x11', b'\x22', b'\x33', b'\x44', b'\x55', b'\x66', b'\x77', b'\x88'][:],
  )
  builder.start_table()
  builder.add_u32(0, 0xfeedbeefU, 0U)
  builder.add_struct(1, child_struct[:], 4)
  let child = builder.end_table()
  builder.start_table()
  builder.add_offset(0, child)
  builder.add_offset(1, payload)
  builder.add_u64(2, 0x1122334455667788UL, 0UL)
  let root = builder.end_table()
  builder.finish(root)
  let table = root_table(builder.finished_bytes()[:])
  let nested = table.get_table(0).unwrap()
  assert_eq(nested.get_u32(0, 0U), 0xfeedbeefU)
  assert_eq(nested.get_struct_bytes(1, 8).unwrap(), child_struct)
  assert_eq(table.vector_u8(1), Array::makei(2048, i => (i % 239).to_byte()))
  assert_eq(table.get_u64(2, 0UL), 0x1122334455667788UL)
}

///|
test "vtable reuse and distinct vtables survive growth" {
  let build = fn(second_slot : Int32) {
    let builder = Builder::new(initial_size=8)
    let payload = builder.create_vector_u8(Array::make(1024, b'\x5a'))
    builder.start_table()
    builder.add_u32(0, 7U, 0U)
    let first = builder.end_table()
    builder.start_table()
    if second_slot == 0 {
      builder.add_u32(0, 9U, 0U)
    } else {
      builder.add_u32(1, 9U, 0U)
    }
    let second = builder.end_table()
    let tables = builder.create_vector_offsets([first, second])
    builder.start_table()
    builder.add_offset(0, tables)
    builder.add_offset(1, payload)
    let root = builder.end_table()
    builder.finish(root)
    (builder.finished_bytes(), builder.finished_size())
  }
  let (same_bytes, same_size) = build(0)
  let (distinct_bytes, distinct_size) = build(1)
  assert_true(distinct_size >= same_size)
  assert_true(same_bytes != distinct_bytes)
  let same = root_table(same_bytes[:])
  let same_tables = same.vector_tables(0)
  assert_eq(same_tables[0].get_u32(0, 0U), 7U)
  assert_eq(same_tables[1].get_u32(0, 0U), 9U)
  let distinct = root_table(distinct_bytes[:])
  let distinct_tables = distinct.vector_tables(0)
  assert_eq(distinct_tables[0].get_u32(0, 0U), 7U)
  assert_eq(distinct_tables[1].get_u32(1, 0U), 9U)
}

///|
test "text fixture is embedded for black box tests" {
  assert_true(flatbuffer_fixture.contains("FlatBuffer fixture"))
  assert_true(flatbuffer_fixture.contains("路线 🚲"))
}
