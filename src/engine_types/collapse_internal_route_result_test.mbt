// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/internal_route_result.hpp, unit_tests/engine/collapse_internal_route_result.cpp

///|
fn path_data(
  node : UInt32,
  weight : Int32,
  weight_of_turn : Int32,
  duration : Int32,
  duration_of_turn : Int32,
  datasource_id : Byte,
) -> PathData {
  PathData::new(
    0,
    node,
    @base.to_alias(weight),
    @base.to_alias(weight_of_turn),
    @base.to_alias(duration),
    @base.to_alias(duration_of_turn),
    datasource_id,
    None,
  )
}

///|
fn phantom_node(id : UInt32) -> PhantomNode {
  let node = PhantomNode::new()
  node.forward_segment_id = @base.SegmentID::new(id, true)
  node
}

///|
fn set_phantom_metrics(node : PhantomNode) -> Unit {
  node.forward_weight = @base.to_alias(1)
  node.forward_duration = @base.to_alias(1)
  node.forward_distance = @base.to_alias(1.0F)
  node.reverse_weight = @base.to_alias(1)
  node.reverse_duration = @base.to_alias(1)
  node.reverse_distance = @base.to_alias(1.0F)
}

///|
test "unit_tests/engine/collapse_internal_route_result.cpp::collapse_test/unchanged_collapse_route_result" {
  let source = phantom_node(1)
  let target = phantom_node(6)
  let pathy = path_data(2, 2, 3, 4, 5, 2)
  let kathy = path_data(1, 1, 2, 3, 4, 1)
  let one_leg_result = InternalRouteResult::new()
  one_leg_result.unpacked_path_segments = [[pathy, kathy]]
  one_leg_result.leg_endpoints = [
    PhantomEndpoints::{ source_phantom: source, target_phantom: target, },
  ]
  one_leg_result.source_traversed_in_reverse = [true]
  one_leg_result.target_traversed_in_reverse = [true]
  one_leg_result.shortest_path_weight = @base.to_alias(50)
  let collapsed = collapse_internal_route_result(one_leg_result, [true, true])
  assert_eq(
    one_leg_result.unpacked_path_segments[0][0].turn_via_node,
    collapsed.unpacked_path_segments[0][0].turn_via_node,
  )
  assert_eq(
    one_leg_result.unpacked_path_segments[0][1].turn_via_node,
    collapsed.unpacked_path_segments[0][1].turn_via_node,
  )
}

///|
test "unit_tests/engine/collapse_internal_route_result.cpp::collapse_test/two_legs_to_one_leg" {
  let pathy = path_data(2, 2, 3, 4, 5, 2)
  let kathy = path_data(1, 1, 2, 3, 4, 1)
  let cathy = path_data(3, 1, 2, 3, 4, 1)
  let node_1 = phantom_node(1)
  let node_2 = phantom_node(6)
  let node_3 = phantom_node(12)
  set_phantom_metrics(node_1)
  set_phantom_metrics(node_2)
  set_phantom_metrics(node_3)
  let route = InternalRouteResult::new()
  route.unpacked_path_segments = [[pathy, kathy], [kathy, cathy]]
  route.leg_endpoints = [
    PhantomEndpoints::{ source_phantom: node_1, target_phantom: node_2, },
    PhantomEndpoints::{ source_phantom: node_2, target_phantom: node_3, },
  ]
  route.source_traversed_in_reverse = [true, false]
  route.target_traversed_in_reverse = [true, false]
  route.shortest_path_weight = @base.to_alias(80)
  let collapsed = collapse_internal_route_result(route, [
    true, false, true, true,
  ])
  assert_eq(collapsed.unpacked_path_segments.length(), 1)
  assert_eq(collapsed.leg_endpoints.length(), 1)
  assert_eq(
    collapsed.leg_endpoints[0].target_phantom.forward_segment_id.id,
    12U,
  )
  assert_eq(collapsed.leg_endpoints[0].source_phantom.forward_segment_id.id, 1U)
  assert_eq(collapsed.unpacked_path_segments[0].length(), 4)
  assert_eq(collapsed.unpacked_path_segments[0][0].turn_via_node, 2U)
  assert_eq(collapsed.unpacked_path_segments[0][1].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[0][2].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[0][3].turn_via_node, 3U)
}

