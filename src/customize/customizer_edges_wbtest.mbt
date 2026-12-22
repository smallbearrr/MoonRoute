// MoonRoute infrastructure, no OSRM source.

///|
#valtype
priv struct LegacyEdgeOrder {
  endpoints : UInt64
  direction_weight : UInt64
  input_index : Int32
  backward : Bool
}

///|
impl Compare for LegacyEdgeOrder with fn compare(self, other) {
  if self.endpoints != other.endpoints {
    self.endpoints.compare(other.endpoints)
  } else {
    self.direction_weight.compare(other.direction_weight)
  }
}

///|
impl Eq for LegacyEdgeOrder with fn equal(self, other) {
  self.endpoints == other.endpoints &&
  self.direction_weight == other.direction_weight
}

///|
fn legacy_prepare_split_edges(
  edges : ArrayView[@model.EdgeBasedEdge],
) -> Array[@mld_data.DynamicEdgeBasedGraphEdge] {
  let order : Array[LegacyEdgeOrder] = []
  for index, edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    let weight = edge.data.weight.value().max(1).reinterpret_as_uint() ^
      0x80000000U
    let weight = weight.to_uint64()
    order.push({
      endpoints: (edge.source.to_uint64() << 32) | edge.target.to_uint64(),
      direction_weight: (if edge.data.forward { 0UL } else { 1UL << 32 }) |
      weight,
      input_index: index,
      backward: edge.data.backward,
    })
    order.push({
      endpoints: (edge.target.to_uint64() << 32) | edge.source.to_uint64(),
      direction_weight: (if edge.data.backward { 0UL } else { 1UL << 32 }) |
      weight,
      input_index: -index - 1,
      backward: edge.data.forward,
    })
  }
  order.sort()
  let output : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  let mut begin = 0
  while begin < order.length() {
    let first = order[begin]
    let mut end = begin + 1
    let mut backward_index = if first.backward { begin } else { -1 }
    while end < order.length() && order[end].endpoints == first.endpoints {
      if backward_index < 0 && order[end].backward {
        backward_index = end
      }
      end += 1
    }
    let source = (first.endpoints >> 32).to_uint()
    let target = first.endpoints.to_uint()
    if source != target {
      let merged = backward_index > begin &&
        first.direction_weight.to_uint() ==
        order[backward_index].direction_weight.to_uint()
      let data = legacy_order_data(first, edges, merged)
      output.push({
        source,
        target,
        data: @mld_data.EdgeBasedGraphEdgeData::from_base(data),
      })
      if backward_index > begin && !data.backward {
        output.push({
          source,
          target,
          data: @mld_data.EdgeBasedGraphEdgeData::from_base(
            legacy_order_data(order[backward_index], edges, false),
          ),
        })
      }
    }
    begin = end
  }
  output
}

///|
fn legacy_order_data(
  order : LegacyEdgeOrder,
  edges : ArrayView[@model.EdgeBasedEdge],
  merge_backward : Bool,
) -> @model.EdgeData {
  let index = if order.input_index < 0 {
    -1 - order.input_index
  } else {
    order.input_index
  }
  let data = edges[index].data
  let weight = (order.direction_weight.to_uint() ^ 0x80000000U).reinterpret_as_int()
  let forward = order.direction_weight >> 32 == 0UL
  let backward = order.backward || merge_backward
  if weight == data.weight.value() &&
    forward == data.forward &&
    backward == data.backward {
    @model.EdgeData::with_values(
      data.turn_id,
      data.weight,
      data.distance,
      data.duration,
      data.forward,
      data.backward,
    )
  } else {
    { ..data, weight: @base.to_alias(weight), forward, backward, }
  }
}

///|
test "edge preparation preserves parallel edge selection and order" {
  let random = @random.Rand::chacha8(seed=b"customizer-parallel-edge-order!!")
  let edges = Array::makei(4096, turn => {
    @model.EdgeBasedEdge::with_values(
      random.uint(limit=12),
      random.uint(limit=12),
      turn.reinterpret_as_uint(),
      @base.to_alias(random.int(limit=7) - 3),
      @base.to_alias(turn + 1),
      @base.to_alias(Float::from_int(turn) / 7.0F),
      random.boolean(),
      random.boolean(),
    )
  })
  let expected : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    edges[:],
  )
  let actual = prepare_customizer_edges(edges[:])
  assert_eq(actual.length(), expected.length())
  for index in 0..<expected.length() {
    let left = actual[index]
    let right = expected[index]
    assert_eq(left.source, right.source)
    assert_eq(left.target, right.target)
    assert_true(left.data.base == right.data.base)
  }
}

