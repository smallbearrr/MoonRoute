// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms.hpp

///|
test "routing capabilities remain available without a facade" {
  let ch = @routing.RoutingAlgorithms::new_ch(
    @engine_types.CHSearchEngineData::new(),
    None,
  )
  let mld = @routing.RoutingAlgorithms::new_mld(
    @engine_types.MLDSearchEngineData::new(),
    None,
  )
  assert_true(ch.supports_distance_annotation_type())
  assert_false(mld.supports_distance_annotation_type())
  for algorithms in [ch, mld] {
    let routing : &@routing.RoutingAlgorithmsInterface = algorithms
    assert_false(routing.is_valid())
    assert_true(routing.has_alternative_path_search())
    assert_true(routing.has_shortest_path_search())
    assert_true(routing.has_direct_shortest_path_search())
    assert_true(routing.has_map_matching())
    assert_true(routing.has_many_to_many_search())
    assert_true(routing.has_get_tile_turns())
    assert_true(routing.has_exclude_flags())
    let facade = Some(routing.get_facade()) catch { _ => None }
    assert_true(facade is None)
  }
}
