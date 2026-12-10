// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/driving_side.cpp

///|
pub(all) struct TestIndex {
  point_answers : Array[QueryResult]
  bbox_answers : Array[QueryResult]
  mut point_queries : Array[(Double, Double)]
  mut bbox_queries : Array[(Double, Double, Double, Double)]
  mut point_query_count : Int32
  mut bbox_cursor : Int32
  repeat_point_answers : Bool
}

///|
pub fn TestIndex::new(
  point_answers~ : Array[QueryResult] = [],
  bbox_answers~ : Array[QueryResult] = [],
  repeat_point_answers~ : Bool = false,
) -> TestIndex {
  {
    point_answers,
    bbox_answers,
    point_queries: [],
    bbox_queries: [],
    point_query_count: 0,
    bbox_cursor: 0,
    repeat_point_answers,
  }
}

///|
pub impl Index for TestIndex with fn classify_point(self, lat, lon) {
  if self.point_queries.length() < 2 {
    self.point_queries.push((lat, lon))
  }
  let result = if self.point_query_count < self.point_answers.length() {
    self.point_answers[self.point_query_count]
  } else if self.repeat_point_answers && self.point_answers.length() > 0 {
    self.point_answers[self.point_query_count % self.point_answers.length()]
  } else {
    { available: false, classification: Classification::Partially, }
  }
  self.point_query_count = self.point_query_count + 1
  result
}

///|
pub impl Index for TestIndex with fn classify_bbox(
  self,
  min_lat,
  min_lon,
  max_lat,
  max_lon,
) {
  self.bbox_queries.push((min_lat, min_lon, max_lat, max_lon))
  let result = if self.bbox_cursor < self.bbox_answers.length() {
    self.bbox_answers[self.bbox_cursor]
  } else {
    { available: false, classification: Classification::Partially, }
  }
  self.bbox_cursor = self.bbox_cursor + 1
  result
}

///|
fn answer(classification : Classification) -> QueryResult {
  { available: true, classification, }
}

///|
fn test_way(lat_lon_nodes : Array[(Double, Double)?]) -> DrivingWay {
  DrivingWay::new(lat_lon_nodes.map(fn(location) { WayNode::new(location) }))
}

///|
fn assert_bbox(
  index : TestIndex,
  call_index : Int32,
  min_lat : Double,
  min_lon : Double,
  max_lat : Double,
  max_lon : Double,
) -> Unit raise {
  let (actual_min_lat, actual_min_lon, actual_max_lat, actual_max_lon) = index.bbox_queries[call_index]
  assert_eq(actual_min_lat, min_lat)
  assert_eq(actual_min_lon, min_lon)
  assert_eq(actual_max_lat, max_lat)
  assert_eq(actual_max_lon, max_lon)
}

