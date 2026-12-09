// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/deallocating_vector.hpp

///|
test "vector block capacity follows the element width" {
  let ints : @ds.DeallocatingVector[Int32] = @ds.DeallocatingVector::new()
  let doubles : @ds.DeallocatingVector[Double] = @ds.DeallocatingVector::new()
  assert_eq(ints.capacity(), 2097152)
  assert_eq(doubles.capacity(), 1048576)

  let small : @ds.DeallocatingVector[Int32] = @ds.DeallocatingVector::new_with_element_size(
    4194304,
  )
  small.append_view([4, 7])
  assert_eq(small.capacity(), 2)
  small.push_back(9)
  assert_eq(small.capacity(), 4)
  assert_eq(small.back(), 9)
  small.resize(2)
  assert_eq(small.capacity(), 4)
  small.resize(3)
  assert_eq(small[2], 0)
  small.resize(1)
  assert_eq(small.capacity(), 2)
  small.clear()
  assert_eq(small.capacity(), 0)
  small.push_back(10)
  assert_eq(small.back(), 10)
}

///|
test "vector indexed writes and copy preserve independent contents" {
  let vector : @ds.DeallocatingVector[Int32] = @ds.DeallocatingVector::new()
  vector.push_back(4)
  vector[0] = 7
  assert_eq(vector.back(), 7)
  vector.set_checked(0, 8)
  assert_eq(vector.get_checked(0), 8)
  let read_failed = try {
    let _ = vector.get_checked(-1)
    false
  } catch {
    Failure(_) => true
  }
  let write_failed = try {
    vector.set_checked(1, 9)
    false
  } catch {
    Failure(_) => true
  }
  assert_true(read_failed)
  assert_true(write_failed)

  let copy = vector.copy()
  copy[0] = 4
  copy.push_back(9)
  assert_eq(vector.size(), 1)
  assert_eq(vector[0], 8)
  assert_eq(copy.size(), 2)
  assert_eq(copy[0], 4)
  assert_eq(copy.back(), 9)
}

///|
test "vector iterators compare and index ranges directly" {
  let source : @ds.DeallocatingVector[Int32] = @ds.DeallocatingVector::new()
  source.append_view([4, 7, 9])
  assert_true(source.begin() != source.end())
  assert_true(source.begin().advance(3) == source.end())
  assert_eq(source.begin()[1], 7)
  assert_true(source.const_begin() != source.const_end())
  assert_true(source.const_begin().advance(3) == source.const_end())
  assert_eq(source.const_begin()[1], 7)

  let target = source.copy()
  target.clear()
  target.append(source.begin().next(), source.end())
  target.append_const_range(source.const_begin().next(), source.const_end())
  assert_eq(target.size(), 4)
  assert_eq(target[0], 7)
  assert_eq(target[1], 9)
  assert_eq(target[2], 7)
  assert_eq(target[3], 9)
}
