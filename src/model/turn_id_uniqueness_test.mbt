// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/updater/turn_id_uniqueness.cpp

///|
test "unit_tests/updater/turn_id_uniqueness.cpp::turn_id_uniqueness/turn_id_assignment_simulates_extraction" {
  let edges = Array::makei(1000, index => {
    EdgeBasedEdge::with_values(
      0,
      0,
      index.reinterpret_as_uint(),
      @base.to_alias(0),
      @base.to_alias(0),
      @base.to_alias(0.0),
      false,
      false,
    )
  })
  let turn_ids = Array::make(1000, false)
  for edge in edges {
    let turn_id = edge.data.turn_id.reinterpret_as_int()
    assert_true(!turn_ids[turn_id])
    turn_ids[turn_id] = true
  }
  assert_eq(turn_ids.length(), edges.length())
}

///|
test "unit_tests/updater/turn_id_uniqueness.cpp::turn_id_uniqueness/parallel_update_safety_with_unique_turn_ids" {
  let num_edges = 10000
  let penalties = Array::make(num_edges, 0)
  let edges = Array::makei(num_edges, index => {
    EdgeBasedEdge::with_values(
      0,
      0,
      index.reinterpret_as_uint(),
      @base.to_alias(0),
      @base.to_alias(0),
      @base.to_alias(0.0),
      false,
      false,
    )
  })
  for edge in edges {
    let index = edge.data.turn_id.reinterpret_as_int()
    penalties[index] = index + 100
  }
  for index = 0; index < penalties.length(); index = index + 1 {
    assert_eq(penalties[index], index + 100)
  }
}
