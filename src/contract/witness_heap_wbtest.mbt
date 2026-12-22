// MoonRoute infrastructure, no OSRM source.

///|
test "witness heap matches generic heap ordering and slot handles" {
  let witness = WitnessHeap::new(8)
  let generic : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool] = @ds.QueryHeap::new(
    8,
  )
  let entries = [
    (0U, -2147483647 - 1, true),
    (1U, -7, false),
    (2U, -7, true),
    (3U, 0, false),
    (4U, 2147483647, true),
    (5U, -7, false),
  ]
  for (node, weight, data) in entries {
    witness.insert(node, weight, data)
    generic.insert(node, @base.to_alias(weight), data)
  }
  assert_eq(
    witness.index_if_was_inserted(2U),
    generic.index_if_was_inserted(2U),
  )
  assert_eq(witness.occupancy(), generic.occupancy())
  assert_eq(witness.data_at(2), generic.data_at(2))
  witness.decrease_key_at(4, -8)
  generic.decrease_key_at(4, @base.to_alias(-8))
  for _ in 0..<entries.length() {
    let witness_slot = witness.delete_min_index()
    let generic_slot = generic.delete_min_index()
    assert_eq(witness_slot, generic_slot)
    assert_eq(witness.node_at(witness_slot), generic.node_at(generic_slot))
    assert_eq(
      witness.weight_at(witness_slot),
      generic.weight_at(generic_slot).value(),
    )
    assert_eq(witness.data_at(witness_slot), generic.data_at(generic_slot))
    assert_eq(
      witness.index_if_was_inserted(witness.node_at(witness_slot)),
      generic.index_if_was_inserted(generic.node_at(generic_slot)),
    )
  }
  assert_true(witness.empty())
  assert_true(generic.empty())
}

///|
test "witness heap clear validates stale dense positions across queries" {
  let witness = WitnessHeap::new(4)
  let generic : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool] = @ds.QueryHeap::new(
    4,
  )
  witness.insert(1U, 4, true)
  generic.insert(1U, @base.to_alias(4), true)
  witness.clear()
  generic.clear()
  witness.insert(3U, -2, false)
  generic.insert(3U, @base.to_alias(-2), false)
  assert_eq(witness.index_if_was_inserted(1U), @ds.INVALID_HANDLE)
  assert_eq(
    witness.index_if_was_inserted(3U),
    generic.index_if_was_inserted(3U),
  )
  assert_eq(witness.get_key(3U), generic.get_key(3U).value())
  assert_eq(witness.delete_min_index(), generic.delete_min_index())
  assert_true(witness.empty())
  assert_true(generic.empty())
}

///|
test "witness heap preserves target slots through duplicate probes and settlement" {
  let witness = WitnessHeap::new(5)
  let generic : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool] = @ds.QueryHeap::new(
    5,
  )
  let witness_limits : Array[Int32] = []
  let generic_limits : Array[Int32] = []
  for (target, through) in [(4U, 12), (1U, 7), (4U, 5), (1U, 8), (2U, 9)] {
    let witness_slot = witness.index_if_was_inserted(target)
    if witness_slot == @ds.INVALID_HANDLE {
      witness.insert(target, @base.invalid_edge_weight.value(), true)
      witness_limits.push(through)
    } else {
      witness_limits[witness_slot] = witness_limits[witness_slot].min(through)
    }
    let generic_slot = generic.index_if_was_inserted(target)
    if generic_slot == @ds.INVALID_HANDLE {
      generic.insert(target, @base.invalid_edge_weight, true)
      generic_limits.push(through)
    } else {
      generic_limits[generic_slot] = generic_limits[generic_slot].min(through)
    }
    assert_eq(witness_slot, generic_slot)
  }
  assert_eq(
    witness.index_if_was_inserted(4U),
    generic.index_if_was_inserted(4U),
  )
  assert_eq(
    witness.index_if_was_inserted(1U),
    generic.index_if_was_inserted(1U),
  )
  assert_eq(witness_limits, generic_limits)
  assert_eq(witness_limits, [5, 7, 9])
  witness.decrease_key_at(0, 3)
  generic.decrease_key_at(0, @base.to_alias(3))
  witness.decrease_key_at(1, 3)
  generic.decrease_key_at(1, @base.to_alias(3))
  witness.set_data_at(1, false)
  generic.set_data_at(1, false)
  assert_eq(witness.occupancy(), 3)
  assert_eq(generic.occupancy(), 3)

  for _ in 0..<3 {
    let witness_slot = witness.delete_min_index()
    let generic_slot = generic.delete_min_index()
    assert_eq(witness_slot, generic_slot)
    assert_eq(witness.node_at(witness_slot), generic.node_at(generic_slot))
    assert_eq(
      witness.weight_at(witness_slot),
      generic.weight_at(generic_slot).value(),
    )
    assert_eq(witness.data_at(witness_slot), generic.data_at(generic_slot))
    assert_eq(
      witness.index_if_was_inserted(witness.node_at(witness_slot)),
      generic.index_if_was_inserted(generic.node_at(generic_slot)),
    )
  }
  assert_true(witness.empty())
  assert_true(generic.empty())
}

