// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/index_priority_queue.cpp, include/extractor/area/index_priority_queue.hpp

///|
let distances : ReadOnlyArray[Int32] = [1, 3, 5, 7, 9, 8, 6, 4, 2, 0]

///|
fn min_comp(u : Int32, v : Int32) -> Bool {
  distances[u] < distances[v]
}

///|
fn max_comp(u : Int32, v : Int32) -> Bool {
  distances[u] > distances[v]
}

///|
test "unit_tests/extractor/area/index_priority_queue.cpp::area_util_index_priority_queue/size_test" {
  let queue = @area_core.IndexPriorityQueue::new(distances.length(), min_comp)
  assert_true(queue.empty())
  assert_eq(queue.size(), 0)
  queue.insert(0)
  assert_true(!queue.empty())
  assert_eq(queue.size(), 1)
  ignore(queue.top())
  assert_true(!queue.empty())
  assert_eq(queue.size(), 1)
  ignore(queue.pop())
  assert_true(queue.empty())
  assert_eq(queue.size(), 0)
}

///|
test "unit_tests/extractor/area/index_priority_queue.cpp::area_util_index_priority_queue/min_comp_test" {
  let queue = @area_core.IndexPriorityQueue::new(distances.length(), min_comp)
  for i in 0..<distances.length() {
    queue.insert(i)
  }
  for i in 0..<distances.length() {
    assert_eq(distances[queue.pop()], i)
  }
}

///|
test "unit_tests/extractor/area/index_priority_queue.cpp::area_util_index_priority_queue/max_comp_test" {
  let queue = @area_core.IndexPriorityQueue::new(distances.length(), max_comp)
  for i in 0..<distances.length() {
    queue.insert(i)
  }
  for i in 0..<distances.length() {
    assert_eq(distances[queue.pop()], distances.length() - i - 1)
  }
}

///|
test "unit_tests/extractor/area/index_priority_queue.cpp::area_util_index_priority_queue/decrease_test" {
  let copy = FixedArray::makei(distances.length(), i => distances[i])
  let queue = @area_core.IndexPriorityQueue::new(copy.length(), (u, v) => {
    copy[u] < copy[v]
  })
  for i in 0..<distances.length() {
    queue.insert(i)
  }
  copy[2] = -1
  queue.decrease(2)
  assert_eq(copy[queue.top()], -1)

  copy[4] = -2
  queue.decrease(4)
  assert_eq(copy[queue.top()], -2)

  assert_eq(copy[queue.pop()], -2)
  assert_eq(copy[queue.pop()], -1)
  assert_eq(copy[queue.pop()], 0)
}

///|
test "removal and priority changes keep indices in sync" {
  let keys : FixedArray[Int32] = [0, 1, 2, 3, 4, 5, 6]
  let queue = @area_core.IndexPriorityQueue::new(keys.length(), (u, v) => {
    keys[u] < keys[v] || (keys[u] == keys[v] && u < v)
  })
  for index in [0, 4, 1, 5, 6, 2, 3] {
    queue.insert_or_decrease(index)
  }

  queue.remove(5)
  assert_false(queue.contains(5))
  assert_eq(queue.size(), 6)
  keys[0] = 7
  queue.increase(0)
  assert_eq(queue.top(), 1)

  keys[4] = -1
  queue.update(4)
  assert_eq(queue.top(), 4)
  keys[4] = 8
  queue.update(4)
  assert_eq(queue.top(), 1)

  keys[6] = 1
  queue.insert_or_decrease(6)
  assert_eq(queue.size(), 6)
  assert_eq(queue.top(), 1)
  for index in [1, 6, 2, 3, 0, 4] {
    assert_eq(queue.pop(), index)
    assert_false(queue.contains(index))
  }
  assert_true(queue.empty())

  queue.insert_or_decrease(5)
  assert_true(queue.contains(5))
  assert_eq(queue.pop(), 5)
}

///|
test "priority changes on a popped index leave the queue unchanged" {
  let increase_keys : FixedArray[Int32] = [0, 1]
  let increase_queue = @area_core.IndexPriorityQueue::new(2, (u, v) => {
    increase_keys[u] < increase_keys[v]
  })
  increase_queue.insert(0)
  increase_queue.insert(1)
  assert_eq(increase_queue.pop(), 0)
  increase_keys[0] = 2
  increase_queue.increase(0)
  assert_eq(increase_queue.size(), 1)
  assert_eq(increase_queue.top(), 1)
  assert_eq(increase_queue.pop(), 1)

  let update_keys : FixedArray[Int32] = [0, 1]
  let update_queue = @area_core.IndexPriorityQueue::new(2, (u, v) => {
    update_keys[u] < update_keys[v]
  })
  update_queue.insert(0)
  update_queue.insert(1)
  assert_eq(update_queue.pop(), 0)
  update_keys[0] = 2
  update_queue.update(0)
  assert_eq(update_queue.size(), 1)
  assert_eq(update_queue.top(), 1)
  assert_eq(update_queue.pop(), 1)
}
