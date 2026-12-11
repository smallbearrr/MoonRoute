// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/packed_vector.cpp

///|
fn packed_vector_random_words() -> () -> UInt32 {
  let state = FixedArray::make(624, 0U)
  state[0] = 0xdeadbeefU
  for i in 1..<624 {
    let previous = state[i - 1]
    state[i] = 1812433253U * (previous ^ (previous >> 30)) + i.to_uint()
  }
  let mut index = 624
  fn() {
    if index == 624 {
      for i in 0..<624 {
        let word = (state[i] & 0x80000000U) |
          (state[(i + 1) % 624] & 0x7fffffffU)
        let twist = if (word & 1U) == 0U { 0U } else { 0x9908b0dfU }
        state[i] = state[(i + 397) % 624] ^ (word >> 1) ^ twist
      }
      index = 0
    }
    let word = state[index]
    index += 1
    let word = word ^ (word >> 11)
    let word = word ^ ((word << 7) & 0x9d2c5680U)
    let word = word ^ ((word << 15) & 0xefc60000U)
    word ^ (word >> 18)
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/insert_and_retrieve_packed_test" {
  let packed : @ds.PackedVector[@base.OSMNodeID] = @ds.PackedVector::new(
    width=33,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  let originals : Array[@base.OSMNodeID] = []
  let next_word = packed_vector_random_words()
  for _ in 0..<399 {
    let high = (next_word() >> 31).to_uint64()
    let low = next_word().to_uint64()
    let value = @base.to_alias((high << 32) | low)
    packed.push_back(value) catch {
      _ => fail("packed vector insertion failed")
    }
    originals.push(value)
  }
  for index, value in originals {
    assert_eq(packed.at(index).value(), value.value())
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_capacity_test" {
  let packed : @ds.PackedVector[@base.OSMNodeID] = @ds.PackedVector::new(
    width=33,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  assert_eq(packed.capacity(), 0)
  packed.reserve(100) catch {
    _ => fail("packed vector reserve failed")
  }
  assert_true(packed.capacity() >= 100)
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_resize_test" {
  let packed : @ds.PackedVector[UInt32] = @ds.PackedVector::new(
    width=33,
    size=100,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  assert_eq(packed.size(), 100)
  packed[99] = 1337U
  packed[0] = 42U
  assert_eq(packed[99], 1337U)
  assert_eq(packed[0], 42U)
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_iterator_test" {
  let packed : @ds.PackedVector[UInt32] = @ds.PackedVector::new(
    width=33,
    size=100,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  for index in 0..<100 {
    packed[index] = index.to_uint()
  }
  let const_begin = packed.cbegin()
  let const_end = packed.cend()
  let reverse_begin = packed.rbegin()
  let mutable_begin = packed.begin()
  let mutable_end = packed.end()
  let length = packed.size()
  let mut index = 0
  for it = mutable_begin; it != mutable_end; it = it.next() {
    let value = it.value()
    if it.next() != mutable_end {
      assert_true(value <= it.next().value())
    }
    assert_eq(packed[index], value)
    index += 1
  }
  assert_eq(index, length)
  assert_eq(const_end.difference(const_begin), length)
  assert_eq(mutable_end.difference(mutable_begin), length)
  assert_eq(packed.rend().difference(reverse_begin), length)
  for index in 0..<length {
    assert_eq(packed[index], const_begin.get(index))
    assert_eq(packed[length - 1 - index], const_end.get(-1 - index))
    assert_eq(packed[index], mutable_begin.get(index))
    assert_eq(packed[length - 1 - index], reverse_begin.get(index))
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_10bit_small_test" {
  let values = [10U, 5U, 8U, 12U, 254U, 4U, (1U << 10) - 1U, 6U]
  let packed : @ds.PackedVector[UInt32] = @ds.PackedVector::from_array(
    width=10,
    values,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  for index, value in values {
    assert_eq(packed[index], value)
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_33bit_small_test" {
  let values : Array[UInt64] = [
    1597322404UL, 1939964443UL, 2112255763UL, 1432114613UL, 1067854538UL, 352118606UL,
    1782436840UL, 1909002904UL, 165344818UL,
  ]
  let packed : @ds.PackedVector[UInt64] = @ds.PackedVector::from_array(
    width=33,
    values,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  for index in 0..<8 {
    assert_eq(packed[index], values[index])
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/values_overflow" {
  let mask = (1UL << 42) - 1UL
  let packed : @ds.PackedVector[UInt64] = @ds.PackedVector::new_filled(
    width=42,
    52,
    0UL,
  ) catch {
    _ => fail("packed vector construction failed")
  }
  for it = packed.begin(); it != packed.end(); it = it.next() {
    assert_eq(it.value(), 0UL)
  }
  let mut value = 1UL
  for it = packed.begin(); it != packed.end(); it = it.next() {
    assert_eq(it.value(), 0UL)
    it.set(value)
    assert_eq(it.value(), value & mask)
    value = value << 1
  }
  for it = packed.rbegin(); it != packed.rend(); it = it.next() {
    value = value >> 1
    assert_eq(it.value(), value & mask)
  }
  for it = packed.cbegin(); it != packed.cend(); it = it.next() {
    assert_eq(it.value(), value & mask)
    value = value << 1
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_vector_33bit_continious" {
  let packed : @ds.PackedVector[UInt64] = @ds.PackedVector::new(width=33) catch {
    _ => fail("packed vector construction failed")
  }
  for value in 0..<400 {
    packed.push_back(value.to_uint64()) catch {
      _ => fail("packed vector insertion failed")
    }
    assert_eq(packed.back(), value.to_uint64())
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_osm_ids_above_2pow34_roundtrip" {
  let inputs : Array[UInt64] = [
    0UL,
    1UL,
    1UL << 33,
    1UL << 34,
    (1UL << 34) + 1UL,
    20000000000UL,
    1UL << 35,
    MAX_PACKED_OSM_NODE_ID - 1UL,
    MAX_PACKED_OSM_NODE_ID,
  ]
  let ids : PackedOSMIDs = PackedOSMIDs::new() catch {
    _ => fail("packed ID vector construction failed")
  }
  for raw in inputs {
    ids.push_back(@base.to_alias(raw)) catch {
      _ => fail("packed ID insertion failed")
    }
  }
  for index, raw in inputs {
    assert_eq(ids[index].value(), raw)
  }
}

///|
test "unit_tests/util/packed_vector.cpp::packed_vector_test/packed_osm_ids_overflow_guard_throws" {
  let too_large = @base.to_alias(MAX_PACKED_OSM_NODE_ID + 1UL)
  let overflow = try {
    checkPackedOSMNodeIdFits(too_large)
    false
  } catch {
    @base.Exception(_) => true
  }
  assert_true(overflow)
  checkPackedOSMNodeIdFits(@base.to_alias(MAX_PACKED_OSM_NODE_ID)) catch {
    _ => fail("maximum packed ID should fit")
  }
  checkPackedOSMNodeIdFits(@base.to_alias(1UL << 34)) catch {
    _ => fail("34-bit ID should fit")
  }
}
