// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/packed_vector.hpp

///|
test "packed vector allocation and checked access" {
  let vector : @ds.PackedVector[Int32] = @ds.PackedVector::new(width=8)
  vector.reserve(1)
  assert_true(vector.capacity() >= 64)
  vector.emplace_back(5)
  assert_eq(vector[0], 5)
  assert_eq(vector.at(0), 5)
  for index in [1, -1] {
    let result = Ok(vector.at(index)) catch { error => Err(error) }
    assert_true(result is Err(@base.Exception::_))
  }
  let filled : @ds.PackedVector[Int32] = @ds.PackedVector::new_filled(
    width=8,
    2,
    7,
  )
  assert_eq(filled[0], 7)
  assert_eq(filled[1], 7)
  assert_true(filled.capacity() >= 64)
  let values : @ds.PackedVector[Int32] = @ds.PackedVector::from_array(width=8, [
    1, 2,
  ])
  assert_eq(values[0], 1)
  assert_eq(values[1], 2)
  let copied = values.copy()
  copied[1] = 3
  assert_eq(copied[1], 3)
  assert_eq(values[1], 2)
  values.resize(70)
  assert_true(values.capacity() >= 70)
  assert_eq(values[69], 0)
}

///|
test "packed vector view and random access iterators" {
  let words = [100UL, 42UL, 0UL, 200UL]
  let view : @ds.PackedVectorView[Int32] = @ds.PackedVector::new_view(
    width=8,
    words,
    1,
    offset=1,
    length=2,
  )
  assert_true(view.begin() != view.end())
  assert_true(view.begin() < view.end())
  assert_true(view.rbegin() < view.rend())
  assert_eq(view.begin().iterator_category(), "random_access_iterator_tag")
  assert_eq(view.cbegin().iterator_concept(), "random_access_iterator_tag")
  assert_eq(view.cend().difference(view.cbegin()), 1)
  assert_eq(view.cbegin()[0], 42)
  let reference = view.begin().reference()
  assert_eq(reference.get(), 42)
  reference.set(17)
  assert_eq(words, [100UL, 17UL, 0UL, 200UL])
  words[1] = 23UL
  assert_eq(view.rbegin().value(), 23)
  let copied = view.copy()
  copied[0] = 24
  assert_eq(view[0], 24)
  assert_true(view.rbegin().next() == view.rend())
  let reserved = Ok(view.reserve(64)) catch { error => Err(error) }
  assert_true(reserved is Err(@base.Exception::_))
}

///|
test "packed vector fields that cross word and block boundaries" {
  let values : @ds.PackedVector[UInt64] = @ds.PackedVector::new(width=22)
  for index in 0..<130 {
    values.push_back(index.to_uint64() * 101UL)
  }
  values[2] = 0x3fffffUL
  for index in 0..<130 {
    let expected = if index == 2 {
      0x3fffffUL
    } else {
      index.to_uint64() * 101UL
    }
    assert_eq(values[index], expected)
  }
  let full : @ds.PackedVector[UInt64] = @ds.PackedVector::from_array(width=64, [
    0xffffffffffffffffUL,
  ])
  assert_eq(full[0], 0xffffffffffffffffUL)
  let bits : @ds.PackedVector[Bool] = @ds.PackedVector::from_array(width=1, [
    false, true,
  ])
  assert_false(bits[0])
  assert_true(bits[1])
}

///|
fn packed_test_value(index : Int32, width : Int32) -> UInt64 {
  let mask = 0xffffffffffffffffUL >> (64 - width)
  (index.to_uint64() * 0x9e3779b97f4a7c15UL) & mask
}

///|
test "packed vector append grows capacity geometrically at every width" {
  let size = 4097
  for width in 1..<=64 {
    let vector : @ds.PackedVector[UInt64] = @ds.PackedVector::new(width~)
    let mut capacity = vector.capacity()
    let mut growths = 0
    for index in 0..<size {
      vector.push_back(packed_test_value(index, width))
      let next_capacity = vector.capacity()
      if next_capacity > capacity {
        growths += 1
        capacity = next_capacity
      }
    }
    assert_true(growths <= 16)
    assert_eq(vector.size(), size)
    for index in 0..<size {
      let expected = packed_test_value(index, width)
      assert_eq(vector[index], expected)
      vector[index] = expected ^ 1UL
    }
    for index in 0..<size {
      assert_eq(vector[index], packed_test_value(index, width) ^ 1UL)
    }
  }
}

///|
test "packed vector append preserves archive bytes" {
  let size = 257
  // Word counts include the padding written when appending to an empty vector.
  for
    (width, word_count) in [
      (1, 6),
      (7, 35),
      (8, 40),
      (22, 110),
      (32, 160),
      (63, 315),
      (64, 320),
    ] {
    let vector : @ds.PackedVector[UInt64] = @ds.PackedVector::new(width~)
    for index in 0..<size {
      vector.push_back(packed_test_value(index, width))
    }
    let entries : Map[String, Bytes] = Map([])
    let writer : @ds.ArchiveWriter = {
      write_bytes: (_, _) => fail("expected a 64-bit archive entry"),
      write_words32: (_, _) => fail("expected a 64-bit archive entry"),
      write_words64: (name, words) => {
        let bytes = @buffer.Buffer()
        for word in words {
          bytes.write_uint64_le(word)
        }
        entries[name] = bytes.to_bytes()
      },
    }
    vector.write(writer, "vector")
    assert_eq(entries.length(), 3)
    assert_eq(
      entries["vector/number_of_elements.meta"],
      b"\x01\x01\x00\x00\x00\x00\x00\x00",
    )
    assert_eq(
      entries["vector/packed.meta"],
      Bytes::makei(8, byte => (word_count.to_uint64() >> (byte * 8)).to_byte()),
    )
    let expected = Bytes::makei(word_count * 8, byte => {
      let mut value = 0UL
      for bit in 0..<8 {
        let position = byte * 8 + bit
        let index = position / width
        if index < size {
          let payload_bit = (
              packed_test_value(index, width) >> (position % width)
            ) &
            1UL
          value = value | (payload_bit << bit)
        }
      }
      value.to_byte()
    })
    assert_eq(entries["vector/packed"], expected)
  }
}
