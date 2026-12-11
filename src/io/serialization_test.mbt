// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/storage/serialization.cpp, include/storage/serialization.hpp, unit_tests/util/serialization.cpp, include/util/serialization.hpp

///|
test "unit_tests/storage/serialization.cpp::serialization/pack_test" {
  let values : Array[Bool] = [
    false, false, true, false, true, true, true, false, false, true, false, true,
    false, true,
  ]
  assert_eq(pack_bits(values, 0, 8), 0x74UL)
  assert_eq(pack_bits(values, 5, 7), 0x53UL)
  assert_eq(pack_bits(values, 6, 8), 0xa9UL)
  assert_eq(pack_bits(values, 11, 1), 0x01UL)
}

///|
test "unit_tests/storage/serialization.cpp::serialization/unpack_test" {
  let values : Array[Bool] = Array::make(14, false)
  let expected : Array[Bool] = [
    false, false, true, false, true, true, true, false, false, true, false, true,
    false, true,
  ]
  unpack_bits(values, 0, 8, 0x74UL)
  unpack_bits(values, 5, 7, 0x53UL)
  unpack_bits(values, 6, 8, 0xa9UL)
  unpack_bits(values, 11, 1, 0x01UL)
  assert_eq(values, expected)
}

///|
test "unit_tests/storage/serialization.cpp::serialization/vector_view_pack_test" {
  let sample = "01101000101100111110010110000101101111001011010011" +
    "11001001010001100000111110100100011100011001010001" +
    "11111100010101110111001101111000101111010011101000"
  let values = Array::makei(150, index => sample[index] == '1')
  let packed = [
    pack_bits(values, 0, 64),
    pack_bits(values, 64, 64),
    pack_bits(values, 128, 22),
  ]
  let view = @base.PackedBoolVectorView::new(packed, values.length())
  for index in 0..<values.length() {
    assert_eq(view.at(index), values[index])
  }
}

///|
test "unit_tests/storage/serialization.cpp::serialization/buffer_serialize_map" {
  let values : @sorted_map.SortedMap[DataLayoutName, Int32] = @sorted_map.SortedMap([
      (DataLayoutName("foo"), 1),
      (DataLayoutName("barrrr"), 2),
      (DataLayoutName("bal"), 3),
      (DataLayoutName("bazbar"), 4),
      (DataLayoutName("foofofofo"), 5),
    ],
  )
  let writer = BufferWriter::new()
  write_buffer_map(
    writer,
    values,
    write_key=(buf, key) => write_buffer_string(buf, key.0),
    write_value=(buf, value) => buf.write_from(value),
  )
  let reader = BufferReader::new(writer.get_buffer())
  assert_eq(reader.read_element_count64(), 5UL)
  for expected in ["bal", "barrrr", "bazbar", "foo", "foofofofo"] {
    assert_eq(read_buffer_string(reader), expected)
    let value : Int32 = reader.read_into()
    assert_eq(value, values[DataLayoutName(expected)])
  }

  let result : @sorted_map.SortedMap[DataLayoutName, Int32] = @sorted_map.SortedMap::new()
  read_buffer_map(
    BufferReader::new(writer.get_buffer()),
    result,
    read_key=buf => DataLayoutName(read_buffer_string(buf)),
    read_value=buf => buf.read_into(),
  )
  for key, value in values.iter2() {
    assert_eq(result.get(key), Some(value))
  }
}

///|
test "buffer map reads preserve existing keys and the first new value" {
  let writer = BufferWriter::new()
  writer.write_element_count64(3UL)
  for (key, value) in [(1, b"old"), (2, b"\x00\xff"), (2, b"later")] {
    writer.write_from(key)
    write_buffer_bytes(writer, value)
  }
  let result : @sorted_map.SortedMap[Int32, Bytes] = @sorted_map.SortedMap([
    (1, b"existing"),
  ])
  let reader = BufferReader::new(writer.get_buffer())
  read_buffer_map(
    reader,
    result,
    read_key=buf => buf.read_into(),
    read_value=read_buffer_bytes,
  )
  assert_eq(result.get(1), Some(b"existing"))
  assert_eq(result.get(2), Some(b"\x00\xff"))
  assert_eq(reader.get_position(), writer.get_buffer().length())
}