///|
fn assert_point_query(
  index : TestIndex,
  call_index : Int32,
  lat : Double,
  lon : Double,
) -> Unit raise {
  let (actual_lat, actual_lon) = index.point_queries[call_index]
  assert_eq(actual_lat, lat)
  assert_eq(actual_lon, lon)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/mode_names_round_trip_and_anything_else_is_rejected" {
  assert_eq(parse_mode("off"), Some(Mode::Off))
  assert_eq(parse_mode("auto"), Some(Mode::Auto))
  assert_eq(parse_mode("on"), Some(Mode::Always))
  assert_eq(parse_mode("always"), None)
  assert_eq(parse_mode("Off"), None)
  assert_eq(parse_mode(""), None)
  assert_eq(parse_mode("left"), None)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/a_buffer_without_node_locations_leaves_the_extent_alone" {
  let classifier = TestIndex::new(point_answers=[answer(Classification::Yes)])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  // A buffer containing only a way contributes no standalone node locations.
  let _way_in_buffer = test_way([
    Some((48.8566, 2.3500)),
    Some((48.8566, 2.3544)),
  ])
  index.observe_nodes([])
  index.observe_nodes([])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((51.5072, -0.1290)), Some((51.5072, -0.1262))]),
    ),
    Some(true),
  )
  assert_eq(classifier.bbox_queries.length(), 0)
  assert_point_query(classifier, 0, 51.5072, -0.1262)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/off_answers_nothing" {
  let index = DrivingSideIndex::new(Mode::Off)
  assert_false(index.enabled())
  assert_false(index.observes_nodes())
  assert_false(index.needs_way_lookups())
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((51.5072, -0.1290)), Some((51.5072, -0.1262))]),
    ),
    None,
  )
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/a_left_hand_extract_is_settled_by_its_observed_extent" {
  let classifier = TestIndex::new(bbox_answers=[answer(Classification::Yes)])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  assert_true(index.observes_nodes())
  index.observe_nodes([Some((51.5072, -0.1290)), Some((51.5085, -0.1262))])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((48.8566, 2.3500)), Some((48.8566, 2.3544))]),
    ),
    Some(true),
  )
  assert_bbox(classifier, 0, 51.5072, -0.1290, 51.5085, -0.1262)
  assert_eq(classifier.point_queries.length(), 0)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/a_right_hand_extract_is_settled_by_its_observed_extent" {
  let classifier = TestIndex::new(bbox_answers=[answer(Classification::No)])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  index.observe_nodes([Some((48.8550, 2.3500)), Some((48.8575, 2.3544))])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((48.8566, 2.3500)), Some((48.8566, 2.3544))]),
    ),
    Some(false),
  )
  assert_bbox(classifier, 0, 48.8550, 2.3500, 48.8575, 2.3544)
  assert_eq(classifier.point_queries.length(), 0)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/the_extent_comes_from_the_nodes_across_several_buffers" {
  let classifier = TestIndex::new(bbox_answers=[answer(Classification::Yes)])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  index.observe_nodes([Some((35.6762, 139.6503))])
  index.observe_nodes([Some((34.6937, 135.5023))])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((35.6762, 139.6503)), Some((35.6800, 139.6600))]),
    ),
    Some(true),
  )
  assert_bbox(classifier, 0, 34.6937, 135.5023, 35.6762, 139.6503)
  assert_eq(classifier.point_queries.length(), 0)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/an_extent_spanning_a_boundary_falls_back_to_per_way_lookups" {
  let boundary_lat = 22.5066
  let boundary_lon = 114.02
  let classifier = TestIndex::new(
    point_answers=[answer(Classification::No), answer(Classification::Yes)],
    bbox_answers=[answer(Classification::Partially)],
  )
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  assert_true(index.needs_way_lookups())
  index.observe_nodes([
    Some((boundary_lat - 0.01, boundary_lon - 0.01)),
    Some((boundary_lat + 0.01, boundary_lon + 0.01)),
  ])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat + 0.005, boundary_lon - 0.002)),
        Some((boundary_lat + 0.005, boundary_lon + 0.002)),
      ]),
    ),
    Some(false),
  )
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat - 0.005, boundary_lon - 0.002)),
        Some((boundary_lat - 0.005, boundary_lon + 0.002)),
      ]),
    ),
    Some(true),
  )
  assert_bbox(
    classifier,
    0,
    boundary_lat - 0.01,
    boundary_lon - 0.01,
    boundary_lat + 0.01,
    boundary_lon + 0.01,
  )
  assert_eq(classifier.bbox_queries.length(), 1)
  assert_eq(classifier.point_query_count, 2)
  assert_point_query(classifier, 0, boundary_lat + 0.005, boundary_lon + 0.002)
  assert_point_query(classifier, 1, boundary_lat - 0.005, boundary_lon + 0.002)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/an_extract_with_no_nodes_at_all_cannot_settle" {
  let classifier = TestIndex::new(point_answers=[answer(Classification::Yes)])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((51.5072, -0.1290)), Some((51.5072, -0.1262))]),
    ),
    Some(true),
  )
  assert_eq(classifier.bbox_queries.length(), 0)
  assert_point_query(classifier, 0, 51.5072, -0.1262)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/always_never_observes_and_never_settles" {
  let classifier = TestIndex::new(point_answers=[answer(Classification::No)])
  let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
  assert_false(index.observes_nodes())
  assert_true(index.needs_way_lookups())
  index.observe_nodes([Some((51.5072, -0.1290)), Some((51.5085, -0.1262))])
  assert_eq(
    index.is_left_hand_traffic(
      test_way([Some((48.8566, 2.3500)), Some((48.8566, 2.3544))]),
    ),
    Some(false),
  )
  assert_eq(classifier.bbox_queries.length(), 0)
  assert_point_query(classifier, 0, 48.8566, 2.3544)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/ways_are_classified_on_either_side_of_a_boundary" {
  let boundary_lat = 22.5066
  let boundary_lon = 114.02
  let classifier = TestIndex::new(point_answers=[
    answer(Classification::No),
    answer(Classification::Yes),
  ])
  let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat + 0.005, boundary_lon - 0.002)),
        Some((boundary_lat + 0.005, boundary_lon + 0.002)),
      ]),
    ),
    Some(false),
  )
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat - 0.005, boundary_lon - 0.002)),
        Some((boundary_lat - 0.005, boundary_lon + 0.002)),
      ]),
    ),
    Some(true),
  )
  assert_point_query(classifier, 0, boundary_lat + 0.005, boundary_lon + 0.002)
  assert_point_query(classifier, 1, boundary_lat - 0.005, boundary_lon + 0.002)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/a_straddling_way_is_settled_on_its_last_node" {
  let boundary_lat = 22.5066
  let boundary_lon = 114.02
  let classifier = TestIndex::new(point_answers=[
    answer(Classification::Yes),
    answer(Classification::No),
  ])
  let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat + 0.005, boundary_lon)),
        Some((boundary_lat - 0.005, boundary_lon)),
      ]),
    ),
    Some(true),
  )
  assert_eq(
    index.is_left_hand_traffic(
      test_way([
        Some((boundary_lat - 0.005, boundary_lon)),
        Some((boundary_lat + 0.005, boundary_lon)),
      ]),
    ),
    Some(false),
  )
  assert_point_query(classifier, 0, boundary_lat - 0.005, boundary_lon)
  assert_point_query(classifier, 1, boundary_lat + 0.005, boundary_lon)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/a_way_without_locations_cannot_be_classified" {
  let classifier = TestIndex::new()
  let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
  assert_eq(index.is_left_hand_traffic(test_way([None, None])), None)
  assert_eq(classifier.point_queries.length(), 0)
}