///|
test "unit_tests/engine/collapse_internal_route_result.cpp::collapse_test/three_legs_to_two_legs" {
  let pathy = path_data(2, 2, 3, 4, 5, 2)
  let kathy = path_data(1, 1, 2, 3, 4, 1)
  let qathy = path_data(5, 1, 2, 3, 4, 1)
  let cathy = path_data(3, 1, 2, 3, 4, 1)
  let mathy = path_data(4, 8, 9, 13, 4, 2)
  let node_1 = phantom_node(1)
  let node_2 = phantom_node(6)
  let node_3 = phantom_node(12)
  let node_4 = phantom_node(18)
  set_phantom_metrics(node_1)
  set_phantom_metrics(node_2)
  set_phantom_metrics(node_3)
  set_phantom_metrics(node_4)
  let route = InternalRouteResult::new()
  route.unpacked_path_segments = [
    [pathy, kathy],
    [kathy, qathy, cathy],
    [cathy, mathy],
  ]
  route.leg_endpoints = [
    PhantomEndpoints::{ source_phantom: node_1, target_phantom: node_2, },
    PhantomEndpoints::{ source_phantom: node_2, target_phantom: node_3, },
    PhantomEndpoints::{ source_phantom: node_3, target_phantom: node_4, },
  ]
  route.source_traversed_in_reverse = [true, false, true]
  route.target_traversed_in_reverse = [true, false, true]
  route.shortest_path_weight = @base.to_alias(140)
  let collapsed = collapse_internal_route_result(route, [
    true, true, false, true,
  ])
  assert_eq(collapsed.unpacked_path_segments.length(), 2)
  assert_eq(collapsed.leg_endpoints.length(), 2)
  assert_eq(collapsed.leg_endpoints[0].source_phantom.forward_segment_id.id, 1U)
  assert_eq(collapsed.leg_endpoints[0].target_phantom.forward_segment_id.id, 6U)
  assert_eq(collapsed.leg_endpoints[1].source_phantom.forward_segment_id.id, 6U)
  assert_eq(
    collapsed.leg_endpoints[1].target_phantom.forward_segment_id.id,
    18U,
  )
  assert_eq(collapsed.unpacked_path_segments[0].length(), 2)
  assert_eq(collapsed.unpacked_path_segments[1].length(), 5)
  assert_eq(collapsed.unpacked_path_segments[0][0].turn_via_node, 2U)
  assert_eq(collapsed.unpacked_path_segments[0][1].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[1][0].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[1][1].turn_via_node, 5U)
  assert_eq(collapsed.unpacked_path_segments[1][2].turn_via_node, 3U)
  assert_eq(collapsed.unpacked_path_segments[1][3].turn_via_node, 3U)
  assert_eq(collapsed.unpacked_path_segments[1][4].turn_via_node, 4U)
}

///|
test "unit_tests/engine/collapse_internal_route_result.cpp::collapse_test/two_legs_to_two_legs" {
  let pathy = path_data(2, 2, 3, 4, 5, 2)
  let kathy = path_data(1, 1, 2, 3, 4, 1)
  let cathy = path_data(3, 1, 2, 3, 4, 1)
  let node_1 = phantom_node(1)
  let node_2 = phantom_node(6)
  let node_3 = phantom_node(12)
  let route = InternalRouteResult::new()
  route.unpacked_path_segments = [[pathy, kathy], [kathy, cathy]]
  route.leg_endpoints = [
    PhantomEndpoints::{ source_phantom: node_1, target_phantom: node_2, },
    PhantomEndpoints::{ source_phantom: node_2, target_phantom: node_3, },
  ]
  route.source_traversed_in_reverse = [true, false]
  route.target_traversed_in_reverse = [true, false]
  route.shortest_path_weight = @base.to_alias(80)
  let collapsed = collapse_internal_route_result(route, [true, true, true])
  assert_eq(collapsed.unpacked_path_segments.length(), 2)
  assert_eq(collapsed.leg_endpoints.length(), 2)
  assert_eq(collapsed.leg_endpoints[0].source_phantom.forward_segment_id.id, 1U)
  assert_eq(collapsed.leg_endpoints[0].target_phantom.forward_segment_id.id, 6U)
  assert_eq(collapsed.leg_endpoints[1].source_phantom.forward_segment_id.id, 6U)
  assert_eq(
    collapsed.leg_endpoints[1].target_phantom.forward_segment_id.id,
    12U,
  )
  assert_eq(collapsed.unpacked_path_segments[0].length(), 2)
  assert_eq(collapsed.unpacked_path_segments[1].length(), 2)
  assert_eq(collapsed.unpacked_path_segments[0][0].turn_via_node, 2U)
  assert_eq(collapsed.unpacked_path_segments[0][1].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[1][0].turn_via_node, 1U)
  assert_eq(collapsed.unpacked_path_segments[1][1].turn_via_node, 3U)
}

///|
test "InternalManyRoutesResult copies route values and input arrays" {
  let point = path_data(2, 2, 3, 4, 5, 2)
  let route = InternalRouteResult::new()
  route.unpacked_path_segments = [[point]]
  route.shortest_path_weight = @base.to_alias(80)
  let one_route = InternalManyRoutesResult::from_route(route)
  route.shortest_path_weight = @base.to_alias(100)
  point.coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(100),
    @geo.FixedLatitude(200),
  )
  assert_true(one_route.routes[0].shortest_path_weight == @base.to_alias(80))
  assert_true(
    !one_route.routes[0].unpacked_path_segments[0][0].coordinate.is_valid(),
  )

  let first = InternalRouteResult::new()
  first.shortest_path_weight = @base.to_alias(40)
  let input_routes = [first]
  let many_routes = InternalManyRoutesResult::from_routes(input_routes)
  input_routes[0] = route
  assert_true(many_routes.routes[0].shortest_path_weight == @base.to_alias(40))
}