///|
test "buffer serialization round-trips a contiguous data layout" {
  let source = @io.ContiguousDataLayout::new()
  let block = @io.Block::new(3UL, 12UL, 64UL)
  source.set_block("edges", block)
  let writer = @io.BufferWriter::new()
  @io.write(writer, source)

  let reader = @io.BufferReader::new(writer.get_buffer())
  assert_eq(reader.read_element_count64(), 1UL)
  assert_eq(@io.read_buffer_string(reader), "edges")
  let num_entries : UInt64 = reader.read_into()
  let byte_size : UInt64 = reader.read_into()
  let offset : UInt64 = reader.read_into()
  assert_eq(@io.Block::new(num_entries, byte_size, offset), block)

  let target = @io.ContiguousDataLayout::new()
  @io.read(@io.BufferReader::new(writer.get_buffer()), target)
  assert_eq(target.list(""), ["edges"])
  assert_eq(target.get_block("edges"), block)
}

///|
test "unit_tests/storage/serialization.cpp::serialization/tar_serialize_bool_vector" {
  let samples : Array[Array[Bool]] = [
    [],
    [false],
    [true, true, true],
    [true, true, false, false, true, true, false, false],
    [true, true, false, false, true, true, false, false, true],
  ]
  let path = "serialization_bool_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for values in samples {
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_bool_vector(writer, "my_boolean_vector", values[:])
    writer.finish()
    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result : Array[Bool] = []
    read_bool_vector(reader, "my_boolean_vector", result)
    assert_eq(result, values)
    reader.close()
  }
}

///|
test "unit_tests/storage/serialization.cpp::serialization/tar_serialize_int_vector" {
  let samples : Array[Array[Int32]] = [
    [],
    [0],
    [1, -2, 3],
    [4, -5, 6, -7, 8, -9, 10, -11],
    [-12, 13, -14, 15, -16, 17, -18, 19, -20],
  ]
  let path = "serialization_int_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for values in samples {
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_tar_array(writer, "my_int_vector", values)
    writer.finish()
    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result : Array[Int32] = []
    read_tar_array(reader, "my_int_vector", result)
    assert_eq(result, values)
    reader.close()
  }
}

///|
test "unit_tests/util/serialization.cpp::serialization/tar_serialize_range_table" {
  let data : Array[Array[UInt32]] = [
    [0U, 10U, 24U, 100U, 2U, 100U],
    [1U, 12U, 15U],
    [10U, 10U, 10U],
  ]
  let path = "serialization_range_table_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for lengths in data {
    let reference = @ds.RangeTable::new(lengths[:], block_size=16)
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_range_table(writer, "my_range_table", reference)
    writer.finish()

    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result = read_range_table(reader, "my_range_table", block_size=16)
    for index in 0..<lengths.length() {
      let expected = reference.get_range(index.to_uint())
      let actual = result.get_range(index.to_uint())
      assert_eq(actual.front(), expected.front())
      assert_eq(actual.back(), expected.back())
    }
    reader.close()
  }
}

///|
test "unit_tests/util/serialization.cpp::serialization/tar_serialize_packed_vector" {
  let data : Array[Array[UInt64]] = [
    [
      1597322404UL, 1939964443UL, 2112255763UL, 1432114613UL, 1067854538UL, 352118606UL,
      1782436840UL, 1909002904UL, 165344818UL,
    ],
    [0UL, 1UL, 2UL, 3UL],
  ]
  let path = "serialization_packed_vector_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for values in data {
    let reference : @ds.PackedVector[UInt64] = @ds.PackedVector::from_array(
      width=33,
      values[:],
    )
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_packed_vector(writer, "my_packed_vector", reference)
    writer.finish()

    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result : @ds.PackedVector[UInt64] = read_packed_vector(
      reader,
      "my_packed_vector",
      width=33,
    )
    assert_eq(result.size(), reference.size())
    for index in 0..<reference.size() {
      assert_eq(result.get(index), reference.get(index))
    }
    reader.close()
  }
}

