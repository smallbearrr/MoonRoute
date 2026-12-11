// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/indexed_data.hpp, include/util/packed_vector.hpp, include/util/range_table.hpp

///|
fn decode_archive_word(bytes : BytesView) -> UInt64 {
  let mut word = 0UL
  for index, byte in bytes {
    word = word | (byte.to_uint64() << (index * 8))
  }
  word
}

///|
test "compact data TAR entries and round trip" {
  let entries : Map[String, Bytes] = Map([])
  let write_bytes = fn(name, bytes : Bytes) raise { entries[name] = bytes }
  let writer : @ds.ArchiveWriter = {
    write_bytes,
    write_words32: (name, words) => {
      let entry = @buffer.Buffer()
      for word in words {
        entry.write_uint_le(word)
      }
      write_bytes(name, entry.to_bytes())
    },
    write_words64: (name, words) => {
      let entry = @buffer.Buffer()
      for word in words {
        entry.write_uint64_le(word)
      }
      write_bytes(name, entry.to_bytes())
    },
  }
  let variable = @ds.IndexedData::new([0U, 1U, 3U], [255, 97, 98], block_size=1)
  let fixed = @ds.IndexedData::new(
    [0U, 1U, 3U],
    [255, 97, 98],
    block_size=1,
    variable=false,
  )
  variable.write(writer, "variable")
  fixed.view().write(writer, "fixed")
  let vector : @ds.PackedVector[Int32] = @ds.PackedVector::new(width=8)
  vector.reserve(128)
  vector.push_back(42)
  vector.write(writer, "vector")
  let range = @ds.RangeTable::new([7U, 9U], block_size=1)
  range.write(writer, "range")
  let zero_width = @ds.RangeTable::new([7U, 9U], block_size=0)
  zero_width.write(writer, "zero_width")
  let empty_zero_width = @ds.RangeTable::default(block_size=0)
  empty_zero_width.write(writer, "empty_zero_width")
  let empty_range = @ds.RangeTable::default()
  empty_range.write(writer, "empty_range")
  let read_bytes = fn(name : String) -> Bytes raise {
    guard entries.get(name) is Some(bytes) else {
      fail("missing TAR entry \{name}")
    }
    bytes
  }
  let reader : @ds.ArchiveReader = {
    read_bytes,
    read_words32: (name, count) => {
      let bytes = read_bytes(name)
      assert_eq(bytes.length(), count * 4)
      Array::makei(count, i => {
        decode_archive_word(bytes[i * 4:i * 4 + 4]).to_uint()
      })
    },
    read_words64: (name, count) => {
      let bytes = read_bytes(name)
      assert_eq(bytes.length(), count * 8)
      Array::makei(count, i => decode_archive_word(bytes[i * 8:i * 8 + 8]))
    },
  }
  let read_count = fn(name : String) -> UInt64 raise {
    let words = (reader.read_words64)(name + ".meta", 1)
    words[0]
  }
  assert_eq(read_count("variable/blocks"), 1UL)
  assert_eq(read_bytes("variable/blocks"), b"\x00\x00\x00\x00\x01\x00\x00\x00")
  assert_eq(read_bytes("fixed/blocks"), b"\x00\x00\x00\x00")
  assert_eq(read_bytes("fixed/values"), b"\x01\xffab")
  let restored = @ds.IndexedData::read(reader, "variable", block_size=1)
  assert_eq(restored.at(0U), b"\xff")
  assert_eq(restored.at(1U), b"ab")
  let fixed_restored = @ds.IndexedDataView::read(
    reader,
    "fixed",
    block_size=1,
    variable=false,
  )
  assert_eq(fixed_restored.at(0U), b"\xff")
  assert_eq(fixed_restored.at(1U), b"ab")
  assert_eq(read_count("vector/packed"), 8UL)
  let vector_restored : @ds.PackedVector[Int32] = @ds.PackedVector::read(
    reader,
    "vector",
    width=8,
  )
  assert_eq(vector_restored.size(), 1)
  assert_eq(vector_restored[0], 42)
  assert_eq(read_count("range/diff_blocks"), 2UL)
  assert_eq(read_bytes("range/diff_blocks"), b"\x07\x00")
  let range_restored = @ds.RangeTable::read(reader, "range", block_size=1)
  assert_eq(range_restored.get_range(1U).front(), 7U)
  assert_eq(range_restored.get_range(1U).back() + 1U, 16U)
  assert_eq(read_count("zero_width/diff_blocks"), 3UL)
  assert_eq(read_bytes("zero_width/diff_blocks"), b"")
  let zero_restored = @ds.RangeTable::read(reader, "zero_width", block_size=0)
  assert_eq(zero_restored.get_range(1U).front(), 7U)
  assert_eq(zero_restored.get_range(1U).back() + 1U, 16U)
  assert_eq(read_count("empty_range/diff_blocks"), 0UL)
  assert_eq(read_count("empty_zero_width/diff_blocks"), 0UL)
  assert_eq(read_bytes("empty_zero_width/diff_blocks"), b"")
  let empty_zero_restored = @ds.RangeTable::read(
    reader,
    "empty_zero_width",
    block_size=0,
  )
  assert_eq(empty_zero_restored.block_size(), 0)
}
