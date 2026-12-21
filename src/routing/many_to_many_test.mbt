// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/many_to_many_ch.cpp, src/engine/routing_algorithms/many_to_many_mld.cpp

///|
fn table_phantom(node : @base.NodeID) -> @engine_types.PhantomNode {
  let phantom = @engine_types.PhantomNode::new()
  phantom.forward_segment_id = @base.SegmentID::new(node, true)
  phantom.is_valid_forward_source = true
  phantom.is_valid_forward_target = true
  phantom.forward_weight = @base.to_alias(0)
  phantom.forward_duration = @base.to_alias(0)
  phantom.forward_distance = @base.to_alias(0.0F)
  phantom
}

///|
test "CH table uses a loop when approach masks negative graph weight" {
  let facade : CHTestFacade = {
    fast_routing_read: false,
    graph: @ds.FilteredGraphView::new(
      @ds.StaticGraph::new(2, [
        ch_test_edge(0, 0, 20, 20, 20.0),
        ch_test_edge(0, 0, 30, 15, 25.0),
      ]),
      [],
    ),
  }
  let source = table_phantom(0)
  source.forward_weight = @base.to_alias(8)
  source.forward_duration = @base.to_alias(5)
  source.forward_distance = @base.to_alias(6.0F)
  source.approach_weight = @base.to_alias(10)
  let earlier = table_phantom(0)
  earlier.forward_weight = @base.to_alias(3)
  earlier.forward_duration = @base.to_alias(2)
  earlier.forward_distance = @base.to_alias(2.0F)
  let engine = @engine_types.CHSearchEngineData::new()
  let candidates = [[source], [earlier], [table_phantom(1)]]
  let (durations, distances) = @routing.many_to_many_search_ch(
    engine,
    facade,
    candidates,
    [0],
    [1, 2],
    true,
  )
  assert_eq(durations.map(value => value.value()), [
    12,
    @base.maximal_edge_duration.value(),
  ])
  assert_eq(distances.map(value => value.value()), [
    21.0F,
    @base.maximal_edge_distance.value(),
  ])
  let (durations_only, distances) = @routing.many_to_many_search_ch(
    engine,
    facade,
    candidates,
    [1],
    [0],
    false,
  )
  assert_eq(durations_only.map(value => value.value()), [3])
  assert_true(distances.is_empty())
}
