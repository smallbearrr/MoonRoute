// MoonRoute infrastructure, no OSRM source.

///|
test "MLD early termination preserves the live frontier and parent path across requests" {
  let engine = @engine_types.MLDSearchEngineData::new()
  let ring = mld_table_test_facade(ring_size=100)
  let candidates = [[ring_phantom(0)], [ring_phantom(1)]]
  let (times, distances) = many_to_many_search_mld(
    engine,
    ring,
    candidates,
    [0],
    [1],
    true,
  )
  assert_eq(times[0].value(), 10)
  assert_eq(distances[0].value(), 2.5F)
  let heap = engine.many_to_many_heap.unwrap()
  heap.check_invariants()
  assert_eq(heap.nodes, [0U, 1U, 99U, 2U])
  assert_eq(heap.handles, [-1, -1, 0, 1])
  assert_eq(heap.get_key(2).value(), 20)
  assert_eq(heap.get_data(2).duration.value(), 20)
  assert_true(heap.was_removed(1))
  assert_eq(
    retrieve_packed_path_from_single_many_to_many_heap_mld(
      heap,
      2,
      direction=FORWARD_DIRECTION,
    ),
    [(1U, 2U, false), (0U, 1U, false)],
  )
  heap.decrease_key(2, @base.to_alias(9))
  assert_eq(heap.delete_min(), 2U)
  assert_eq(heap.delete_min(), 99U)
  // Direct matches return before the first pop, with both neighbors pending.
  ignore(many_to_many_search_mld(engine, ring, candidates, [0], [0], false))
  assert_true(physical_equal(heap, engine.many_to_many_heap.unwrap()))
  heap.check_invariants()
  assert_eq(heap.nodes, [1U, 99U])
  assert_eq(heap.handles, [0, 1])
  assert_false(heap.was_inserted(0))
  assert_false(heap.was_inserted(2))
  let road = mld_table_test_facade(excluded=4U)
  let stops = [[ring_phantom(3)], [ring_phantom(5)]]
  for
    (sources, targets) in [
      ([0], [1, 1]),
      ([0, 0], [1]),
      ([0, 0], [1, 1]),
      ([0, 0, 0], [1, 1]),
    ] {
    for distance in [true, false] {
      let (times, lengths) = many_to_many_search_mld(
        engine, road, stops, sources, targets, distance,
      )
      assert_eq(times.length(), sources.length() * targets.length())
      assert_true(times.all(t => t == @base.maximal_edge_duration))
      assert_eq(lengths.length(), if distance { times.length() } else { 0 })
      assert_true(physical_equal(heap, engine.many_to_many_heap.unwrap()))
      assert_true(heap.empty())
      assert_false(heap.was_inserted(99))
      assert_false(heap.was_inserted(4))
      let reverse = sources.length() > targets.length()
      assert_true(heap.was_removed(if reverse { 5U } else { 3U }))
    }
  }
}

///|
test "MLD duplicate seeds retain each signed key and the last node mapping" {
  let facade = mld_table_test_facade(isolated_nodes=2)
  let engine = @engine_types.MLDSearchEngineData::new()
  let low = ring_phantom(6)
  low.forward_weight = @base.to_alias(2147483647)
  low.forward_weight_offset = @base.to_alias(1)
  low.forward_duration = @base.to_alias(17)
  let high = ring_phantom(6)
  high.forward_weight = @base.to_alias(-2147483647)
  let candidates = [[low, high, low], [ring_phantom(7)]]
  for targets in [[1], [1, 1]] {
    let (times, _) = many_to_many_search_mld(
      engine,
      facade,
      candidates,
      [0],
      targets,
      false,
    )
    assert_true(times.all(t => t == @base.maximal_edge_duration))
    let heap = engine.many_to_many_heap.unwrap()
    assert_eq(heap.nodes, [6U, 6U, 6U])
    assert_eq(heap.weights.map(w => w.value()), [
      -2147483648, 2147483647, -2147483648,
    ])
    assert_eq(heap.index_if_was_inserted(6), 2)
    assert_eq(heap.get_data(6).duration.value(), -17)
    assert_eq(heap.handles, [-1, -1, -1])
    heap.clear()
    assert_false(heap.was_inserted(6))
    insert_source_in_heap(heap, candidates[0])
    assert_eq(heap.delete_min_index(), 0)
    assert_eq(heap.delete_min_index(), 2)
    assert_eq(heap.delete_min_index(), 1)
  }
}
