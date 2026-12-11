///|
test "lane data debug output uses lane names" {
  let lanes : Array[@model.TurnLaneData] = [
    { tag: @model.left, from: 2, to: 4, },
  ]
  assert_eq(
    debug_lane_data_vector(lanes[:]),
    " LaneDataVector {left(left) from: 2 to: 4}",
  )
}
