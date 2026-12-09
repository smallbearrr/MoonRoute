// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/trip_algorithm_tests.cpp

///|
fn route_cost(
  dist : @ds.DistTableWrapper[@base.EdgeDuration],
  route : Array[@base.NodeID],
) -> @base.EdgeDuration {
  if route.is_empty() {
    return @base.invalid_edge_duration
  }
  let mut sum = @base.to_alias(0)
  for i in 0..<route.length() {
    let weight = dist.get(route[i], route[(i + 1) % route.length()])
    if weight == @base.invalid_edge_duration {
      return @base.invalid_edge_duration
    }
    sum = sum + weight
  }
  sum
}

///|
test "unit_tests/library/trip_algorithm_tests.cpp::trip_algorithm_tests/dp_equals_bruteforce_small" {
  let n = 4
  let raw : Array[Int32] = [0, 1, 3, 4, 1, 0, 2, 5, 3, 2, 0, 1, 4, 5, 1, 0]
  let table : Array[@base.EdgeDuration] = []
  for value in raw {
    table.push(@base.to_alias(value))
  }
  let dist = @ds.DistTableWrapper::new(table, n)
  let brute_force = brute_force_trip(n, dist)
  let dynamic = dynamic_programming_trip(n, dist)
  let brute_force_cost = route_cost(dist, brute_force)
  let dynamic_cost = route_cost(dist, dynamic)
  assert_true(brute_force_cost != @base.invalid_edge_duration)
  assert_true(dynamic_cost != @base.invalid_edge_duration)
  assert_true(brute_force_cost == dynamic_cost)
}

///|
test "unit_tests/library/trip_algorithm_tests.cpp::trip_algorithm_tests/dp_single_node" {
  let table : Array[@base.EdgeDuration] = [@base.to_alias(0)]
  let dist = @ds.DistTableWrapper::new(table, 1)
  let dynamic = dynamic_programming_trip(1, dist)
  assert_eq(dynamic.length(), 1)
  assert_eq(dynamic[0], 0U)
  assert_true(route_cost(dist, dynamic) == @base.to_alias(0))
}

///|
test "unit_tests/library/trip_algorithm_tests.cpp::trip_algorithm_tests/dp_handles_unreachable_edges" {
  let table : Array[@base.EdgeDuration] = []
  for i in 0..<3 {
    for j in 0..<3 {
      if i == j {
        table.push(@base.to_alias(0))
      } else if (i == 0 && j == 1) || (i == 1 && j == 2) || (i == 2 && j == 0) {
        table.push(@base.to_alias(1))
      } else {
        table.push(@base.invalid_edge_duration)
      }
    }
  }
  let dist = @ds.DistTableWrapper::new(table, 3)
  let dynamic = dynamic_programming_trip(3, dist)
  let cost = route_cost(dist, dynamic)
  assert_true(cost != @base.invalid_edge_duration)
  assert_true(cost == @base.to_alias(3))
}

///|
test "unit_tests/library/trip_algorithm_tests.cpp::trip_algorithm_tests/two_opt_improves_suboptimal_route" {
  let raw : Array[Int32] = [
    0, 10, 1, 10, 10, 0, 10, 1, 1, 10, 0, 10, 10, 1, 10, 0,
  ]
  let table : Array[@base.EdgeDuration] = []
  for value in raw {
    table.push(@base.to_alias(value))
  }
  let dist = @ds.DistTableWrapper::new(table, 4)
  let route : Array[@base.NodeID] = [0, 1, 2, 3]
  let optimized = two_opt_trip(route, dist)
  assert_true(route_cost(dist, route) == @base.to_alias(40))
  assert_true(route_cost(dist, optimized) == @base.to_alias(22))
  assert_true(route_cost(dist, optimized) < route_cost(dist, route))
}

///|
test "unit_tests/library/trip_algorithm_tests.cpp::trip_algorithm_tests/two_opt_does_not_worsen_asymmetric_route" {
  let raw : Array[Int32] = [
    0, 7, 31, 38, 40, 37, 0, 6, 13, 24, 39, 15, 0, 26, 22, 8, 6, 5, 0, 15, 17, 37,
    21, 32, 0,
  ]
  let table : Array[@base.EdgeDuration] = []
  for value in raw {
    table.push(@base.to_alias(value))
  }
  let dist = @ds.DistTableWrapper::new(table, 5)
  let route : Array[@base.NodeID] = [0, 1, 2, 3, 4]
  let optimized = two_opt_trip(route, dist)
  assert_true(route_cost(dist, optimized) != @base.invalid_edge_duration)
  assert_true(route_cost(dist, optimized) <= route_cost(dist, route))
}
