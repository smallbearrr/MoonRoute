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

///|
priv struct MLDViaCounts {
  mut searches : Int32
  mut grouped : Int32
  mut forward_steps : Int32
  mut reverse_steps : Int32
  mut group_fallbacks : Int32
  mut order_fallbacks : Int32
  mut overflow_fallbacks : Int32
  mut unpacks : Int32
  mut annotations : Int32
  mut ties : Int32
  mut restricted : Int32
}

///|
fn MLDViaCounts::new() -> MLDViaCounts {
  {
    searches: 0,
    grouped: 0,
    forward_steps: 0,
    reverse_steps: 0,
    group_fallbacks: 0,
    order_fallbacks: 0,
    overflow_fallbacks: 0,
    unpacks: 0,
    annotations: 0,
    ties: 0,
    restricted: 0,
  }
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn search(self, sources) {
  self.searches += 1
  if sources > 1 {
    self.grouped += 1
  }
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn step(self, direction) {
  if direction == FORWARD_DIRECTION {
    self.forward_steps += 1
  } else {
    self.reverse_steps += 1
  }
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn group_fallback(self) {
  self.group_fallbacks += 1
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn order_fallback(self) {
  self.order_fallbacks += 1
}

///|
fn[T] with_shortest_path_counts(
  counts : MLDViaCounts,
  run : () -> T raise,
) -> T raise {
  let previous = shortest_path_search_observation.val
  shortest_path_search_observation.val = Some(
    counts as &ShortestPathSearchProbe,
  )
  defer {
    shortest_path_search_observation.val = previous
  }
  run()
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn overflow_fallback(self) {
  self.overflow_fallbacks += 1
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn unpack(self) {
  self.unpacks += 1
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn annotation(self) {
  self.annotations += 1
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn tie(self) {
  self.ties += 1
}

///|
impl ShortestPathSearchProbe for MLDViaCounts with fn recursive_search(self) {
  self.restricted += 1
}

///|
fn assert_mld_via_phantom(
  actual : @engine_types.PhantomNode,
  expected : @engine_types.PhantomNode,
) -> Unit raise {
  assert_eq(actual.forward_segment_id.id, expected.forward_segment_id.id)
  assert_eq(
    actual.forward_segment_id.enabled,
    expected.forward_segment_id.enabled,
  )
  assert_eq(actual.reverse_segment_id.id, expected.reverse_segment_id.id)
  assert_eq(
    actual.reverse_segment_id.enabled,
    expected.reverse_segment_id.enabled,
  )
  assert_eq(actual.forward_weight.value(), expected.forward_weight.value())
  assert_eq(actual.reverse_weight.value(), expected.reverse_weight.value())
  assert_eq(
    actual.forward_weight_offset.value(),
    expected.forward_weight_offset.value(),
  )
  assert_eq(
    actual.reverse_weight_offset.value(),
    expected.reverse_weight_offset.value(),
  )
  assert_eq(actual.forward_distance.value(), expected.forward_distance.value())
  assert_eq(actual.reverse_distance.value(), expected.reverse_distance.value())
  assert_eq(
    actual.forward_distance_offset.value(),
    expected.forward_distance_offset.value(),
  )
  assert_eq(
    actual.reverse_distance_offset.value(),
    expected.reverse_distance_offset.value(),
  )
  assert_eq(actual.forward_duration.value(), expected.forward_duration.value())
  assert_eq(actual.reverse_duration.value(), expected.reverse_duration.value())
  assert_eq(
    actual.forward_duration_offset.value(),
    expected.forward_duration_offset.value(),
  )
  assert_eq(
    actual.reverse_duration_offset.value(),
    expected.reverse_duration_offset.value(),
  )
  assert_eq(actual.approach_weight.value(), expected.approach_weight.value())
  assert_eq(
    actual.approach_duration.value(),
    expected.approach_duration.value(),
  )
  assert_eq(
    actual.approach_distance.value(),
    expected.approach_distance.value(),
  )
  assert_eq(actual.component.id, expected.component.id)
  assert_eq(actual.component.is_tiny, expected.component.is_tiny)
  assert_eq(actual.location, expected.location)
  assert_eq(actual.input_location, expected.input_location)
  assert_eq(actual.fwd_segment_position, expected.fwd_segment_position)
  assert_eq(actual.is_valid_forward_source, expected.is_valid_forward_source)
  assert_eq(actual.is_valid_reverse_source, expected.is_valid_reverse_source)
  assert_eq(actual.is_valid_forward_target, expected.is_valid_forward_target)
  assert_eq(actual.is_valid_reverse_target, expected.is_valid_reverse_target)
  assert_eq(actual.bearing, expected.bearing)
}

///|
fn assert_mld_via_route(
  actual : @engine_types.InternalRouteResult,
  expected : @engine_types.InternalRouteResult,
) -> Unit raise {
  assert_eq(
    actual.shortest_path_weight.value(),
    expected.shortest_path_weight.value(),
  )
  assert_eq(actual.duration().value(), expected.duration().value())
  assert_eq(
    actual.source_traversed_in_reverse,
    expected.source_traversed_in_reverse,
  )
  assert_eq(
    actual.target_traversed_in_reverse,
    expected.target_traversed_in_reverse,
  )
  assert_eq(actual.leg_endpoints.length(), expected.leg_endpoints.length())
  assert_eq(
    actual.unpacked_path_segments.length(),
    expected.unpacked_path_segments.length(),
  )
  for index, leg in actual.leg_endpoints {
    let other = expected.leg_endpoints[index]
    assert_mld_via_phantom(leg.source_phantom, other.source_phantom)
    assert_mld_via_phantom(leg.target_phantom, other.target_phantom)
  }
  for index, segment in actual.unpacked_path_segments {
    let other = expected.unpacked_path_segments[index]
    assert_eq(segment.length(), other.length())
    for step, data in segment {
      let expected = other[step]
      assert_eq(data.from_edge_based_node, expected.from_edge_based_node)
      assert_eq(data.turn_via_node, expected.turn_via_node)
      assert_eq(
        data.weight_until_turn.value(),
        expected.weight_until_turn.value(),
      )
      assert_eq(data.weight_of_turn.value(), expected.weight_of_turn.value())
      assert_eq(
        data.duration_until_turn.value(),
        expected.duration_until_turn.value(),
      )
      assert_eq(
        data.duration_of_turn.value(),
        expected.duration_of_turn.value(),
      )
      assert_eq(data.turn_edge, expected.turn_edge)
      assert_eq(data.datasource_id, expected.datasource_id)
      assert_eq(data.coordinate, expected.coordinate)
    }
  }
}

///|
fn via_ring_candidates(
  start : Int32,
  count : Int32,
  reverse_start? : Int32,
) -> @engine_types.PhantomNodeCandidates {
  [
    for i in 0..<count => {
      let forward = ring_phantom((start + i).reinterpret_as_uint())
      let backward = ring_phantom(
        (reverse_start.unwrap_or(start) + (i + 1) % 5).reinterpret_as_uint(),
        reverse=true,
      )
      let location = @geo.Coordinate::new(
        @geo.FixedLongitude((start + i) % 6 * 1000),
        @geo.FixedLatitude(0),
      )
      {
        ..forward,
        reverse_segment_id: backward.reverse_segment_id,
        is_valid_reverse_source: true,
        is_valid_reverse_target: true,
        forward_weight: @base.to_alias(i * 3),
        reverse_weight: @base.to_alias((count - i) * 2),
        approach_weight: @base.to_alias(i * 6),
        reverse_duration: backward.reverse_duration,
        reverse_distance: backward.reverse_distance,
        location,
        input_location: location,
        bearing: i.to_uint16(),
      }
    }
  ]
}

///|
test "MLD public via search reduces forward and reverse settlements on a multilevel graph" {
  let size = 1000
  let facade = mld_table_test_facade(ring_size=size)
  for round in 0..<3 {
    let old_counts = MLDViaCounts::new()
    let new_counts = MLDViaCounts::new()
    let old_engine = @engine_types.MLDSearchEngineData::new()
    let new_engine = @engine_types.MLDSearchEngineData::new()
    for sample in 0..<20 {
      let base = (sample + round * 20) * 5 % size
      let count = round + 2
      let waypoints = [
        via_ring_candidates(base, count, reverse_start=(base + 500) % size),
        via_ring_candidates(
          (base + 220) % size,
          count,
          reverse_start=(base + 450) % size,
        ),
        via_ring_candidates(
          (base + 20) % size,
          count,
          reverse_start=(base + 690) % size,
        ),
        via_ring_candidates(
          (base + 240) % size,
          count,
          reverse_start=(base + 460) % size,
        ),
      ]
      if sample % 2 == 1 {
        waypoints.push(
          via_ring_candidates(
            (base + 65) % size,
            count,
            reverse_start=(base + 645) % size,
          ),
        )
      }
      let expected = shortest_path_search_mld_pairwise(
        old_engine,
        facade,
        waypoints[:],
        None,
        old_counts,
      )
      let actual = with_shortest_path_counts(new_counts, () => {
        shortest_path_search_mld(new_engine, facade, waypoints[:], None)
      })
      assert_true(expected.is_valid())
      assert_mld_via_route(actual, expected)
      if sample == 0 {
        let explicit = shortest_path_search_mld(
          @engine_types.MLDSearchEngineData::new(),
          facade,
          waypoints[:],
          Some(true),
        )
        assert_mld_via_route(explicit, expected)
        assert_eq(expected.leg_endpoints.length(), 3)
        for index, endpoints in expected.leg_endpoints {
          let distance = get_path_distance(
            facade,
            expected.unpacked_path_segments[index][:],
            endpoints.source_phantom,
            endpoints.target_phantom,
          )
          assert_true(distance > 0.0)
          for route in [actual, explicit] {
            let endpoints = route.leg_endpoints[index]
            assert_eq(
              get_path_distance(
                facade,
                route.unpacked_path_segments[index][:],
                endpoints.source_phantom,
                endpoints.target_phantom,
              ),
              distance,
            )
          }
        }
      }
    }
    assert_true(new_counts.grouped > 0)
    assert_true(new_counts.forward_steps < old_counts.forward_steps)
    assert_true(new_counts.reverse_steps < old_counts.reverse_steps)
    assert_true(new_counts.searches < old_counts.searches)
    assert_true(new_counts.annotations < old_counts.annotations)
    assert_true(new_counts.unpacks < old_counts.unpacks)
    assert_true(new_counts.restricted > 0)
    assert_true(new_counts.restricted <= old_counts.restricted)
    assert_eq(new_counts.annotations, 70)
    assert_eq(new_counts.overflow_fallbacks, 0)
    println(
      "via round \{round}: searches \{old_counts.searches}/\{new_counts.searches}, grouped \{new_counts.grouped}, forward \{old_counts.forward_steps}/\{new_counts.forward_steps}, reverse \{old_counts.reverse_steps}/\{new_counts.reverse_steps}, unpack \{old_counts.unpacks}/\{new_counts.unpacks}, restricted \{old_counts.restricted}/\{new_counts.restricted}, annotation \{old_counts.annotations}/\{new_counts.annotations}, group fallbacks \{new_counts.group_fallbacks}, order fallbacks \{new_counts.order_fallbacks}, ties \{new_counts.ties}",
    )
  }
}

///|
test "MLD via search preserves packed winner, cumulative node ties and same-node candidate order" {
  let facade = mld_table_test_facade(ring_size=100)
  let first = ring_phantom(1)
  let shorter = { ..ring_phantom(2), forward_weight: @base.to_alias(-10), }
  let same_node = { ..shorter, bearing: 179, }
  let third = ring_phantom(17)
  let destination = ring_phantom(30)
  let waypoints = [
    [first, shorter, same_node],
    [ring_phantom(4)],
    [third],
    [destination],
  ]
  let expected = shortest_path_search_mld_pairwise(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    Some(true),
    (),
  )
  let counts = MLDViaCounts::new()
  let actual = shortest_path_search_mld_observed(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    Some(true),
    counts,
  )
  assert_mld_via_route(actual, expected)
  assert_eq(actual.leg_endpoints[0].source_phantom.forward_segment_id.id, 2U)
  assert_eq(actual.leg_endpoints[0].source_phantom.bearing, shorter.bearing)
  assert_true(counts.ties >= 2)
  assert_true(counts.unpacks > counts.annotations)
  assert_eq(counts.order_fallbacks, 1)
}

///|
test "MLD via search preserves force steps, reverse directions, exclusion and unavailable legs" {
  for excluded in [None, Some(3U), Some(4U)] {
    let facade = mld_table_test_facade(excluded?)
    let start = ring_phantom(0)
    let repeated = { ..ring_phantom(1), forward_weight: @base.to_alias(9), }
    let forced = { ..ring_phantom(1), forward_weight: @base.to_alias(1), }
    let adjacent = ring_phantom(2, reverse=true)
    let end = ring_phantom(5)
    for
      waypoints in [
        [[start, repeated, ring_phantom(2)], [forced, adjacent], [end]],
        [[start], [repeated], [repeated], [adjacent], [end]],
        [[end], [start], [end]],
        [[start], [], [end]],
      ] {
      for mode in [None, Some(true), Some(false)] {
        let expected = shortest_path_search_mld_pairwise(
          @engine_types.MLDSearchEngineData::new(),
          facade,
          waypoints[:],
          mode,
          (),
        )
        let actual = shortest_path_search_mld(
          @engine_types.MLDSearchEngineData::new(),
          facade,
          waypoints[:],
          mode,
        )
        assert_mld_via_route(actual, expected)
      }
    }
  }
}

///|
test "MLD via search preserves pairwise behavior at the cumulative weight sentinel" {
  let facade = mld_table_test_facade(ring_size=50)
  for approach in [1_100_000_000, 2_147_483_647] {
    let via = { ..ring_phantom(2), approach_weight: @base.to_alias(approach), }
    let waypoints = [[ring_phantom(1)], [via], [ring_phantom(3)]]
    let expected = shortest_path_search_mld_pairwise(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      waypoints[:],
      Some(true),
      (),
    )
    let counts = MLDViaCounts::new()
    let actual = shortest_path_search_mld_observed(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      waypoints[:],
      Some(true),
      counts,
    )
    assert_mld_via_route(actual, expected)
    assert_eq(counts.overflow_fallbacks, 1)
  }
}

///|
test "MLD two coordinate route uses the independent pairwise search" {
  let facade = mld_table_test_facade(ring_size=50)
  let waypoints = [via_ring_candidates(0, 2), via_ring_candidates(20, 2)]
  let old = MLDViaCounts::new()
  let new = MLDViaCounts::new()
  let expected = shortest_path_search_mld_pairwise(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    None,
    old,
  )
  let actual = shortest_path_search_mld_observed(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    None,
    new,
  )
  assert_mld_via_route(actual, expected)
  assert_true(actual.is_valid())
  assert_eq(new.searches, old.searches)
  assert_eq(new.unpacks, old.unpacks)
  assert_eq(new.restricted, old.restricted)
  assert_eq(new.grouped, 0)
}

///|
test "MLD via search ranks a dearer local leg by the full trip weight" {
  let facade = mld_table_test_facade(ring_size=100)
  let start = ring_phantom(0)
  let forward = ring_phantom(1)
  let reverse = {
    ..forward,
    reverse_segment_id: @base.SegmentID::new(2, true),
    is_valid_reverse_source: true,
    is_valid_reverse_target: true,
    reverse_weight: @base.to_alias(0),
    reverse_duration: @base.to_alias(0),
    reverse_distance: @base.to_alias(0.0F),
  }
  let next = ring_phantom(15)
  let end = ring_phantom(30)
  let via = { ..reverse, forward_weight: @base.to_alias(40), }
  let waypoints = [[start], [via], [next], [end]]
  let engine = @engine_types.MLDSearchEngineData::new()
  let expected = shortest_path_search_mld_pairwise(
    engine,
    facade,
    waypoints[:],
    Some(true),
    (),
  )
  let into_forward = direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [start],
    target_phantoms: [phantom_for_target_direction(via, false)],
  })
  let into_reverse = direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [start],
    target_phantoms: [phantom_for_target_direction(via, true)],
  })
  let out_forward = direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [phantom_for_source_direction(via, false)],
    target_phantoms: [next],
  })
  let out_reverse = direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [phantom_for_source_direction(via, true)],
    target_phantoms: [next],
  })
  assert_true(
    into_forward.shortest_path_weight > into_reverse.shortest_path_weight,
  )
  assert_true(
    out_forward.shortest_path_weight < out_reverse.shortest_path_weight,
  )
  // Both directions cover the same overall distance. An extra cost on the
  // forward approach makes the reverse prefix win despite the dearer next leg.
  let forward_via = {
    ..via,
    approach_weight: @base.to_alias(3),
    is_valid_reverse_source: false,
    is_valid_reverse_target: false,
  }
  let reverse_via = {
    ..via,
    is_valid_forward_source: false,
    is_valid_forward_target: false,
  }
  waypoints[1] = [forward_via, reverse_via]
  let expected_split = shortest_path_search_mld_pairwise(
    engine,
    facade,
    waypoints[:],
    Some(true),
    (),
  )
  let actual = shortest_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    Some(true),
  )
  assert_true(expected.is_valid())
  assert_true(expected_split.is_valid())
  assert_true(actual.target_traversed_in_reverse[0])
  assert_true(actual.source_traversed_in_reverse[1])
  assert_mld_via_route(actual, expected_split)
}

