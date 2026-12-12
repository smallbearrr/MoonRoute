// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/shortest_path_impl.hpp

///|
fn shortest_path_test_phantom(
  node : @base.NodeID,
  valid_source : Bool,
  valid_target : Bool,
) -> @engine_types.PhantomNode {
  let phantom = @engine_types.PhantomNode::new()
  phantom.forward_segment_id = @base.SegmentID::new(node, true)
  phantom.is_valid_forward_source = valid_source
  phantom.is_valid_forward_target = valid_target
  phantom
}

///|
fn shortest_path_test_leg(
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  weight : Int32,
) -> @engine_types.InternalRouteResult {
  let route = @engine_types.InternalRouteResult::new()
  route.shortest_path_weight = @base.to_alias(weight)
  route.unpacked_path_segments.push([])
  route.leg_endpoints.push({ source_phantom: source, target_phantom: target, })
  route.source_traversed_in_reverse.push(false)
  route.target_traversed_in_reverse.push(false)
  route
}

///|
test "shortest path uses fewer nodes when continuation weights tie" {
  let source_with_long_path = shortest_path_test_phantom(1, true, false)
  let source_with_short_path = shortest_path_test_phantom(2, true, false)
  let via = shortest_path_test_phantom(3, true, true)
  let target = shortest_path_test_phantom(4, false, true)
  let waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [source_with_long_path, source_with_short_path],
    [via],
    [target],
  ]
  let result = shortest_path_search(waypoints[:], Some(true), false, (
    source,
    target,
  ) => {
    if source.forward_segment_id.id == 1 {
      (shortest_path_test_leg(source, target, 5), 4)
    } else if source.forward_segment_id.id == 2 {
      (shortest_path_test_leg(source, target, 5), 2)
    } else {
      (shortest_path_test_leg(source, target, 0), 2)
    }
  })
  assert_eq(result.shortest_path_weight.value(), 5)
  assert_eq(result.leg_endpoints.length(), 2)
  assert_eq(result.leg_endpoints[0].source_phantom.forward_segment_id.id, 2U)
}
