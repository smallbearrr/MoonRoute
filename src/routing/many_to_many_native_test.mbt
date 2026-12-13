// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/many_to_many_ch.cpp, src/engine/routing_algorithms/many_to_many_mld.cpp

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