///|
test "MLD via search separates force and query-level contexts at the same target" {
  let facade = mld_table_test_facade(ring_size=100)
  let forced = { ..ring_phantom(1), forward_weight: @base.to_alias(9), }
  let earlier = { ..ring_phantom(1), forward_weight: @base.to_alias(1), }
  let end = ring_phantom(41)
  for
    (start, via, shared) in [
      ([forced, ring_phantom(2)], earlier, false),
      ([ring_phantom(1), ring_phantom(6)], ring_phantom(20), false),
      ([ring_phantom(1), ring_phantom(2)], ring_phantom(20), true),
    ] {
    let waypoints = [start, [via], [end]]
    let counts = MLDViaCounts::new()
    let actual = shortest_path_search_mld_observed(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      waypoints[:],
      Some(true),
      counts,
    )
    let expected = shortest_path_search_mld_pairwise(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      waypoints[:],
      Some(true),
      (),
    )
    assert_true(actual.is_valid())
    assert_mld_via_route(actual, expected)
    assert_eq(counts.searches, 3)
    assert_eq(counts.grouped, if shared { 1 } else { 0 })
    assert_eq(counts.annotations, 2)
  }
}

///|
test "MLD via search uses the cumulative unpacked node count on a weight tie" {
  let facade = mld_table_test_facade(ring_size=100)
  let start = ring_phantom(0)
  let next = ring_phantom(4)
  let long_prefix = ring_phantom(6)
  let short_prefix = {
    ..ring_phantom(99, reverse=true),
    approach_weight: @base.to_alias(10),
  }
  let engine = @engine_types.MLDSearchEngineData::new()
  let (long_in, long_in_count) = direct_shortest_path_search_mld_with_node_count(
    engine,
    facade,
    { source_phantoms: [start], target_phantoms: [long_prefix], },
  )
  let (short_in, short_in_count) = direct_shortest_path_search_mld_with_node_count(
    engine,
    facade,
    { source_phantoms: [start], target_phantoms: [short_prefix], },
  )
  let (long_out, long_out_count) = direct_shortest_path_search_mld_with_node_count(
    engine,
    facade,
    { source_phantoms: [long_prefix], target_phantoms: [next], },
  )
  let (short_out, short_out_count) = direct_shortest_path_search_mld_with_node_count(
    engine,
    facade,
    { source_phantoms: [short_prefix], target_phantoms: [next], },
  )
  assert_eq(
    (long_in.shortest_path_weight + long_out.shortest_path_weight).value(),
    (short_in.shortest_path_weight + short_out.shortest_path_weight).value(),
  )
  assert_true(long_out_count < short_out_count)
  assert_true(long_in_count + long_out_count > short_in_count + short_out_count)
  let waypoints = [
    [start],
    [long_prefix, short_prefix],
    [next],
    [ring_phantom(22)],
  ]
  let expected = shortest_path_search_mld_pairwise(
    engine,
    facade,
    waypoints[:],
    Some(true),
    (),
  )
  let actual = shortest_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    Some(true),
  )
  assert_true(actual.target_traversed_in_reverse[0])
  assert_mld_via_route(actual, expected)
}

