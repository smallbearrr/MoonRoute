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
