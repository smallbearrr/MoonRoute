// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/turn_lane_matcher_tests.cpp

///|
fn test_road(
  eid : UInt32,
  allowed : Bool,
  angle : Double,
  type_ : @model.TurnTypeEnum,
  modifier : @model.DirectionModifierEnum,
) -> @model.ConnectedRoad {
  {
    eid,
    initial_bearing: 0.0,
    perceived_bearing: 0.0,
    segment_length: 0.0,
    entry_allowed: allowed,
    angle,
    instruction: @model.TurnInstruction::new(type_, modifier),
    lane_data_id: @base.INVALID_LANE_DATAID,
  }
}

///|
fn test_lane(tag : @model.Mask, from : Byte) -> @model.TurnLaneData {
  { tag, from, to: from, }
}

///|
fn test_graph(reversed : Bool) -> @model.NodeBasedDynamicGraph {
  let edge_data = @model.NodeBasedEdgeData::new()
  edge_data.reversed = reversed
  let edges = [@ds.InputEdge::{ source: 0U, target: 1U, data: edge_data, }]
  @model.NodeBasedDynamicGraph::from_edges(2U, edges)
}

///|
fn assert_valid_case(
  tag : @model.Mask,
  type_ : @model.TurnTypeEnum,
  modifier : @model.DirectionModifierEnum,
  expected : Bool,
) -> Unit raise {
  assert_eq(
    @guidance_analysis.is_valid_match(
      tag,
      @model.TurnInstruction::new(type_, modifier),
    ),
    expected,
  )
}