///|
test "MLD weighted seeds replace a dearer root before settling the common suffix" {
  let facade = mld_table_test_facade(ring_size=100)
  let engine = @engine_types.MLDSearchEngineData::new()
  engine.initialize_or_clear_first_thread_local_storage(100, 100)
  let search : MLDRouteSearch = {
    engine,
    forward: engine.forward_heap_1.unwrap(),
    reverse: engine.reverse_heap_1.unwrap(),
    inconsistent_weight: false,
  }
  let first = ring_phantom(1)
  let second = ring_phantom(2)
  let target = ring_phantom(20)
  let states : Array[MLDRouteState] = [
    {
      source: first,
      weight: @base.to_alias(100),
      previous: None,
      unresolved_order: false,
    },
    {
      source: second,
      weight: @base.to_alias(130),
      previous: None,
      unresolved_order: false,
    },
  ]
  let contexts = [
    (0, MLDLegQuery::new(facade, first, target)),
    (1, MLDLegQuery::new(facade, second, target)),
  ]
  let counts = MLDViaCounts::new()
  guard search.search_weighted(facade, states[:], contexts[:], target, counts)
    is Some((index, weight, _)) else {
    fail("expected a unique weighted source")
  }
  assert_eq(index, 0)
  assert_eq(weight.value(), 290)
  assert_eq(search.forward.get_data(2U).parent, 1U)
  assert_true(
    search.forward.was_removed_at(search.forward.index_if_was_inserted(2U)),
  )
  assert_eq(counts.searches, 1)
  assert_eq(counts.grouped, 1)
}