///|
test "unit_tests/util/serialization.cpp::serialization/tar_serialize_variable_indexed_data" {
  let offset_data : Array[Array[UInt32]] = [
    [5U, 8U, 8U],
    [
      0U, 1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U, 12U, 13U, 14U, 15U, 16U,
      17U,
    ],
    [0U, 1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U, 12U, 13U, 14U, 15U],
  ]
  let char_data : Array[String] = [
    "HalloFoo", "ABCDEFGHIJKLMNOPQR", "ABCDEFGHIJKLMNOP",
  ]
  let path = "serialization_indexed_data_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for sample_index in 0..<offset_data.length() {
    let offsets = offset_data[sample_index]
    let bytes = @utf8.encode(char_data[sample_index]).to_array()
    let indexed = @ds.IndexedData::new(offsets[:], bytes[:])
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_indexed_data(writer, "my_indexed_data", indexed)
    writer.finish()

    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result = read_indexed_data(reader, "my_indexed_data")
    for index in 0..<(offsets.length() - 1) {
      assert_eq(indexed.at(index.to_uint()), result.at(index.to_uint()))
    }
    reader.close()
  }
}

///|
test "dynamic graph archive preserves node edge slots and native padding" {
  let graph : @ds.DynamicGraph[UInt64] = @ds.DynamicGraph::from_edges(
    2U,
    [
      @ds.InputEdge::{ source: 1U, target: 0U, data: 0x1122334455667788UL, },
      @ds.InputEdge::{ source: 0U, target: 1U, data: 0x8877665544332211UL, },
    ][:],
  )
  graph.node_array[0].first_edge = 1
  graph.node_array[1].first_edge = 0
  graph.node_array[0].edges = 1
  graph.node_array[1].edges = 1
  graph.edge_list[0].target = 0U
  graph.edge_list[1].target = 1U
  let path = "serialization_dynamic_graph_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = TarFileWriter::new(path, GenerateFingerprint)
  write_dynamic_graph(
    writer,
    "graph",
    graph,
    value => encode_test_uint64(value),
    8,
  )
  writer.finish()

  let reader = TarFileReader::new(path, VerifyFingerprint)
  assert_eq(reader.read_entry_bytes("graph/edge_list").length(), 32)
  let restored : @ds.DynamicGraph[UInt64] = read_dynamic_graph(
    reader,
    "graph",
    bytes => decode_test_uint64(bytes),
    8,
  )
  assert_eq(restored.begin_edges(0U), 1)
  assert_eq(restored.begin_edges(1U), 0)
  assert_eq(restored.get_out_degree(0U), 1)
  assert_eq(restored.get_out_degree(1U), 1)
  assert_eq(restored.get_target(1U), 1U)
  assert_eq(restored.get_target(0U), 0U)
  assert_eq(restored.get_edge_data(0U), 0x8877665544332211UL)
  assert_eq(restored.get_edge_data(1U), 0x1122334455667788UL)
  reader.close()
}

///|
fn decode_test_uint64(bytes : BytesView) -> UInt64 {
  let mut value = 0UL
  for index, byte in bytes {
    value = value | (byte.to_uint64() << (index * 8))
  }
  value
}

///|
fn encode_test_uint64(value : UInt64) -> Array[Byte] {
  Array::makei(8, index => ((value >> (index * 8)) & 255UL).to_byte())
}

///|
test "indexed data view reads into caller-owned buffers" {
  let path = "serialization_indexed_view_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let source = @ds.IndexedData::new([0U, 3U], @utf8.encode("Foo").to_array()[:])
  let writer = TarFileWriter::new(path, GenerateFingerprint)
  write_indexed_data(writer, "indexed", source)
  writer.finish()

  let shared_blocks : Array[@ds.BlockReference] = [
    { offset: 0U, descriptor: 0U, },
  ]
  let shared_values : Array[Byte] = [0, 0, 0, 0]
  let blocks = @base.VectorView::new(shared_blocks)
  let values = @base.VectorView::new(shared_values)
  let reader = TarFileReader::new(path, VerifyFingerprint)
  let restored = read_indexed_data_view(reader, "indexed", blocks, values)
  assert_eq(restored.at(0U), @utf8.encode("Foo"))
  assert_eq(shared_values[0], 3)
  assert_eq(shared_values[1:], @utf8.encode("Foo").to_array())
  assert_eq(shared_blocks[0].offset, 0U)
  assert_eq(shared_blocks[0].descriptor, 1U)
  reader.close()
}

