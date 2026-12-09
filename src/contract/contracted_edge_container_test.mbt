// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/contractor/contracted_edge_container.cpp

///|
fn make_test_edge(
  source : UInt32,
  target : UInt32,
  turn_id : UInt32,
  duration : Int32,
  distance : Float,
  weight : Int32,
  forward : Bool,
  backward : Bool,
) -> @ch_data.QueryEdge {
  @ch_data.QueryEdge::new(
    source,
    target,
    @ch_data.EdgeData::new(
      turn_id,
      false,
      @base.to_alias(weight),
      @base.to_alias(duration),
      @base.to_alias(distance),
      forward,
      backward,
    ),
  )
}

///|
test "unit_tests/contractor/contracted_edge_container.cpp::contracted_edge_container/merge_edge_of_multiple_graph" {
  let container = ContractedEdgeContainer::new()
  let edges = [
    make_test_edge(0, 1, 1, 3, 3.0, 6, true, false),
    make_test_edge(1, 2, 2, 3, 3.0, 6, true, false),
    make_test_edge(2, 0, 3, 3, 3.0, 6, false, true),
    make_test_edge(2, 1, 4, 3, 3.0, 6, false, true),
  ]
  container.insert(edges)
  container.merge([
    make_test_edge(0, 1, 1, 3, 3.0, 6, true, false),
    make_test_edge(1, 2, 2, 3, 3.0, 6, true, false),
    make_test_edge(2, 0, 3, 12, 12.0, 24, false, true),
    make_test_edge(2, 1, 4, 12, 12.0, 24, false, true),
  ])
  container.merge([make_test_edge(1, 4, 5, 3, 3.0, 6, true, false)])

  let expected_edges = [
    make_test_edge(0, 1, 1, 3, 3.0, 6, true, false),
    make_test_edge(1, 2, 2, 3, 3.0, 6, true, false),
    make_test_edge(1, 4, 5, 3, 3.0, 6, true, false),
    make_test_edge(2, 0, 3, 3, 3.0, 6, false, true),
    make_test_edge(2, 0, 3, 12, 12.0, 24, false, true),
    make_test_edge(2, 1, 4, 3, 3.0, 6, false, true),
    make_test_edge(2, 1, 4, 12, 12.0, 24, false, true),
  ]
  assert_true(container.edges == expected_edges)
  let filters = container.make_edge_filters()
  assert_eq(filters.length(), 2)
  assert_eq(filters[0], [true, true, false, true, true, true, true])
  assert_eq(filters[1], [true, true, true, true, false, true, false])
}

///|
test "unit_tests/contractor/contracted_edge_container.cpp::contracted_edge_container/merge_edge_of_multiple_disjoint_graph" {
  let container = ContractedEdgeContainer::new()
  container.merge([
    make_test_edge(0, 1, 1, 3, 3.0, 6, true, false),
    make_test_edge(1, 2, 2, 3, 3.0, 6, true, false),
    make_test_edge(2, 0, 3, 12, 12.0, 24, false, true),
    make_test_edge(2, 1, 4, 12, 12.0, 24, false, true),
  ])
  container.merge([make_test_edge(1, 4, 5, 3, 3.0, 6, true, false)])

  let expected_edges = [
    make_test_edge(0, 1, 1, 3, 3.0, 6, true, false),
    make_test_edge(1, 2, 2, 3, 3.0, 6, true, false),
    make_test_edge(1, 4, 5, 3, 3.0, 6, true, false),
    make_test_edge(2, 0, 3, 12, 12.0, 24, false, true),
    make_test_edge(2, 1, 4, 12, 12.0, 24, false, true),
  ]
  assert_true(container.edges == expected_edges)
  let filters = container.make_edge_filters()
  assert_eq(filters.length(), 2)
  assert_eq(filters[0], [true, true, false, true, true])
  assert_eq(filters[1], [false, false, true, false, false])
}
