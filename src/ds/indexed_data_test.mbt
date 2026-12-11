// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/indexed_data.cpp

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_variable_group_block_bitops" {
  let block = @ds.VariableGroupBlock::new()
  assert_eq(block.sum2bits(0xe4U), 6U)
  assert_eq(block.sum2bits(0x11111111U), 8U)
  assert_eq(block.sum2bits(0x55555555U), 16U)
  assert_eq(block.sum2bits(0xffffffffU), 48U)
  assert_eq(block.log256(0U), 0U)
  assert_eq(block.log256(1U), 1U)
  assert_eq(block.log256(255U), 1U)
  assert_eq(block.log256(256U), 2U)
  assert_eq(block.log256(1024U), 2U)
  assert_eq(block.log256(16777215U), 3U)
}

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_group_blocks_with_different_sizes" {
  let strings = [
    "", "A", "bb", "ccc", "dDDd", "E", "ff", "ggg", "hhhh", "I", "jj", "", "kkk",
    "llll", "M", "nn", "ooo", "pppp", "q", "r", "S", "T", "", "u", "V", "W", "X",
    "Y", "Z", "", "", "", "", "", "", "0", "",
  ]
  let bytes : Array[Byte] = []
  let offsets : Array[UInt32] = [0U]
  for value in strings {
    for byte in @utf8.encode(value) {
      bytes.push(byte)
    }
    offsets.push(bytes.length().to_uint())
  }
  for variable in [true, false] {
    for block_size in (if variable { [0, 1, 16] } else { [0, 1, 16, 32, 128] }) {
      let indexed = @ds.IndexedData::new(offsets, bytes, block_size~, variable~) catch {
        _ => panic()
      }
      for index, expected in strings {
        assert_eq(indexed.at(index.to_uint()), @utf8.encode(expected))
      }
    }
  }
}

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_1001_pandas" {
  let data : Array[Byte] = []
  for _ in 0..<1001 {
    data.push(240)
    data.push(159)
    data.push(144)
    data.push(188)
  }
  let indexed = @ds.IndexedData::new([0U, 4000U, 4004U], data) catch {
    _ => panic()
  }
  let expected : StringBuilder = StringBuilder::new()
  for _ in 0..<1000 {
    expected.write_string("🐼")
  }
  assert_eq(indexed.at(0U), @utf8.encode(expected.to_string()))
  assert_eq(indexed.at(1U), @utf8.encode("🐼"))
}

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_different_sizes" {
  let canoe : Array[Byte] = [240, 159, 155, 182]
  for number in 0..<256 {
    let data : Array[Byte] = []
    let offsets : Array[UInt32] = [0U]
    for _ in 0..<number {
      for byte in canoe {
        data.push(byte)
      }
      offsets.push(data.length().to_uint())
    }
    let variable = @ds.IndexedData::new(offsets, data, variable=true) catch {
      _ => panic()
    }
    let fixed = @ds.IndexedData::new(offsets, data, variable=false) catch {
      _ => panic()
    }
    assert_eq(variable.empty(), number == 0)
    assert_eq(fixed.empty(), number == 0)
    for index in 0..<number {
      assert_eq(variable.at(index.to_uint()), @utf8.encode("🛶"))
      assert_eq(fixed.at(index.to_uint()), @utf8.encode("🛶"))
    }
  }
}

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_max_size" {
  let data : Array[Byte] = Array::make(0x1000000, 35UL.to_byte())
  let too_large = try {
    let _ = @ds.IndexedData::new([0U, 0x1000000U], data)
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(too_large)
  let variable = @ds.IndexedData::new([0U, 0xffffffU], data) catch {
    _ => panic()
  }
  assert_eq(variable.at(0U), Bytes::make(0xffffff, b'#'))
  let fixed_too_large = try {
    let _ = @ds.IndexedData::new([0U, 256U], data, variable=false)
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(fixed_too_large)
  let fixed = @ds.IndexedData::new([0U, 255U], data, variable=false) catch {
    _ => panic()
  }
  assert_eq(fixed.at(0U), Bytes::make(255, b'#'))
}

///|
test "unit_tests/util/indexed_data.cpp::indexed_data/check_string_view" {
  let indexed = @ds.IndexedData::new([0U, 5U, 11U, 15U], [
    104, 101, 108, 108, 111, 115, 116, 114, 105, 110, 103, 118, 105, 101, 119,
  ]) catch {
    _ => panic()
  }
  assert_eq(indexed.at(0U), @utf8.encode("hello"))
  assert_eq(indexed.at(1U), @utf8.encode("string"))
  assert_eq(indexed.at(2U), @utf8.encode("view"))
  let first : ArrayView[Byte] = indexed.at_view(0U)
  let second : ArrayView[Byte] = indexed.at_view(1U)
  let third : ArrayView[Byte] = indexed.at_view(2U)
  assert_eq(Bytes::from_array(first), b"hello")
  assert_eq(Bytes::from_array(second), b"string")
  assert_eq(Bytes::from_array(third), b"view")
}

///|
test "indexed data policies and shared blocks" {
  let variable = @ds.VariableGroupBlock::new(block_size=1)
  let fixed = @ds.FixedGroupBlock::new(block_size=1)
  let offsets = [0U, 1U]
  assert_eq(variable.block_size(), 1)
  assert_eq(fixed.block_size(), 1)
  let (reference, next_offset) = variable.write_block_reference(
    offsets, 0, 1, 0UL,
  )
  assert_eq(next_offset, 1UL)
  assert_eq(reference.offset, 0U)
  assert_eq(reference.descriptor, 1U)
  let values = variable.write_block_prefix(offsets, 0, 1)
  assert_eq(Bytes::from_array(values), b"\x01")
  values.push(b'h')
  assert_eq(variable.read_refrenced_block(reference, 0U, values, 2), (1, 2))
  let blocks = [reference]
  let encoded_view = @ds.IndexedDataView::new(blocks, values, block_size=1)
  assert_eq(encoded_view.at(0U), b"h")
  let borrowed = encoded_view.at_view(0U)
  let owned = encoded_view.at(0U)
  values[1] = b'j'
  assert_eq(encoded_view.at(0U), b"j")
  assert_eq(borrowed[0], b'j')
  assert_eq(owned, b"h")
  blocks[0] = @ds.BlockReference::{ offset: 0U, descriptor: 0U, }
  assert_eq(encoded_view.at(0U), b"")

  let (fixed_reference, fixed_next) = fixed.write_block_reference(0UL)
  assert_eq(fixed_next, 1UL)
  let fixed_values = fixed.write_block_prefix(offsets, 0, 1)
  assert_eq(Bytes::from_array(fixed_values), b"\x01")
  fixed_values.push(b'x')
  assert_eq(
    fixed.read_refrenced_block(fixed_reference, 0U, fixed_values, 2),
    (1, 2),
  )
  let data : Array[Byte] = Array::make(257, b'#')
  let fixed_data = @ds.IndexedData::new(
    [0U, 1U, 257U],
    data,
    block_size=1,
    variable=false,
  )
  assert_eq(fixed_data.at(1U), Bytes::make(256, b'#'))

  let invalid_utf8 = @ds.IndexedData::new([0U, 1U], [255], block_size=0)
  assert_eq(invalid_utf8.at(0U), b"\xff")
  assert_eq(invalid_utf8.at(0xffffffffU), b"")
}
