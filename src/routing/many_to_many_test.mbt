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

///|
test "MLD table keeps source-major order across all search directions" {
  let (facade, _, segment, address, path) = offline_facade_test_facade(duration_penalties=[
    1, 0, 0, 2, 3,
  ])
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  let candidates = [[table_phantom(0)], [table_phantom(4)], [table_phantom(5)]]
  let engine = @engine_types.MLDSearchEngineData::new()
  let unreachable_duration = @base.maximal_edge_duration.value()
  let unreachable_distance = @base.invalid_edge_distance.value()
  for
    (sources, targets, expected_durations, expected_distances) in [
      ([0], [2, 1], [56, 43], [150.0F, 100.0F]),
      ([0, 1], [2], [56, 13], [150.0F, 50.0F]),
      ([0, 1], [2, 1], [56, 43, 13, 0], [150.0F, 100.0F, 50.0F, 0.0F]),
      (
        [0, 1, 2],
        [2, 1],
        [56, 43, 13, 0, 0, unreachable_duration],
        [150.0F, 100.0F, 50.0F, 0.0F, 0.0F, unreachable_distance],
      ),
    ] {
    let (durations, distances) = @routing.many_to_many_search_mld(
      engine, facade, candidates, sources, targets, true,
    )
    assert_eq(durations.map(value => value.value()), expected_durations)
    assert_eq(distances.map(value => value.value()), expected_distances)
    let (durations_only, distances) = @routing.many_to_many_search_mld(
      engine, facade, candidates, sources, targets, false,
    )
    assert_eq(durations_only.map(value => value.value()), expected_durations)
    assert_true(distances.is_empty())
  }
}
