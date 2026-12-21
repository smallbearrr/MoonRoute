// MoonRoute infrastructure, no OSRM source.

///|
test "MLD page boundaries, sparse high IDs and disjoint page reuse" {
  let index = MLDIndex::new(0x7fffffff, 0x7fffffff)
  assert_eq(index.directory.length(), 1024)
  assert_eq(index.sparse.timestamps.length(), 32)
  let ids = [
    0U, 63U, 64U, 65535U, 65536U, 0x7fffffffU, 0x80000000U, 0xffffffffU,
  ]
  for node in ids {
    assert_eq(index.peek_index(node), -1)
  }
  assert_eq(index.pages.length(), 0)
  for i, node in ids {
    index.set(node, i)
    index.set(node, i + 1)
    assert_eq(index.peek_index(node), i + 1)
  }
  assert_eq(index.used_pages, 3)
  assert_eq(index.sparse_size, 4)
  let page = index.pages[0]
  let sparse = index.sparse
  index.clear()
  for node in ids {
    assert_eq(index.peek_index(node), -1)
  }
  for number in 0..<1024 {
    let node = (number * 64 + 1).reinterpret_as_uint()
    index.set(node, 0)
    assert_eq(index.peek_index(node), 0)
    assert_eq(index.peek_index(node - 1), -1)
    assert_eq(index.peek_index(node + 62), -1)
    assert_true(physical_equal(index.directory[number].unwrap(), page))
    index.clear()
    assert_eq(index.peek_index(node), -1)
  }
  assert_eq(index.pages.length(), 3)
  assert_true(physical_equal(sparse, index.sparse))
  for
    (nodes, boundary, limit) in [
      (70, 65, 65U),
      (3, 7, 3U),
      (0, 1, 0U),
      (9, -1, 0U),
      (-1, 7, 0U),
    ] {
    let small = MLDIndex::new(nodes, boundary)
    assert_eq(small.direct_limit, limit)
    small.set(limit, 0)
    assert_eq(small.sparse_size, 1)
    if limit > 0 {
      small.set(limit - 1, 1)
      assert_eq(small.peek_index(limit - 1), 1)
      assert_eq(small.used_pages, 1)
    }
    assert_eq(small.peek_index(limit), 0)
  }
}

///|
test "MLD sparse growth preserves this generation only and spills without losing keys" {
  let index = MLDIndex::new(0x7fffffff, 0)
  index.set(7, 0)
  index.clear()
  let count = 70000
  for i in 0..<count {
    let node = 0xffffffffU - i.reinterpret_as_uint() * 8191U
    index.set(node, i)
    if i == 19 {
      assert_eq(index.sparse.timestamps.length(), 32)
    }
    if i == 20 {
      assert_eq(index.sparse.timestamps.length(), 64)
    }
  }
  assert_eq(index.peek_index(7), -1)
  assert_eq(index.sparse.timestamps.length(), MLD_LINEAR_LIMIT)
  assert_eq(index.sparse_size + index.overflow.unwrap().length(), count)
  for i in 0..<count {
    let node = 0xffffffffU - i.reinterpret_as_uint() * 8191U
    assert_eq(index.peek_index(node), i)
    index.set(node, count - i)
    assert_eq(index.peek_index(node), count - i)
  }
  let sparse = index.sparse
  index.clear()
  assert_true(index.overflow is None)
  assert_true(physical_equal(sparse, index.sparse))
  for i in 0..<count {
    assert_eq(
      index.peek_index(0xffffffffU - i.reinterpret_as_uint() * 8191U),
      -1,
    )
  }
  index.set(7, 0)
  assert_eq(index.peek_index(7), 0)
}

///|
test "MLD large boundary range spills beyond direct pages without losing keys" {
  let index = MLDIndex::new(0x7fffffff, 2000000000)
  assert_eq(index.direct_limit, MLD_DIRECT_LIMIT.reinterpret_as_uint())
  let count = 70000
  for node in 0..<count {
    index.set(node.reinterpret_as_uint(), node)
  }
  assert_eq(index.used_pages, 1024)
  assert_eq(index.sparse_size, count - MLD_DIRECT_LIMIT)
  assert_eq(index.sparse.timestamps.length(), 8192)
  for node in [0, 63, 64, 65535, 65536, 69999] {
    assert_eq(index.peek_index(node.reinterpret_as_uint()), node)
  }
  index.clear()
  for node in [0, 63, 64, 65535, 65536, 69999] {
    assert_eq(index.peek_index(node.reinterpret_as_uint()), -1)
  }
  assert_eq(index.used_pages, 0)
  assert_eq(index.sparse_size, 0)
}

