// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/map_matching.cpp
// Original copyright notice retained below.

///|
test "MLD map matching splits timestamp gaps and recovers from a missing observation" {
  let (facade, _, segment, address, path) = offline_facade_test_facade()
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  defer (@sys.sysv_shmdt(address) catch { _ => () })

  let coordinates = Array::makei(4, i => {
    @geo.Coordinate::new(@geo.FixedLongitude(100 * i), @geo.FixedLatitude(0))
  })
  let candidates : @routing.CandidateLists = Array::makei(4, i => {
    let node = @engine_types.PhantomNode::new()
    node.forward_segment_id = @base.SegmentID::new(0, true)
    node.is_valid_forward_source = true
    node.is_valid_forward_target = true
    node.forward_weight = @base.to_alias(10 * i)
    node.forward_distance = @base.to_alias(
      Float::from_double(
        @geo.great_circle_distance(coordinates[0], coordinates[i]),
      ),
    )
    node.location = coordinates[i]
    node.bearing = 1
    [{ phantom_node: node, distance: 0.0, }]
  })
  let last_candidate = candidates[3][0].phantom_node
  candidates[3].push({
    phantom_node: { ..last_candidate, bearing: 2, },
    distance: 0.0,
  })

  let engine = @engine_types.MLDSearchEngineData::new()
  let timestamps = [0U, 1U, 101U, 102U]
  let precision = [None, Some(3.0), None, Some(7.0)]
  let split = @routing.map_matching_mld(
    engine, facade, candidates, coordinates, timestamps, precision, true,
  )
  assert_eq(split.map(matching => matching.indices), [[0U, 1U], [2U, 3U]])
  assert_eq(split[1].alternatives_count, [0U, 1U])
  assert_eq(split[1].nodes[1].bearing, 1)
  assert_true(split[1].confidence > 0.9)

  let continuous = @routing.map_matching_mld(
    engine, facade, candidates, coordinates, timestamps, precision, false,
  )
  assert_eq(continuous.map(matching => matching.indices), [[0U, 1U, 2U, 3U]])

  candidates[2] = []
  let recovered = @routing.map_matching_mld(
    engine,
    facade,
    candidates,
    coordinates,
    [],
    [],
    true,
  )
  assert_eq(recovered.map(matching => matching.indices), [[0U, 3U]])
  assert_eq(recovered[0].alternatives_count, [0U, 1U])
}
