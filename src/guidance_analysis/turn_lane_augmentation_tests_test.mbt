// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/guidance/turn_lane_augmentation.cpp

///|
test "handle_none_value_at_simple_turn_preserves_input_lane_data" {
  let lane_data : @model.LaneDataVector = [
    { tag: @model.none, from: 0, to: 0, },
  ]
  let intersection : @model.Intersection = [
    {
      eid: 0U,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 0.0,
      entry_allowed: false,
      angle: 0.0,
      instruction: @model.TurnInstruction::new(@model.Turn, @model.UTurn),
      lane_data_id: @base.INVALID_LANE_DATAID,
    },
    {
      eid: 1U,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 0.0,
      entry_allowed: true,
      angle: 90.0,
      instruction: @model.TurnInstruction::new(@model.Turn, @model.Right),
      lane_data_id: @base.INVALID_LANE_DATAID,
    },
  ]
  let result = @guidance_analysis.handle_none_value_at_simple_turn(
    lane_data, intersection,
  )
  assert_eq(result[0].tag, @model.right)
  assert_eq(lane_data[0].tag, @model.none)
}
