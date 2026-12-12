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

///|
test "routing tables default source and target indices independently" {
  let (facade, _, segment, address, path) = offline_facade_test_facade(duration_penalties=[
    1, 0, 0, 2, 3,
  ])
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  let routing : &@routing.RoutingAlgorithmsInterface = @routing.RoutingAlgorithms::new_mld(
    @engine_types.MLDSearchEngineData::new(),
    Some(facade),
  )
  assert_true(routing.is_valid())
  assert_true(physical_equal(routing.get_facade(), facade.base))
  let candidates = [[table_phantom(0)], [table_phantom(4)], [table_phantom(5)]]
  let all_indices = [0, 1, 2]
  for
    (sources, targets, explicit_sources, explicit_targets) in [
      ([], [], all_indices, all_indices),
      ([], [2, 1], all_indices, [2, 1]),
      ([1, 0], [], [1, 0], all_indices),
    ] {
    let (durations, distances) = routing.many_to_many_search(
      candidates, sources, targets, true,
    )
    let (expected_durations, expected_distances) = @routing.many_to_many_search_mld(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      candidates,
      explicit_sources,
      explicit_targets,
      true,
    )
    assert_eq(
      durations.map(value => value.value()),
      expected_durations.map(value => value.value()),
    )
    assert_eq(
      distances.map(value => value.value()),
      expected_distances.map(value => value.value()),
    )
  }
}