///|
test "split edge bucketing matches the global order and preserves input" {
  let edges = Array::makei(64, index => {
    @model.EdgeBasedEdge::with_values(
      (index * 2).reinterpret_as_uint(),
      (index * 2 + 1).reinterpret_as_uint(),
      index.reinterpret_as_uint(),
      @base.to_alias(index + 1),
      @base.to_alias(index + 3),
      @base.to_alias(Float::from_int(index)),
      true,
      index % 3 == 0,
    )
  })
  let before = edges.map(edge => edge.data)
  let expected = legacy_prepare_split_edges(edges[:])
  let bucketed = try_bucketed_split_order(edges[:], Some(128U))
  let actual = prepare_customizer_edges(
    edges[:],
    split=true,
    node_count=Some(128U),
  )
  assert_eq(actual.length(), expected.length())
  for index in 0..<expected.length() {
    assert_eq(actual[index].source, expected[index].source)
    assert_eq(actual[index].target, expected[index].target)
    assert_true(actual[index].data.base == expected[index].data.base)
  }
  match bucketed {
    Some(_) => ()
    None => fail("unexpected bucket fallback")
  }
  for index in 0..<edges.length() {
    assert_true(edges[index].data == before[index])
  }
}

///|
test "split edge bucketing falls back for non-loop equal keys" {
  let edges = [
    @model.EdgeBasedEdge::with_values(
      1U,
      2U,
      11U,
      @base.to_alias(5),
      @base.to_alias(7),
      @base.to_alias(1.0F),
      true,
      false,
    ),
    @model.EdgeBasedEdge::with_values(
      1U,
      2U,
      22U,
      @base.to_alias(5),
      @base.to_alias(9),
      @base.to_alias(2.0F),
      true,
      false,
    ),
  ]
  assert_true(try_bucketed_split_order(edges[:], Some(3U)) is None)
  let result = prepare_customizer_edges(
    edges[:],
    split=true,
    node_count=Some(3U),
  )
  let expected = legacy_prepare_split_edges(edges[:])
  assert_eq(result.length(), expected.length())
  for index in 0..<expected.length() {
    assert_eq(result[index].source, expected[index].source)
    assert_eq(result[index].target, expected[index].target)
    assert_true(result[index].data.base == expected[index].data.base)
  }
  assert_eq(result[0].data.base.turn_id, expected[0].data.base.turn_id)
  assert_true(result[0].data.base.duration == expected[0].data.base.duration)
  assert_true(result[0].data.base.distance == expected[0].data.base.distance)
  assert_eq(result[0].data.base.forward, expected[0].data.base.forward)
  assert_eq(result[0].data.base.backward, expected[0].data.base.backward)
}

///|
test "split edge bucketing preserves normalization filtering and self loops" {
  let edges = [
    @model.EdgeBasedEdge::with_values(
      0U,
      1U,
      31U,
      @base.to_alias(-4),
      @base.to_alias(8),
      @base.to_alias(1.0F),
      true,
      false,
    ),
    @model.EdgeBasedEdge::with_values(
      1U,
      2U,
      32U,
      @base.to_alias(0),
      @base.to_alias(9),
      @base.to_alias(2.0F),
      false,
      true,
    ),
    @model.EdgeBasedEdge::with_values(
      2U,
      2U,
      33U,
      @base.to_alias(0x7fffffff),
      @base.to_alias(10),
      @base.to_alias(3.0F),
      true,
      true,
    ),
    @model.EdgeBasedEdge::with_values(
      3U,
      4U,
      34U,
      @base.invalid_edge_weight,
      @base.to_alias(11),
      @base.to_alias(4.0F),
      true,
      true,
    ),
  ]
  let before = edges.map(edge => edge.data)
  let bucketed = prepare_customizer_edges(
    edges[:],
    split=true,
    node_count=Some(5U),
  )
  let sparse_fallback = prepare_customizer_edges(
    edges[:],
    split=true,
    node_count=Some(2U),
  )
  let global_fallback = legacy_prepare_split_edges(edges[:])
  assert_eq(bucketed.length(), 4)
  assert_eq(sparse_fallback.length(), global_fallback.length())
  for index in 0..<global_fallback.length() {
    assert_eq(sparse_fallback[index].source, global_fallback[index].source)
    assert_eq(sparse_fallback[index].target, global_fallback[index].target)
    assert_true(
      sparse_fallback[index].data.base == global_fallback[index].data.base,
    )
    assert_eq(bucketed[index].source, global_fallback[index].source)
    assert_eq(bucketed[index].target, global_fallback[index].target)
    assert_true(bucketed[index].data.base == global_fallback[index].data.base)
  }
  assert_true(try_bucketed_split_order(edges[:], Some(2U)) is None)
  for index in 0..<edges.length() {
    assert_true(edges[index].data == before[index])
  }
}