///|
fn assert_close_percent(
  actual : Double,
  expected : Double,
  percentage : Double,
) -> Unit raise {
  let error = (actual - expected).abs()
  assert_true(error <= percentage / 100.0 * actual.abs())
  assert_true(error <= percentage / 100.0 * expected.abs())
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/uturn_tag_maps_to_uturn" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.uturn),
    @model.UTurn,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/sharp_right_tag_maps_to_sharp_right" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.sharp_right),
    @model.SharpRight,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/right_tag_maps_to_right" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.right),
    @model.Right,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/slight_right_tag_maps_to_slight_right" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.slight_right),
    @model.SlightRight,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/straight_tag_maps_to_straight" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.straight),
    @model.Straight,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/slight_left_tag_maps_to_slight_left" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.slight_left),
    @model.SlightLeft,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/left_tag_maps_to_left" {
  assert_eq(@guidance_analysis.get_matching_modifier(@model.left), @model.Left)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/sharp_left_tag_maps_to_sharp_left" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.sharp_left),
    @model.SharpLeft,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/merge_to_left_tag_maps_to_straight" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.merge_to_left),
    @model.Straight,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/merge_to_right_tag_maps_to_straight" {
  assert_eq(
    @guidance_analysis.get_matching_modifier(@model.merge_to_right),
    @model.Straight,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingModifier/unknown_tag_falls_back_to_uturn" {
  assert_eq(@guidance_analysis.get_matching_modifier(@model.none), @model.UTurn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingQuality/straight_tag_quality" {
  let straight = test_road(0U, true, 180.0, @model.Turn, @model.Straight)
  assert_true(
    @guidance_analysis.get_matching_quality(@model.straight, straight).abs() <=
    0.000001,
  )
  let offset = test_road(0U, true, 200.0, @model.Turn, @model.Straight)
  let quality = @guidance_analysis.get_matching_quality(@model.straight, offset)
  assert_close_percent(quality, 20.0, 0.1)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherGetMatchingQuality/right_tag_quality" {
  let right = test_road(0U, true, 90.0, @model.Turn, @model.Straight)
  assert_true(
    @guidance_analysis.get_matching_quality(@model.right, right).abs() <=
    0.000001,
  )
  let offset = test_road(0U, true, 100.0, @model.Turn, @model.Straight)
  let quality = @guidance_analysis.get_matching_quality(@model.right, offset)
  assert_close_percent(quality, 10.0, 0.1)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/empty_lane_data_returns_true" {
  let intersection = [test_road(0U, true, 0.0, @model.Turn, @model.UTurn)]
  assert_true(@guidance_analysis.can_match_trivially(intersection, []))
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/valid_trivial_match_returns_true" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 180.0, @model.Turn, @model.Straight),
    test_road(3U, true, 270.0, @model.Turn, @model.Left),
  ]
  let lanes = [
    test_lane(@model.right, 0),
    test_lane(@model.straight, 1),
    test_lane(@model.left, 2),
  ]
  assert_true(@guidance_analysis.can_match_trivially(intersection, lanes))
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/invalid_match_returns_false" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 270.0, @model.Turn, @model.Left),
  ]
  assert_false(
    @guidance_analysis.can_match_trivially(intersection, [
      test_lane(@model.straight, 0),
    ]),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/end_condition_all_lanes_matched" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  assert_true(
    @guidance_analysis.can_match_trivially(intersection, [
      test_lane(@model.right, 0),
    ]),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/end_condition_one_left_uturn" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let lanes = [test_lane(@model.right, 0), test_lane(@model.uturn, 1)]
  assert_true(@guidance_analysis.can_match_trivially(intersection, lanes))
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/end_condition_one_left_not_uturn_returns_false" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let lanes = [test_lane(@model.right, 0), test_lane(@model.left, 1)]
  assert_false(@guidance_analysis.can_match_trivially(intersection, lanes))
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/first_lane_uturn_entry_allowed_skips_lane_zero" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 180.0, @model.Turn, @model.Straight),
  ]
  let lanes = [test_lane(@model.uturn, 0), test_lane(@model.straight, 1)]
  assert_true(@guidance_analysis.can_match_trivially(intersection, lanes))
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/first_lane_uturn_entry_not_allowed_does_not_skip" {
  let intersection = [
    test_road(0U, false, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 180.0, @model.Turn, @model.Straight),
  ]
  assert_false(
    @guidance_analysis.can_match_trivially(intersection, [
      test_lane(@model.uturn, 0),
    ]),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherCanMatchTrivially/best_match_not_at_expected_position_returns_false" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 95.0, @model.Turn, @model.Right),
    test_road(2U, true, 90.0, @model.Turn, @model.Right),
  ]
  assert_false(
    @guidance_analysis.can_match_trivially(intersection, [
      test_lane(@model.right, 0),
    ]),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherFindBestMatch/prefers_valid_match_over_invalid" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 180.0, @model.Turn, @model.Straight),
  ]
  assert_eq(@guidance_analysis.find_best_match(@model.right, intersection), 1)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherFindBestMatch/prefers_entry_allowed_when_both_valid" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, false, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 100.0, @model.Turn, @model.Right),
  ]
  assert_eq(@guidance_analysis.find_best_match(@model.right, intersection), 2)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherFindBestMatch/prefers_better_angle_when_both_valid_and_allowed" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 110.0, @model.Turn, @model.Right),
    test_road(2U, true, 85.0, @model.Turn, @model.Right),
  ]
  assert_eq(@guidance_analysis.find_best_match(@model.right, intersection), 2)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherFindBestMatchForReverse/neighbor_is_last_returns_begin" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 315.0, @model.Turn, @model.SharpLeft),
  ]
  assert_eq(
    @guidance_analysis.find_best_match_for_reverse(
      @model.sharp_left, intersection,
    ),
    0,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherFindBestMatchForReverse/finds_best_uturn_after_neighbor" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 100.0, @model.Turn, @model.Right),
  ]
  assert_eq(
    @guidance_analysis.find_best_match_for_reverse(@model.right, intersection),
    1,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/uturn_tag_matches_left_modifier" {
  assert_true(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.Left),
    ),
  )
  assert_true(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.SharpLeft),
    ),
  )
  assert_true(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.SlightLeft),
    ),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/uturn_tag_matches_uturn_direction" {
  assert_true(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.UTurn),
    ),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/uturn_tag_does_not_match_right_modifier" {
  assert_false(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.Right),
    ),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/uturn_tag_does_not_match_straight" {
  assert_false(
    @guidance_analysis.is_valid_match(
      @model.uturn,
      @model.TurnInstruction::new(@model.Turn, @model.Straight),
    ),
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/sharp_right_matches_right_modifier" {
  assert_valid_case(@model.sharp_right, @model.Turn, @model.SharpRight, true)
  assert_valid_case(@model.right, @model.Turn, @model.Right, true)
  assert_valid_case(@model.slight_right, @model.Turn, @model.SlightRight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/right_tags_match_leaves_roundabout" {
  assert_valid_case(@model.right, @model.ExitRoundabout, @model.Straight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/sharp_right_tag_merge_mirrored_matches_left_modifier" {
  assert_valid_case(@model.sharp_right, @model.Merge, @model.Left, true)
  assert_valid_case(@model.slight_right, @model.Merge, @model.SlightLeft, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/sharp_right_tag_merge_mirrored_does_not_match_right_modifier" {
  assert_valid_case(@model.sharp_right, @model.Merge, @model.Right, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/right_tag_non_merge_does_not_match_left_modifier" {
  assert_valid_case(@model.right, @model.Turn, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_straight_modifier" {
  assert_valid_case(@model.straight, @model.Turn, @model.Straight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_suppressed_type" {
  assert_valid_case(
    @model.straight,
    @model.Suppressed,
    @model.SlightRight,
    true,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_new_name_type" {
  assert_valid_case(@model.straight, @model.NewName, @model.Straight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_stay_on_roundabout" {
  assert_valid_case(
    @model.straight,
    @model.StayOnRoundabout,
    @model.Straight,
    true,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_enters_roundabout" {
  assert_valid_case(@model.straight, @model.EnterRoundabout, @model.Right, true)
  assert_valid_case(@model.straight, @model.EnterRotary, @model.Left, true)
  assert_valid_case(
    @model.straight,
    @model.EnterRoundaboutIntersection,
    @model.Straight,
    true,
  )
  assert_valid_case(
    @model.straight,
    @model.EnterAndExitRoundabout,
    @model.Straight,
    true,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_fork_with_slight_modifier" {
  assert_valid_case(@model.straight, @model.Fork, @model.SlightLeft, true)
  assert_valid_case(@model.straight, @model.Fork, @model.SlightRight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_does_not_match_fork_with_non_slight_modifier" {
  assert_valid_case(@model.straight, @model.Fork, @model.Right, false)
  assert_valid_case(@model.straight, @model.Fork, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_matches_continue_with_slight_modifier" {
  assert_valid_case(@model.straight, @model.Continue, @model.SlightLeft, true)
  assert_valid_case(@model.straight, @model.Continue, @model.SlightRight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_does_not_match_continue_with_non_slight_modifier" {
  assert_valid_case(@model.straight, @model.Continue, @model.Right, false)
  assert_valid_case(@model.straight, @model.Continue, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/straight_tag_does_not_match_random_turn" {
  assert_valid_case(@model.straight, @model.Turn, @model.Right, false)
  assert_valid_case(@model.straight, @model.Turn, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_matches_left_modifier" {
  assert_valid_case(@model.left, @model.Turn, @model.Left, true)
  assert_valid_case(@model.sharp_left, @model.Turn, @model.SharpLeft, true)
  assert_valid_case(@model.slight_left, @model.Turn, @model.SlightLeft, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_matches_stay_on_roundabout" {
  assert_valid_case(@model.left, @model.StayOnRoundabout, @model.Straight, true)
  assert_valid_case(
    @model.slight_left,
    @model.StayOnRoundabout,
    @model.Straight,
    true,
  )
  assert_valid_case(
    @model.sharp_left,
    @model.StayOnRoundabout,
    @model.Straight,
    true,
  )
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_merge_mirrored_matches_right_modifier" {
  assert_valid_case(@model.left, @model.Merge, @model.Right, true)
  assert_valid_case(@model.sharp_left, @model.Merge, @model.SharpRight, true)
  assert_valid_case(@model.slight_left, @model.Merge, @model.SlightRight, true)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_merge_mirrored_does_not_match_left_modifier" {
  assert_valid_case(@model.left, @model.Merge, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_non_merge_does_not_match_right_modifier" {
  assert_valid_case(@model.left, @model.Turn, @model.Right, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/left_tag_non_merge_straight_not_valid" {
  assert_valid_case(@model.left, @model.Turn, @model.Straight, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/merge_to_left_tag_always_returns_false" {
  assert_valid_case(@model.merge_to_left, @model.Turn, @model.Straight, false)
  assert_valid_case(@model.merge_to_left, @model.Merge, @model.Left, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/merge_to_right_tag_always_returns_false" {
  assert_valid_case(@model.merge_to_right, @model.Turn, @model.Straight, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherIsValidMatch/none_tag_returns_false" {
  assert_valid_case(@model.none, @model.Turn, @model.Straight, false)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/empty_lane_data_returns_unchanged" {
  let original = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let graph = @model.NodeBasedDynamicGraph::new()
  let lane_ids : Array[@model.LaneTupleIdPair] = []
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    original,
    [],
    graph,
    0U.to_uint16(),
    lane_ids,
  )
  assert_eq(result.length(), 2)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_entry_allowed_not_reversed" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 180.0, @model.Turn, @model.Straight),
  ]
  let ids : Array[@model.LaneTupleIdPair] = []
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(false),
    0U.to_uint16(),
    ids,
  )
  assert_eq(result[0].instruction.turn_type(), @model.Continue)
  assert_eq(result[0].instruction.direction_modifier_value(), @model.UTurn)
  assert_true(result[0].lane_data_id != @base.INVALID_LANE_DATAID)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_entry_not_allowed_returns_early" {
  let intersection = [test_road(0U, false, 0.0, @model.Turn, @model.UTurn)]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    @model.NodeBasedDynamicGraph::new(),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_reversed_no_second_road_returns_early" {
  let intersection = [test_road(0U, true, 0.0, @model.Turn, @model.UTurn)]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_reversed_no_valid_sharp_right_returns_early" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
  assert_eq(result[1].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_reversed_second_not_entry_allowed_returns_early" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, false, 45.0, @model.Turn, @model.SharpRight),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
  assert_eq(result[1].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_reversed_with_sharp_right" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 45.0, @model.Turn, @model.SharpRight),
    test_road(2U, true, 180.0, @model.Turn, @model.Straight),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[1].instruction.turn_type(), @model.Continue)
  assert_eq(result[1].instruction.direction_modifier_value(), @model.UTurn)
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/first_lane_uturn_skips_lane_zero_normal_matching_follows" {
  let intersection = [test_road(0U, true, 0.0, @model.Turn, @model.UTurn)]
  let ids : Array[@model.LaneTupleIdPair] = []
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.uturn, 0)],
    test_graph(false),
    0U.to_uint16(),
    ids,
  )
  assert_eq(result[0].instruction.turn_type(), @model.Continue)
  assert_eq(result[0].instruction.direction_modifier_value(), @model.UTurn)
  assert_true(result[0].lane_data_id != @base.INVALID_LANE_DATAID)
  assert_eq(ids.length(), 1)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/non_uturn_lanes_only_normal_matching" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 180.0, @model.Turn, @model.Straight),
    test_road(2U, true, 270.0, @model.Turn, @model.Left),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.straight, 0), test_lane(@model.left, 1)],
    @model.NodeBasedDynamicGraph::new(),
    0U.to_uint16(),
    [],
  )
  assert_true(result[1].lane_data_id != @base.INVALID_LANE_DATAID)
  assert_true(result[2].lane_data_id != @base.INVALID_LANE_DATAID)
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/normal_matching_loop" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, true, 180.0, @model.Turn, @model.Straight),
    test_road(3U, true, 270.0, @model.Turn, @model.Left),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [
      test_lane(@model.right, 0),
      test_lane(@model.straight, 1),
      test_lane(@model.left, 2),
    ],
    @model.NodeBasedDynamicGraph::new(),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[1].lane_data_id, 0U.to_uint16())
  assert_eq(result[2].lane_data_id, 1U.to_uint16())
  assert_eq(result[3].lane_data_id, 2U.to_uint16())
  assert_eq(intersection[1].lane_data_id, @base.INVALID_LANE_DATAID)
  assert_eq(intersection[2].lane_data_id, @base.INVALID_LANE_DATAID)
  assert_eq(intersection[3].lane_data_id, @base.INVALID_LANE_DATAID)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/trailing_uturn_not_reversed" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.right, 0), test_lane(@model.uturn, 1)],
    test_graph(false),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Continue)
  assert_eq(result[0].instruction.direction_modifier_value(), @model.UTurn)
  assert_true(result[1].lane_data_id != @base.INVALID_LANE_DATAID)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/trailing_uturn_reversed_last_road_not_entry_allowed_returns_early" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
    test_road(2U, false, 315.0, @model.Turn, @model.SharpLeft),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.right, 0), test_lane(@model.uturn, 1)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[2].instruction.turn_type(), @model.Turn)
  assert_eq(result[2].instruction.direction_modifier_value(), @model.SharpLeft)
}

///|
test "unit_tests/extractor/turn_lane_matcher_tests.cpp::TurnLaneMatcherTriviallyMatchLanesToTurns/trailing_uturn_reversed_last_road_not_sharp_left_returns_early" {
  let intersection = [
    test_road(0U, true, 0.0, @model.Turn, @model.UTurn),
    test_road(1U, true, 90.0, @model.Turn, @model.Right),
  ]
  let result = @guidance_analysis.trivially_match_lanes_to_turns(
    intersection,
    [test_lane(@model.right, 0), test_lane(@model.uturn, 1)],
    test_graph(true),
    0U.to_uint16(),
    [],
  )
  assert_eq(result[0].instruction.turn_type(), @model.Turn)
  assert_eq(result[1].instruction.turn_type(), @model.Turn)
}
