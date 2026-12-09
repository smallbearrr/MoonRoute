// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/d_ary_heap.cpp

///|
test "unit_tests/util/d_ary_heap.cpp::d_ary_heap_test/test_empty_heap" {
  let heap : DAryHeap[Int32] = DAryHeap::new()
  assert_true(heap.empty())
  assert_eq(heap.size(), 0)
  heap.emplace(10, fn(_, _) {  })
  assert_false(heap.empty())
  assert_eq(heap.size(), 1)
}

///|
test "unit_tests/util/d_ary_heap.cpp::d_ary_heap_test/test_emplace_and_top" {
  let heap : DAryHeap[Int32] = DAryHeap::new()
  heap.emplace(10, fn(_, _) {  })
  heap.emplace(5, fn(_, _) {  })
  heap.emplace(8, fn(_, _) {  })
  assert_eq(heap.top(), Some(5))
  assert_eq(heap.size(), 3)
}

///|
test "unit_tests/util/d_ary_heap.cpp::d_ary_heap_test/test_pop" {
  let heap : DAryHeap[Int32] = DAryHeap::new()
  heap.emplace(10, fn(_, _) {  })
  heap.emplace(5, fn(_, _) {  })
  heap.emplace(8, fn(_, _) {  })
  heap.pop(fn(_, _) {  })
  assert_eq(heap.top(), Some(8))
  assert_eq(heap.size(), 2)
  heap.pop(fn(_, _) {  })
  assert_eq(heap.top(), Some(10))
  assert_eq(heap.size(), 1)
}

///|
test "unit_tests/util/d_ary_heap.cpp::d_ary_heap_test/test_decrease" {
  let heap : DAryHeap[(Int32, Int32)] = DAryHeap::new()
  heap.emplace((10, 42), fn(_, _) {  })
  heap.emplace((5, 73), fn(_, _) {  })
  heap.emplace((8, 37), fn(_, _) {  })
  heap.decrease(1, (3, 42), fn(_, _) {  })
  assert_eq(heap.size(), 3)
  assert_eq(heap.top(), Some((3, 42)))
  heap.pop(fn(_, _) {  })
  assert_eq(heap.top(), Some((5, 73)))
  heap.pop(fn(_, _) {  })
  assert_eq(heap.top(), Some((8, 37)))
  heap.pop(fn(_, _) {  })
  assert_eq(heap.size(), 0)
  assert_true(heap.empty())
}

///|
test "unit_tests/util/d_ary_heap.cpp::d_ary_heap_test/test_reorder_handler" {
  let heap : DAryHeap[Int32] = DAryHeap::new()
  let values : Array[Int32] = []
  let indices : Array[HeapHandle] = []
  let record = fn(value, index) {
    values.push(value)
    indices.push(index)
  }
  heap.emplace(10, record)
  assert_eq(values, [10])
  assert_eq(indices, [0])
  heap.emplace(5, record)
  assert_eq(values, [10, 10, 5])
  assert_eq(indices, [0, 1, 0])
  heap.emplace(8, record)
  assert_eq(values, [10, 10, 5, 8])
  assert_eq(indices, [0, 1, 0, 2])
  heap.pop(record)
  assert_eq(values, [10, 10, 5, 8, 8])
  assert_eq(indices, [0, 1, 0, 2, 0])
  heap.pop(record)
  assert_eq(values, [10, 10, 5, 8, 8, 10])
  assert_eq(indices, [0, 1, 0, 2, 0, 0])
  heap.pop(record)
  assert_eq(values, [10, 10, 5, 8, 8, 10])
  assert_eq(indices, [0, 1, 0, 2, 0, 0])
}
