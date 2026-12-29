// MoonRoute infrastructure, no OSRM source.

///|
test "block results preserve ramp flags, class order, string bytes and obstacle values" {
  let way = @profile_api.ExtractionWay::new()
  way.name = "\u{feff}Étage"
  way.road_classification = @model.RoadClassification::with_values(
    true,
    true,
    true,
    @model.MOTORWAY_LINK,
    3,
  )
  way.forward_classes = { "toll": true, "ferry": false, "motorway": true }
  way.forward_rate = -0.0
  way.backward_speed = 12.375
  way.is_left_hand_driving = true
  let obstacle = @osm_ext.Obstacle::new(
    Gate,
    direction=Backward,
    duration=2.5,
    weight=0.75,
  )
  let obstacles = [(25L, obstacle)]
  assert_true(encode_block_results([way], obstacles, 16) is None)
  guard encode_block_results([way], obstacles, 4096) is Some(bytes) else {
    fail("Expected one serialized block")
  }
  let (ways, decoded_obstacles) = decode_block_results(bytes)
  let decoded = ways[0]
  assert_eq(decoded.name, way.name)
  assert_eq(
    decoded.forward_classes.iter().collect(),
    way.forward_classes.iter().collect(),
  )
  assert_true(decoded.road_classification.is_ramp_class())
  assert_eq(decoded.road_classification.get_class(), @model.MOTORWAY_LINK)
  assert_eq(decoded.road_classification.get_number_of_lanes(), 3)
  assert_eq(
    decoded.forward_rate.reinterpret_as_uint64(),
    way.forward_rate.reinterpret_as_uint64(),
  )
  assert_eq(decoded.backward_speed, way.backward_speed)
  assert_true(decoded.is_left_hand_driving)
  let (id, result) = decoded_obstacles[0]
  assert_eq(id, 25L)
  assert_true(
    result.kind == obstacle.kind && result.direction == obstacle.direction,
  )
  assert_eq(result.duration, obstacle.duration)
  assert_eq(result.weight, obstacle.weight)
  let (view_ways, view_obstacles) = decode_block_result_view(bytes)
  assert_eq(encode_block_results(view_ways, view_obstacles, 4096), Some(bytes))
}

///|
test "block result view rejects invalid lengths, counts and trailing bytes" {
  let way = @profile_api.ExtractionWay::new()
  way.name = "Étage"
  let obstacle = @osm_ext.Obstacle::new(Stop, direction=Both)
  let bytes = encode_block_results([way], [(25L, obstacle)], 4096).unwrap()
  for length in 0..<bytes.length() {
    try {
      ignore(decode_block_result_view(bytes[:length].to_owned()))
      fail("accepted a truncated block result at \{length}")
    } catch {
      @base.RuntimeError::_ | @base.Exception::_ => ()
      other => raise other
    }
  }
  for
    (offset, value) in [
      (0, b'\xff'),
      (4 + 12, b'\xff'),
      (4 + 21, b'\xff'),
      (4 + 21 + 4 + 48 + 3, b'\xff'),
      (bytes.length(), b'\x00'),
    ] {
    let damaged = @buffer.Buffer()
    damaged.write_bytesview(bytes[:offset])
    damaged.write_byte(value)
    if offset < bytes.length() {
      damaged.write_bytesview(bytes[offset + 1:])
    }
    try {
      ignore(decode_block_result_view(damaged.to_bytes()))
      fail("accepted a damaged block result at \{offset}")
    } catch {
      @base.RuntimeError::_ | @base.Exception::_ => ()
      other => raise other
    }
  }
}
