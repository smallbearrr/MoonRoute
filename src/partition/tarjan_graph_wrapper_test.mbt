///|
test "adjacent edge IDs can be passed directly to get_target" {
  let coordinate = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(0.0),
    @geo.FloatLatitude(0.0),
  )
  let edges = [
    @partition.GraphConstructionWrapper::new(
      0U,
      @partition.BisectionEdge::new(target=1U),
    ),
    @partition.GraphConstructionWrapper::new(
      0U,
      @partition.BisectionEdge::new(target=2U),
    ),
  ]
  let graph = @partition.make_bisection_graph(
    [coordinate, coordinate, coordinate],
    edges,
  )
  let wrapper = @partition.TarjanGraphWrapper::new(graph)
  let adjacent = wrapper.get_adjacent_edge_range(0U)

  assert_eq(wrapper.get_target(adjacent.front()), 1U)
  assert_eq(wrapper.get_target(adjacent.back()), 2U)
  assert_eq(wrapper.get_target(adjacent.begin().next().value()), 2U)
  assert_eq(wrapper.get_target(adjacent.end().previous().value()), 2U)
  assert_eq(adjacent.begin().value(), 0U)
  assert_eq(adjacent.end().value(), 2U)
  assert_true(adjacent.begin().advance(2) == adjacent.end())
  assert_eq(adjacent.end().distance(adjacent.begin()), 2)
  assert_eq(adjacent.begin().distance(adjacent.end()), -2)
  assert_eq(adjacent.size(), 2)
  assert_eq(adjacent.to_array(), [0U, 1U])

  let empty = wrapper.get_adjacent_edge_range(1U)
  assert_true(empty.begin() == empty.end())
  assert_eq(empty.size(), 0)
  assert_eq(empty.to_array(), [])
}