///|
fn mld_clique_tie_facade() -> @engine_datafacade.ContiguousInternalMemoryDataFacade[
  @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
] raise {
  // Node IDs: S, A, B, P, X, Y, Z, U, T, dead end.
  // Internal edges precede border edges in each row.
  let adjacency : Array[Array[(UInt32, UInt32, Bool)]] = [
    [(1, 1, true), (2, 0, true)],
    [(0, 1, false), (4, 0, true)],
    [(0, 0, false), (3, 0, true)],
    [(4, 0, true), (2, 0, false)],
    [(3, 0, false), (5, 0, true), (1, 0, false), (9, 0, true)],
    [(4, 0, false), (6, 0, true)],
    [(8, 0, true), (5, 0, false)],
    [(8, 0, true)],
    [(6, 0, false), (7, 0, false)],
    [(4, 0, false)],
  ]
  let internal_counts : Array[Byte] = [2, 1, 1, 1, 2, 1, 1, 1, 2, 0]
  let offsets : Array[Byte] = []
  let nodes : Array[UInt32] = []
  let edges : Array[UInt32] = []
  let mut forward = 0UL
  let mut backward = 0UL
  for node, row in adjacency {
    nodes.push((edges.length() / 2).reinterpret_as_uint())
    offsets.append([0, internal_counts[node]])
    for (target, turn, follows_edge) in row {
      let bit = 1UL << (edges.length() / 2)
      if follows_edge {
        forward = forward | bit
      } else {
        backward = backward | bit
      }
      edges.append([target, turn])
    }
  }
  nodes.push((edges.length() / 2).reinterpret_as_uint())
  offsets.push(2)
  let weights = [5, 2, 2, 3, 5, 7, 6, 8, 1, 1]
  let clique_costs = [3, 8, 0, 5]
  let cells : Array[@mld_data.CellData] = [
    @mld_data.CellData::new(),
    {
      value_offset: 0,
      source_boundary_offset: 0,
      destination_boundary_offset: 0,
      num_source_nodes: 2,
      num_destination_nodes: 2,
    },
    @mld_data.CellData::new(),
  ]
  let graph = "/mld/multilevelgraph/"
  let metric = "/mld/metrics/duration/exclude/0/"
  mld_table_test_facade(isolated_nodes=4, block_overrides=[
    mld_table_test_block("/common/turn_penalty/weight", [(0 : Int16), 3]),
    mld_table_test_block("/mld/multilevelpartition/partition", [
      0UL, 0UL, 0UL, 1UL, 1UL, 1UL, 2UL, 2UL, 2UL, 2UL,
    ]),
    mld_table_test_block("/mld/cellstorage/cells", cells),
    mld_table_test_block("/mld/cellstorage/source_boundary", [3U, 4U]),
    mld_table_test_block("/mld/cellstorage/destination_boundary", [4U, 5U]),
    mld_table_test_block(metric + "weights", clique_costs),
    mld_table_test_block(metric + "durations", clique_costs),
    mld_table_test_block(metric + "distances", [3.0F, 8.0F, 0.0F, 5.0F]),
    mld_table_test_block(graph + "node_array", nodes),
    (
      graph + "edge_array",
      (edges.length() / 2).to_uint64(),
      @io.Bytewise::to_bytes(edges),
    ),
    mld_table_test_block(graph + "node_to_edge_offset", offsets),
    mld_table_test_block(graph + "node_weights", weights),
    mld_table_test_block(graph + "node_durations", weights),
    mld_table_test_block(graph + "node_distances", Array::make(10, 1.0F)),
    (
      graph + "is_forward_edge",
      (edges.length() / 2).to_uint64(),
      @io.Bytewise::to_bytes(forward),
    ),
    (
      graph + "is_backward_edge",
      (edges.length() / 2).to_uint64(),
      @io.Bytewise::to_bytes(backward),
    ),
  ])
}

