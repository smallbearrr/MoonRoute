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