///|
test "customization graph matches the independent constructor oracle" {
  let level_one : Array[UInt32] = [0, 0, 1, 1]
  let level_two : Array[UInt32] = [0, 1, 2, 3]
  let levels : Array[ArrayView[UInt32]] = [level_one[:], level_two[:]]
  let counts : Array[UInt32] = [2, 4]
  let partition = @mld_data.MultiLevelPartition::from_partitions(
    levels[:],
    counts[:],
  )
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = [
    {
      source: 0U,
      target: 2U,
      data: @mld_data.EdgeBasedGraphEdgeData::from_base(
        @model.EdgeData::with_values(
          1U,
          @base.to_alias(3),
          @base.to_alias(1.0F),
          @base.to_alias(4),
          true,
          false,
        ),
      ),
    },
    {
      source: 0U,
      target: 1U,
      data: @mld_data.EdgeBasedGraphEdgeData::from_base(
        @model.EdgeData::with_values(
          2U,
          @base.to_alias(5),
          @base.to_alias(2.0F),
          @base.to_alias(6),
          true,
          false,
        ),
      ),
    },
    {
      source: 0U,
      target: 2U,
      data: @mld_data.EdgeBasedGraphEdgeData::from_base(
        @model.EdgeData::with_values(
          3U,
          @base.to_alias(7),
          @base.to_alias(3.0F),
          @base.to_alias(8),
          false,
          true,
        ),
      ),
    },
    {
      source: 3U,
      target: 0U,
      data: @mld_data.EdgeBasedGraphEdgeData::from_base(
        @model.EdgeData::with_values(
          4U,
          @base.to_alias(9),
          @base.to_alias(4.0F),
          @base.to_alias(10),
          true,
          false,
        ),
      ),
    },
  ]
  let actual = build_customization_graph(partition, 4U, edges[:])
  let expected = @mld_data.MultiLevelGraph::new(partition, 4U, edges[:])
  assert_eq(actual.get_number_of_nodes(), expected.get_number_of_nodes())
  assert_eq(actual.get_number_of_edges(), expected.get_number_of_edges())
  for node in 0U..<4U {
    let actual_range = actual.get_adjacent_edge_range(node)
    let expected_range = expected.get_adjacent_edge_range(node)
    assert_eq(actual_range.size(), expected_range.size())
    for offset in 0..<actual_range.size().to_int() {
      let actual_edge = (actual_range.front() + offset).reinterpret_as_uint()
      let expected_edge = (expected_range.front() + offset).reinterpret_as_uint()
      assert_eq(
        actual.get_target(actual_edge),
        expected.get_target(expected_edge),
      )
      assert_true(
        actual.get_edge_data(actual_edge).base ==
        expected.get_edge_data(expected_edge).base,
      )
    }
  }
  for level in 0..<actual.get_number_of_levels().to_int() {
    for node in 0U..<4U {
      let actual_range = actual.get_border_edge_range(level.to_byte(), node)
      let expected_range = expected.get_border_edge_range(level.to_byte(), node)
      assert_eq(actual_range.size(), expected_range.size())
      for offset in 0..<actual_range.size().to_int() {
        assert_eq(
          actual.get_target(
            (actual_range.front() + offset).reinterpret_as_uint(),
          ),
          expected.get_target(
            (expected_range.front() + offset).reinterpret_as_uint(),
          ),
        )
      }
    }
  }
}