///|
test "MLD default via search retains a tied source whose border entry permits a clique arc" {
  let facade = mld_clique_tie_facade()
  let start = ring_phantom(0)
  let a = ring_phantom(1)
  let b = ring_phantom(2)
  let target = ring_phantom(8)
  let oracle = @engine_types.MLDSearchEngineData::new()
  for
    (source, prefix_weight, suffix_weight, suffix_count) in [
      (a, 8, 20, 5),
      (b, 5, 23, 6),
    ] {
    let (prefix, count) = direct_shortest_path_search_mld_with_node_count(
      oracle,
      facade,
      { source_phantoms: [start], target_phantoms: [source], },
    )
    let (suffix, nodes) = direct_shortest_path_search_mld_with_node_count(
      oracle,
      facade,
      { source_phantoms: [source], target_phantoms: [target], },
    )
    assert_eq(prefix.shortest_path_weight.value(), prefix_weight)
    assert_eq(count, 2)
    assert_eq(suffix.shortest_path_weight.value(), suffix_weight)
    assert_eq(nodes, suffix_count)
  }
  let waypoints = [[start], [a, b], [target]]
  let expected = shortest_path_search_mld_pairwise(
    oracle,
    facade,
    waypoints[:],
    None,
    (),
  )
  assert_eq(expected.shortest_path_weight.value(), 28)
  assert_eq(expected.leg_endpoints[1].source_phantom.forward_segment_id.id, 1U)
  let counts = MLDViaCounts::new()
  let actual = with_shortest_path_counts(counts, () => {
    shortest_path_search_mld(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      waypoints[:],
      None,
    )
  })
  assert_eq(actual.shortest_path_weight.value(), 28)
  assert_eq(actual.leg_endpoints[1].source_phantom.forward_segment_id.id, 1U)
  assert_mld_via_route(actual, expected)
  assert_eq(counts.grouped, 1)
  assert_eq(counts.group_fallbacks, 1)
  assert_eq(counts.order_fallbacks, 0)
}