///|
fn[D] map_heap() -> @ds.QueryHeap[UInt32, @base.EdgeWeight, D] {
  let map : @ds.UnorderedMapStorage[UInt32] = @ds.UnorderedMapStorage::new(0)
  @ds.QueryHeap::new_with_index_storage(map.as_index_storage())
}

///|
test "MLD heap actions match a map through ties, settlement, and graph changes" {
  let engine = MLDSearchEngineData::new()
  let reference : MLDQueryHeap = map_heap()
  engine.initialize_or_clear_first_thread_local_storage(100, 65)
  let heap = engine.forward_heap_1.unwrap()
  for (nodes, boundary) in [(100, 65), (0x7fffffff, 2000000000), (2, 0)] {
    engine.initialize_or_clear_first_thread_local_storage(nodes, boundary)
    assert_true(physical_equal(heap, engine.forward_heap_1.unwrap()))
    reference.clear()
    let ids = [64U, 65U, 0xffffffffU, 0U, 0x80000000U, 1U, 63U, 65536U]
    for h in [heap, reference] {
      assert_true(h.empty())
      assert_eq(h.occupancy(), 0)
      for i, node in ids {
        assert_false(h.was_inserted(node))
        assert_false(h.was_removed(node))
        assert_true(h.get_heap_node_if_was_inserted(node) is None)
        h.insert(
          node,
          @base.to_alias(10),
          MultiLayerDijkstraHeapData::new_from_parent(node),
        )
        assert_eq(h.index_if_was_inserted(node), i)
      }
      assert_eq(h.min(), ids[0])
      h.set_data(ids[1], MultiLayerDijkstraHeapData::new(64, true))
      h.decrease_key(ids[1], @base.to_alias(4))
      let first = h.get_heap_node(ids[0])
      first.weight = @base.to_alias(4)
      first.data = MultiLayerDijkstraHeapData::new(65, true)
      h.decrease_key_heap_node(first)
      assert_eq(h.min(), ids[0])
      let raised = h.get_heap_node(ids[0])
      raised.weight = @base.to_alias(20)
      h.increase_key(raised)
      h.decrease_key_at(2, @base.to_alias(4))
      h.set_data_at(2, MultiLayerDijkstraHeapData::new(42, false))
      h.check_invariants()
      assert_eq(h.min_key().value(), 4)
      let settled = h.delete_min_get_heap_node()
      assert_eq(settled.node, ids[1])
      assert_true(settled.was_removed())
      assert_eq(settled.data.parent, 64U)
      assert_true(h.was_removed(ids[1]))
      assert_eq(h.get_key(ids[1]).value(), 4)
      assert_true(h.get_data(ids[1]).from_clique_arc)
      assert_eq(h.delete_min_index(), 2)
      assert_eq(h.get_data(ids[2]).parent, 42U)
      assert_eq(h.size(), 6)
      assert_eq(h.occupancy(), 8)
    }
    while reference.size() > 2 {
      assert_eq(heap.min_key().value(), reference.min_key().value())
      assert_eq(heap.delete_min(), reference.delete_min())
      heap.check_invariants()
    }
    heap.delete_all()
    reference.delete_all()
    assert_true(heap.empty())
    for node in ids {
      let actual = heap.get_heap_node_if_was_inserted(node).unwrap()
      let expected = reference.get_heap_node(node)
      assert_true(actual.was_removed())
      assert_eq(actual.handle, expected.handle)
      assert_eq(actual.node, expected.node)
      assert_eq(actual.weight.value(), expected.weight.value())
      assert_eq(actual.data.parent, expected.data.parent)
      assert_eq(actual.data.from_clique_arc, expected.data.from_clique_arc)
    }
  }
}