///|
test "witness heap preserves full signed key and stable insertion order" {
  let witness = WitnessHeap::new(6)
  let generic : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool] = @ds.QueryHeap::new(
    6,
  )
  let weights = [2147483647, -2147483648, 0, -1, 2147483647, -2147483648]
  for node in 0..<weights.length() {
    witness.insert(node.to_uint(), weights[node], node % 2 == 0)
    generic.insert(node.to_uint(), @base.to_alias(weights[node]), node % 2 == 0)
  }
  assert_eq(witness.occupancy(), weights.length())
  assert_eq(generic.occupancy(), weights.length())
  for _ in 0..<weights.length() {
    let witness_slot = witness.delete_min_index()
    let generic_slot = generic.delete_min_index()
    assert_eq(witness_slot, generic_slot)
    assert_eq(witness.node_at(witness_slot), generic.node_at(generic_slot))
  }
}

///|
test "witness search matches generic capacity cutoff and relaxation count" {
  let node_count = RELAXED_NODE_LIMIT + 2
  let edges : Array[ContractorEdge] = []
  for target in 1..<node_count {
    edges.push({
      source: 0U,
      target: target.reinterpret_as_uint(),
      data: ContractorEdgeData::new(
        @base.to_alias(1),
        @base.to_alias(1),
        @base.to_alias(1.0F),
        1U,
        target.reinterpret_as_uint(),
        false,
        true,
        false,
      ),
    })
  }
  let graph = ContractorGraph::from_edges(
    node_count.reinterpret_as_uint(),
    edges[:],
  )
  let witness = WitnessHeap::new(node_count)
  let generic : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool] = @ds.QueryHeap::new(
    node_count,
  )
  let witness_count = @ref.Ref(0L)
  let generic_count = @ref.Ref(0L)
  let witness_stopped = witness_relax_node(
    witness,
    graph,
    Array::make(node_count, true),
    0U,
    0,
    @base.SPECIAL_NODEID,
    { limits: [], remaining: 0U, },
    Some(witness_count),
  )
  let generic_stopped = relax_node(
    generic,
    graph,
    Array::make(node_count, true),
    0U,
    @base.to_alias(0),
    @base.SPECIAL_NODEID,
    { limits: [], remaining: 0U, },
    Some(generic_count),
  )
  assert_true(witness_stopped)
  assert_eq(witness_stopped, generic_stopped)
  assert_eq(witness.occupancy(), RELAXED_NODE_LIMIT)
  assert_eq(witness.occupancy(), generic.occupancy())
  assert_eq(witness_count.val, generic_count.val)
  assert_eq(witness_count.val, (RELAXED_NODE_LIMIT + 1).to_int64())
}