///|
test "unit_tests/storage/serialization.cpp::serialization/tar_serialize_unsigned_vector" {
  let samples : Array[Array[UInt32]] = [
    [],
    [0U],
    [1U, 2U, 3U],
    [4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U],
    [12U, 13U, 14U, 15U, 16U, 17U, 18U, 19U, 20U],
  ]
  let path = "serialization_unsigned_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for values in samples {
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_tar_array(writer, "my_unsigned_vector", values)
    writer.finish()
    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result : Array[UInt32] = []
    read_tar_array(reader, "my_unsigned_vector", result)
    assert_eq(result, values)
    reader.close()
  }
}

///|
test "unit_tests/storage/serialization.cpp::serialization/tar_serialize_deallocting_vector" {
  let samples : Array[Array[UInt32]] = [
    [],
    [0U],
    [1U, 2U, 3U],
    [4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U],
    [12U, 13U, 14U, 15U, 16U, 17U, 18U, 19U, 20U],
  ]
  let path = "serialization_deallocating_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for values in samples {
    let source : @ds.DeallocatingVector[UInt32] = @ds.DeallocatingVector::new()
    source.append_view(values[:])
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    write_deallocating_vector(writer, "my_unsigned_vector", source)
    writer.finish()
    let reader = TarFileReader::new(path, VerifyFingerprint)
    let result : Array[UInt32] = []
    read_tar_array(reader, "my_unsigned_vector", result)
    assert_eq(result, values)
    reader.close()

    let reader = TarFileReader::new(path, VerifyFingerprint)
    let deallocating_result : @ds.DeallocatingVector[UInt32] = @ds.DeallocatingVector::new()
    read_tar_deallocating_vector(
      reader, "my_unsigned_vector", deallocating_result,
    )
    assert_eq(deallocating_result.size(), values.length())
    for index in 0..<values.length() {
      assert_eq(deallocating_result[index], values[index])
    }
    reader.close()
  }
}

///|
test "tar serialization uses the same layout for arrays and views" {
  let path = "serialization_views_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let source = @base.VectorView::new([99, 10, 20, 99], offset=1, length=2)
  let bits = Array::makei(70, index => index % 3 == 0)
  let writer = TarFileWriter::new(path, GenerateFingerprint)
  write_tar_vector_view(writer, "view", source)
  write_bool_vector(writer, "bool_array", bits[:])
  write_tar_string(writer, "text", "桥\u0000")
  write_tar_bytes(writer, "bytes", b"\x00\xff")
  writer.finish()

  let reader = TarFileReader::new(path, VerifyFingerprint)
  defer reader.close()
  let target = [99, 0, 0, 99]
  let target_view = @base.VectorView::new(target, offset=1)
  read_tar_vector_view(reader, "view", target_view)
  assert_eq(target_view.size(), 2)
  assert_eq(target, [99, 10, 20, 99])
  let words = [1UL, 0UL]
  let packed_view = @base.PackedBoolVectorView::new(words, 71, bit_offset=1)
  read_packed_bool_vector_view(reader, "bool_array", packed_view)
  assert_eq(packed_view.size(), bits.length())
  assert_eq(words[0] & 1UL, 1UL)
  for index, bit in bits {
    assert_eq(packed_view.at(index), bit)
  }
  assert_eq(read_tar_string(reader, "text"), "桥\u0000")
  assert_eq(read_tar_bytes(reader, "bytes"), b"\x00\xff")

  let packed_path = "serialization_packed_view_test.tmp"
  defer (@sys.fileio_remove(packed_path) catch { _ => () })
  let packed_writer = TarFileWriter::new(packed_path, GenerateFingerprint)
  write_packed_bool_vector_view(packed_writer, "bool_view", packed_view)
  packed_writer.finish()
  let packed_reader = TarFileReader::new(packed_path, VerifyFingerprint)
  defer packed_reader.close()
  let decoded = []
  read_bool_vector(packed_reader, "bool_view", decoded)
  assert_eq(decoded, bits)
}
