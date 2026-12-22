// MoonRoute infrastructure, no OSRM source.

///|
// Reference relaxation on the ordinary queue, with the complete tuple
// comparison independent of the packed queue's weight-first fast path.
fn reference_table_update(
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : UInt32,
  weight : Int32,
  parent : UInt32,
  clique : Bool,
  duration : Int32,
  distance : Float,
  approach : @base.EdgeWeight,
) -> Unit {
  let slot = heap.index_if_was_inserted(node)
  if slot >= 0 {
    let old = heap.data_at(slot)
    let old_weight = heap.weight_at(slot).value()
    guard weight < old_weight ||
      (
        weight == old_weight &&
        (
          duration < old.duration.value() ||
          (
            duration == old.duration.value() &&
            (
              distance.compare(old.distance.value()) < 0 ||
              (distance == old.distance.value() && parent < old.parent)
            )
          )
        )
      ) else {
      return
    }
    if heap.was_removed_at(slot) {
      return
    }
  }
  let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
    parent,
    clique,
    @base.to_alias(duration),
    @base.to_alias(distance),
    approach,
  )
  if slot < 0 {
    heap.insert(node, @base.to_alias(weight), data)
  } else {
    heap.set_data_at(slot, data)
    heap.decrease_key_at(slot, @base.to_alias(weight))
  }
}

///|
fn check_table_heap(
  heap : MLDTableHeap,
  expected : @engine_types.ManyToManyMLDQueryHeap,
) -> Unit raise {
  let slots = heap.slots
  assert_eq(heap.size(), expected.size())
  assert_eq(slots.nodes, expected.nodes)
  assert_eq(slots.handles, expected.handles)
  assert_true(slots.weights == expected.weights)
  for handle, entry in expected.heap {
    assert_eq(heap.keys[handle].to_int(), entry.index)
    assert_eq(
      heap.keys[handle],
      table_heap_key(entry.weight.unwrap().value(), entry.index),
    )
  }
  for slot, node in expected.nodes {
    assert_eq(heap.index.peek_index(node), expected.index_if_was_inserted(node))
    let actual = slots.data_at(slot)
    let old = expected.data_at(slot)
    assert_eq(actual.parent, old.parent)
    assert_eq(actual.from_clique_arc, old.from_clique_arc)
    assert_eq(actual.approach.value(), old.approach.value())
    assert_eq(actual.duration.value(), old.duration.value())
    assert_eq(
      actual.distance.value().reinterpret_as_uint(),
      old.distance.value().reinterpret_as_uint(),
    )
  }
}

///|
test "MLD packed operations match every slot, handle, payload and pop" {
  let engine = @engine_types.MLDSearchEngineData::new()
  let reference = @engine_types.MLDSearchEngineData::new()
  reference.initialize_or_clear_many_to_many_thread_local_storage(100000, 65536)
  let old = reference.many_to_many_heap.unwrap()
  let heap = MLDTableHeap::new(engine, 100000, 65536)
  fn update(
    node : UInt32,
    weight : Int32,
    parent : UInt32,
    duration : Int32,
    distance : Float,
    clique : Bool,
  ) -> Unit raise {
    let approach : @base.EdgeWeight = @base.to_alias(if clique { 7 } else { 3 })
    reference_table_update(
      old, node, weight, parent, clique, duration, distance, approach,
    )
    update_mld_table_heap(
      heap, node, weight, parent, clique, duration, distance, approach,
    )
    check_table_heap(heap, old)
  }
  for round in 0..<3 {
    heap.clear()
    old.clear()
    assert_eq(heap.index.peek_index(63), -1)
    assert_eq(heap.index.peek_index(65536), -1)
    // Inserts bypass relaxation for repeated source and target segments.
    for
      (node, weight) in [
        (63U, 2147483647),
        (64U, -2147483648),
        (65535U, 0),
        (65536U, -1),
        (63U, -1),
        (0xfffffff0U, -2147483648),
      ] {
      let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new_from_parent(
        node,
        @base.to_alias(round),
        @base.to_alias(2.0F),
      )
      old.insert(node, @base.to_alias(weight), data)
      heap.insert(node, @base.to_alias(weight), data)
      check_table_heap(heap, old)
    }
    update(65535, 1, 0, -1, 0.0F, true)
    update(65535, -1, 9, 9, 8.0F, true)
    update(65535, -1, 10, 8, 9.0F, false)
    update(65535, -1, 11, 8, 8.0F, true)
    update(65535, -1, 10, 8, 8.0F, false)
    update(65535, -1, 10, 8, 8.0F, true)
    assert_false(heap.slots.data_at(2).from_clique_arc)
    for i in 0..<160 {
      let node = (i * 193 + round * 64).reinterpret_as_uint() +
        (if i % 2 == 0 { 0U } else { 65536U })
      update(node, i * 31 % 13, 25, i, 4.0F, false)
      if i % 3 == 0 {
        update(node, -i, 12, i + 1, 1.0F, true)
      }
      if i % 4 == 0 {
        let slot = heap.delete_min_index()
        assert_eq(slot, old.delete_min_index())
        check_table_heap(heap, old)
        update(old.node_at(slot), 2147483647, 0, 0, 0.0F, false)
        assert_true(heap.slots.was_removed_at(slot))
      }
    }
    while !old.empty() {
      assert_eq(heap.delete_min_index(), old.delete_min_index())
      check_table_heap(heap, old)
    }
    update(65535, -1, 1, 0, 0.0F, true)
    assert_eq(heap.size(), 0)
    assert_eq(heap.slots.weight_at(2).value(), -1)
  }
}
