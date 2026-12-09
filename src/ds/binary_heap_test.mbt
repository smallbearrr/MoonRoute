// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/binary_heap.cpp

///|
#derive(Eq, Compare, Debug)
struct CustomType {
  value : Int32
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/empty_heap" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  assert_true(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/push_and_top" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  heap.emplace(5)
  assert_eq(heap.top(), Some(5))
  assert_false(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/push_multiple_and_order" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  heap.emplace(5)
  heap.emplace(10)
  heap.emplace(3)
  heap.emplace(8)
  assert_eq(heap.top(), Some(10))
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/pop_and_order" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  for value in [5, 10, 3, 8] {
    heap.emplace(value)
  }
  for value in [10, 8, 5, 3] {
    assert_eq(heap.top(), Some(value))
    heap.pop()
  }
  assert_true(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/clear_heap" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  heap.emplace(5)
  heap.emplace(10)
  heap.clear()
  assert_true(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/emplace_with_custom_type" {
  let heap : BinaryHeap[CustomType] = BinaryHeap::new()
  heap.emplace({ value: 5, })
  heap.emplace({ value: 10, })
  heap.emplace({ value: 3, })
  match heap.top() {
    Some(value) => assert_eq(value.value, 10)
    None => fail("heap unexpectedly empty")
  }
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/large_number_of_elements" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  for value in 0..<1000 {
    heap.emplace(value)
  }
  assert_eq(heap.top(), Some(999))
  for value = 999; value >= 0; value = value - 1 {
    assert_eq(heap.top(), Some(value))
    heap.pop()
  }
  assert_true(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/duplicate_values" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  heap.emplace(5)
  heap.emplace(5)
  heap.emplace(5)
  for _ in 0..<3 {
    assert_eq(heap.top(), Some(5))
    heap.pop()
  }
  assert_true(heap.empty())
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/string_type" {
  let heap : BinaryHeap[String] = BinaryHeap::new()
  heap.emplace("apple")
  heap.emplace("banana")
  heap.emplace("cherry")
  assert_eq(heap.top(), Some("cherry"))
  heap.pop()
  assert_eq(heap.top(), Some("banana"))
  heap.pop()
  assert_eq(heap.top(), Some("apple"))
}

///|
test "unit_tests/util/binary_heap.cpp::binary_heap_test/emplace_after_clear" {
  let heap : BinaryHeap[Int32] = BinaryHeap::new()
  heap.emplace(5)
  heap.clear()
  heap.emplace(10)
  assert_eq(heap.top(), Some(10))
}
