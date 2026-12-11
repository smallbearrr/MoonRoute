// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/area_route.cpp

///|
const UNTOUCHED : Int32 = 99999

///|
fn mock_triangle(lo : Double, hi : Double, offset : UInt32) -> MockArea {
  mock_area(
    [area_test_at(lo, lo), area_test_at(hi, lo), area_test_at(lo, hi)],
    offset,
    true,
  )
}

///|
fn cell_between(
  facade : MockAreaFacade,
  from : @geo.Coordinate,
  to : @geo.Coordinate,
) -> Int32 {
  @engine_area.forget_cached_geodesics()
  let durations = [@base.to_alias(UNTOUCHED)]
  @engine_area.use_geodesic_in_table(facade, [from, to], [0], [1], durations, [])
  @base.from_alias(durations[0])
}

///|
fn straight_line(
  from : @geo.Coordinate,
  to : @geo.Coordinate,
  speed : Double,
) -> Int32 {
  (@geo.great_circle_distance(from, to) / speed * 10.0).round().to_int()
}

///|
test "unit_tests/engine/area_route.cpp::area_route_test/rewrites_a_cell_with_both_ends_on_one_plaza" {
  let facade = MockAreaFacade::{ areas: [mock_square(0, 1000, 0)], }
  let from = area_test_at(300, 300)
  let to = area_test_at(700, 700)
  assert_eq(cell_between(facade, from, to), straight_line(from, to, 1.4))
}

///|
test "unit_tests/engine/area_route.cpp::area_route_test/leaves_a_cell_that_touches_no_area" {
  let facade = MockAreaFacade::{ areas: [mock_square(0, 1000, 0)], }
  assert_eq(
    cell_between(facade, area_test_at(2000, 2000), area_test_at(2100, 2100)),
    UNTOUCHED,
  )
}

///|
test "unit_tests/engine/area_route.cpp::area_route_test/looks_past_an_area_that_only_the_bounding_box_claimed" {
  let facade = MockAreaFacade::{
    areas: [mock_triangle(0, 1000, 0), mock_square(200, 800, 3)],
  }
  let from = area_test_at(600, 600)
  let to = area_test_at(700, 700)
  assert_eq(cell_between(facade, from, to), straight_line(from, to, 1.4))
}

///|
test "unit_tests/engine/area_route.cpp::area_route_test/leaves_a_cell_whose_only_area_does_not_hold_it" {
  let facade = MockAreaFacade::{ areas: [mock_triangle(0, 1000, 0)], }
  assert_eq(
    cell_between(facade, area_test_at(600, 600), area_test_at(700, 700)),
    UNTOUCHED,
  )
}

///|
test "geodesic replaces a leg whose endpoints snapped to the same vertex" {
  @engine_area.forget_cached_geodesics()
  let facade = MockAreaFacade::{ areas: [mock_square(0, 1000, 0)], }
  let vertex = area_test_at(0, 0)
  let from = area_test_at(300, 300)
  let to = area_test_at(700, 700)
  let source = { ..standing_at(vertex, 1), input_location: from, }
  let target = { ..standing_at(vertex, 1), input_location: to, }
  let route = @engine_types.InternalRouteResult::new()
  route.leg_endpoints.push({ source_phantom: source, target_phantom: target, })
  route.unpacked_path_segments.push([])
  route.source_traversed_in_reverse.push(true)
  route.target_traversed_in_reverse.push(true)
  route.shortest_path_weight = @base.to_alias(0)
  let start_waypoint = [source]
  let end_waypoint = [target]

  @engine_area.use_geodesic_where_shorter(facade, route, [
    Some(start_waypoint),
    Some(end_waypoint),
  ])

  let endpoints = route.leg_endpoints[0]
  let expected_cost = straight_line(from, to, 1.4)
  assert_eq(endpoints.source_phantom.location, from)
  assert_eq(endpoints.target_phantom.location, to)
  assert_eq(@base.from_alias(endpoints.source_phantom.forward_duration), 0)
  assert_eq(
    @base.from_alias(endpoints.target_phantom.forward_duration),
    expected_cost,
  )
  assert_eq(@base.from_alias(route.shortest_path_weight), expected_cost)
  assert_true(route.unpacked_path_segments[0].is_empty())
  assert_false(route.source_traversed_in_reverse[0])
  assert_false(route.target_traversed_in_reverse[0])
  assert_eq(start_waypoint[0].location, from)
  assert_eq(end_waypoint[0].location, to)
  assert_eq(source.location, vertex)
  assert_eq(target.location, vertex)
}
