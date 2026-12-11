// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/turn_classification.cpp

///|
test "unit_tests/extractor/turn_classification.cpp::turn_classification/records_the_roads_within_capacity_and_no_more" {
  let capacity = @model.CAPACITY
  let roads = capacity + 8U
  let intersection : @model.Intersection = []
  for index = 0U; index < roads; index = index + 1U {
    let bearing = 360.0 * index.to_double() / roads.to_double()
    intersection.push({
      eid: index,
      initial_bearing: bearing,
      perceived_bearing: bearing,
      segment_length: 10.0,
      entry_allowed: true,
      angle: bearing,
      instruction: @model.TurnInstruction::no_turn(),
      lane_data_id: @base.INVALID_LANE_DATAID,
    })
  }
  let location = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let (entry_class, _) = @guidance_analysis.classify_intersection(
    intersection, location,
  )
  for index = 0U; index < roads; index = index + 1U {
    assert_eq(entry_class.allowsEntry(index), index < capacity)
  }
}

///|
test "classify_intersection_preserves_input_order" {
  let intersection : @model.Intersection = [
    {
      eid: 0U,
      initial_bearing: 270.0,
      perceived_bearing: 270.0,
      segment_length: 10.0,
      entry_allowed: true,
      angle: 270.0,
      instruction: @model.TurnInstruction::no_turn(),
      lane_data_id: @base.INVALID_LANE_DATAID,
    },
    {
      eid: 1U,
      initial_bearing: 0.0,
      perceived_bearing: 0.0,
      segment_length: 10.0,
      entry_allowed: true,
      angle: 0.0,
      instruction: @model.TurnInstruction::no_turn(),
      lane_data_id: @base.INVALID_LANE_DATAID,
    },
    {
      eid: 2U,
      initial_bearing: 90.0,
      perceived_bearing: 90.0,
      segment_length: 10.0,
      entry_allowed: true,
      angle: 90.0,
      instruction: @model.TurnInstruction::no_turn(),
      lane_data_id: @base.INVALID_LANE_DATAID,
    },
  ]
  let location = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  ignore(@guidance_analysis.classify_intersection(intersection, location))
  assert_eq(intersection[0].perceived_bearing, 270.0)
  assert_eq(intersection[1].perceived_bearing, 0.0)
  assert_eq(intersection[2].perceived_bearing, 90.0)
}
