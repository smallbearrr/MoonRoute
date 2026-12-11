// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/files.hpp

///|
test "turn data archive restores checksum and data in a view and a container" {
  let path = "turn-data.test.tar"
  let input : @model.TurnDataExternalContainer = @model.TurnDataExternalContainer::from_arrays(
    [@model.TurnInstruction::new(7, 3)],
    [4],
    [17],
    [@model.TurnBearing::TurnBearing(value=11.25)],
    [@model.TurnBearing::TurnBearing(value=19.6875)],
  )
  @model.write_turn_data(path, input, 0x12345678U)
  let external : @model.TurnDataExternalContainer = @model.TurnDataExternalContainer::new()
  assert_eq(@model.read_turn_data_into(path, external), 0x12345678U)
  assert_eq(external.get_entry_class_id(0U), 17)
  assert_eq(external.get_lane_data_id(0U), 4)
  assert_eq(external.get_turn_instruction(0U).type_, 7)
  assert_eq(external.get_turn_instruction(0U).direction_modifier, 3)
  assert_eq(external.get_pre_turn_bearing(0U).bearing, 8)
  assert_eq(external.get_post_turn_bearing(0U).bearing, 14)
  let view = @model.TurnDataView::new([], [], [], [], [])
  assert_eq(@model.read_turn_data_into(path, view), 0x12345678U)
  assert_eq(view.get_entry_class_id(0U), 17)
  assert_eq(view.get_lane_data_id(0U), 4)
  let (output, checksum) = @model.read_turn_data(path)
  assert_eq(checksum, 0x12345678U)
  assert_eq(output.get_turn_instruction(0U).type_, 7)
  assert_eq(output.get_turn_instruction(0U).direction_modifier, 3)
  assert_eq(output.get_pre_turn_bearing(0U).bearing, 8)
  assert_eq(output.get_post_turn_bearing(0U).bearing, 14)
}