///|
test "unit_tests/extractor/driving_side.cpp::driving_side/classification_is_thread_safe_and_does_not_grow" {
  let classifier = TestIndex::new(
    point_answers=[answer(Classification::Yes), answer(Classification::No)],
    repeat_point_answers=true,
  )
  let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
  let london = test_way([Some((51.5072, -0.1290)), Some((51.5072, -0.1262))])
  let paris = test_way([Some((48.8566, 2.3500)), Some((48.8566, 2.3544))])
  let mut left = 0
  let mut right = 0
  let mut unresolved = 0
  for i = 0; i < 20000; i = i + 1 {
    let way = if i % 2 == 0 { london } else { paris }
    match index.is_left_hand_traffic(way) {
      Some(true) => left = left + 1
      Some(false) => right = right + 1
      None => unresolved = unresolved + 1
    }
  }
  assert_eq(unresolved, 0)
  assert_eq(left, 10000)
  assert_eq(right, 10000)
  assert_eq(classifier.point_query_count, 20000)
  assert_point_query(classifier, 0, 51.5072, -0.1262)
  assert_point_query(classifier, 1, 48.8566, 2.3544)
}

///|
test "extractor/driving_side_index/a_last_valid_node_without_a_result_does_not_fall_back_to_an_earlier_node" {
  let no_answer : QueryResult = {
    available: false,
    classification: Classification::Yes,
  }
  let partial_answer = answer(Classification::Partially)
  for last_result in [no_answer, partial_answer] {
    let classifier = TestIndex::new(point_answers=[
      last_result,
      answer(Classification::Yes),
    ])
    let index = DrivingSideIndex::new(Mode::Always, classifier=Some(classifier))
    assert_eq(
      index.is_left_hand_traffic(test_way([Some((1.0, 2.0)), Some((3.0, 4.0))])),
      None,
    )
    assert_eq(classifier.point_query_count, 1)
    assert_point_query(classifier, 0, 3.0, 4.0)
  }
}

///|
test "extractor/driving_side_index/without_an_injected_index_answers_nothing" {
  for mode in [Mode::Auto, Mode::Always] {
    let index = DrivingSideIndex::new(mode)
    index.observe_nodes([Some((51.5072, -0.1290))])
    assert_eq(
      index.is_left_hand_traffic(test_way([Some((51.5072, -0.1262))])),
      None,
    )
  }
}

///|
test "extractor/driving_side_index/retries_creation_and_reuses_the_index" {
  let classifier = TestIndex::new(point_answers=[
    answer(Classification::No),
    answer(Classification::Yes),
  ])
  let mut creations = 0
  let create_index = fn() -> &Index? {
    creations += 1
    if creations == 1 {
      None
    } else {
      Some(classifier)
    }
  }
  let way = test_way([Some((1.0, 2.0))])
  let disabled = DrivingSideIndex::new(Mode::Off, create_index~)
  assert_eq(disabled.is_left_hand_traffic(way), None)
  let index = DrivingSideIndex::new(Mode::Auto, create_index~)
  index.observe_nodes([Some((1.0, 2.0))])
  assert_eq(creations, 0)
  assert_eq(index.is_left_hand_traffic(way), Some(false))
  assert_eq(index.is_left_hand_traffic(way), Some(true))
  assert_eq(creations, 2)
  assert_eq(classifier.bbox_queries.length(), 0)
  assert_eq(classifier.point_query_count, 2)
}

///|
test "extractor/driving_side_index/invalid_locations_do_not_contribute_to_queries" {
  let classifier = TestIndex::new(point_answers=[answer(Classification::Yes)], bbox_answers=[
    answer(Classification::Partially),
  ])
  let index = DrivingSideIndex::new(Mode::Auto, classifier=Some(classifier))
  index.observe_nodes([Some((1.0, 2.0)), Some((91.0, 3.0)), Some((4.0, -181.0))])
  let way = test_way([Some((5.0, 6.0)), Some((7.0, 181.0)), None])
  assert_eq(index.is_left_hand_traffic(way), Some(true))
  assert_bbox(classifier, 0, 1.0, 2.0, 1.0, 2.0)
  assert_eq(classifier.bbox_queries.length(), 1)
  assert_point_query(classifier, 0, 5.0, 6.0)
  assert_eq(classifier.point_query_count, 1)
}
