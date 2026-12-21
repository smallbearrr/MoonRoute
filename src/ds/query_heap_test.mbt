// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/query_heap.hpp

///|
test "heap node weight is writable by the caller" {
  let heap : @ds.QueryHeap[Int32, Int32, Unit] = @ds.QueryHeap::new(4)
  heap.insert(1, 1, ())
  heap.insert(2, 2, ())
  let node = heap.get_heap_node(1)
  node.weight = 3
  heap.increase_key(node)
  assert_eq(heap.min(), 2)
  assert_eq(heap.get_key(1), 3)
  node.weight = 1
  heap.decrease_key_heap_node(node)
  assert_eq(heap.min(), 1)
  assert_eq(heap.min_key(), 1)
  heap.check_invariants()
}

///|
test "equal weights retain insertion order" {
  let heap : @ds.QueryHeap[Int32, Int32, Unit] = @ds.QueryHeap::new(4)
  heap.insert(3, 1, ())
  heap.insert(1, 1, ())
  heap.insert(0, 1, ())
  heap.insert(2, 1, ())
  inspect(
    [heap.delete_min(), heap.delete_min(), heap.delete_min(), heap.delete_min()],
    content="[3, 1, 0, 2]",
  )
}

///|
test "random decreases preserve the original heap pop order" {
  let count = 257
  let mut random_state = 0x6d2b79f5U
  let next_random = fn() {
    random_state = random_state ^ (random_state << 13)
    random_state = random_state ^ (random_state >> 17)
    random_state = random_state ^ (random_state << 5)
    random_state
  }
  let order = []
  for node in 0..<count {
    order.push(node)
  }
  for position in 0..<count {
    let remaining = (count - position).reinterpret_as_uint()
    let other = position + (next_random() % remaining).reinterpret_as_int()
    let value = order[position]
    order[position] = order[other]
    order[other] = value
  }
  let weights = []
  for _ in 0..<count {
    weights.push((next_random() % 64U).reinterpret_as_int())
  }
  let heap : @ds.QueryHeap[Int32, Int32, Unit] = @ds.QueryHeap::new(count)
  for slot in 0..<count {
    heap.insert(order[slot], weights[slot], ())
  }
  for slot in 0..<count {
    if next_random() % 3U == 0U {
      let decreased = (next_random() % (weights[slot] + 1).reinterpret_as_uint()).reinterpret_as_int()
      weights[slot] = decreased
      heap.decrease_key_at(slot, decreased)
    }
  }
  let expected = []
  for slot in 0..<count {
    expected.push(slot)
  }
  @base.std_sort(expected, (left, right) => {
    weights[left] < weights[right] ||
    (weights[left] == weights[right] && left < right)
  })
  for slot in expected {
    assert_eq(heap.delete_min(), order[slot])
  }
  assert_true(heap.empty())
}

///|
test "mixed key updates and delete all preserve handles and pop order" {
  let count = 193
  let heap : @ds.QueryHeap[Int32, Int32, Unit] = @ds.QueryHeap::new(count)
  let weights = []
  for node in 0..<count {
    let weight = (node * 37 + 11) % 101
    weights.push(weight)
    heap.insert(node, weight, ())
  }
  for node in 0..<count {
    if node % 4 == 0 {
      let weight = weights[node] / 3
      weights[node] = weight
      heap.decrease_key_at(node, weight)
    } else if node % 5 == 0 {
      let weight = weights[node] + 137
      weights[node] = weight
      let item = heap.get_heap_node(node)
      item.weight = weight
      heap.increase_key(item)
    }
    heap.check_invariants()
  }
  let expected = []
  for node in 0..<count {
    expected.push(node)
  }
  @base.std_sort(expected, (left, right) => {
    weights[left] < weights[right] ||
    (weights[left] == weights[right] && left < right)
  })
  for node in expected {
    assert_eq(heap.delete_min(), node)
    assert_true(heap.was_removed(node))
  }
  heap.check_invariants()
  heap.insert(7, 3, ())
  heap.insert(8, 2, ())
  heap.delete_all()
  assert_true(heap.empty())
  assert_true(heap.was_removed(7))
  assert_true(heap.was_removed(8))
  heap.clear()
  heap.clear()
  heap.insert(9, 1, ())
  assert_eq(heap.delete_min(), 9)
}

///|
test "two-level storage is selectable and clears only the sparse slots" {
  let storage : @ds.TwoLevelStorage[UInt32] = @ds.TwoLevelStorage::new(100, 10)
  let heap : @ds.QueryHeap[UInt32, Int32, Unit] = @ds.QueryHeap::new_with_index_storage(
    storage.as_index_storage(),
  )
  heap.insert(20, 5, ())
  heap.insert(3, 4, ())
  assert_eq(storage.peek_index(20), 0)
  assert_eq(storage.peek_index(3), 1)
  assert_false(heap.was_inserted(2))
  assert_eq(heap.min(), 3)
  assert_eq(heap.delete_min(), 3)
  assert_true(heap.was_removed(3))
  heap.clear()
  assert_eq(storage.peek_index(20), -1)
  assert_eq(storage.peek_index(3), 1)
  heap.insert(8, 1, ())
  assert_false(heap.was_inserted(3))
  assert_true(heap.was_inserted(8))
}

///|
test "array storage initializes slots and keeps them on clear" {
  let storage : @ds.ArrayStorage[Int32] = @ds.ArrayStorage::new(4)
  assert_eq(storage.peek_index(2), 0)
  storage[2] = 7
  storage.clear()
  assert_eq(storage.peek_index(2), 7)
  assert_eq(storage[3], 0)
}

///|
test "heap accepts custom storage for a nonnumeric node ID" {
  let positions : Map[String, Int32] = Map([])
  let storage : @ds.QueryHeapIndexStorage[String] = {
    peek_index: node => positions.get(node).unwrap_or(-1),
    set: (node, index) => positions[node] = index,
    clear: () => positions.clear(),
  }
  let heap : @ds.QueryHeap[String, Int32, Unit] = @ds.QueryHeap::new_with_index_storage(
    storage,
  )
  heap.insert("node", 6, ())
  assert_eq(positions.get("node"), Some(0))
  assert_true(heap.was_inserted("node"))
  heap.clear()
  assert_eq(positions.get("node"), None)
  assert_false(heap.was_inserted("node"))
}
