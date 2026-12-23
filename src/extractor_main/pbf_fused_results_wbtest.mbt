// MoonRoute infrastructure, no OSRM source.

///|
test "compact node replay matches the reader callback in file order" {
  let actual_memory = @ebg.ExtractionContainers::new()
  let expected_memory = @ebg.ExtractionContainers::new()
  let actual = ExtractorCallbacks::new(
    actual_memory,
    Map([]),
    @ds.ConcurrentIDMap::new(),
    @model.ProfileProperties::new(),
  )
  let expected = ExtractorCallbacks::new(
    expected_memory,
    Map([]),
    @ds.ConcurrentIDMap::new(),
    @model.ProfileProperties::new(),
  )
  let input = @osmium.Buffer::new()
  let source : Array[(Int64, Int32, Int32)] = [
    (17L, -1800000000, 900000000),
    (-9L, 1800000000, -900000000),
    (3L, 5, -5),
    (14L, -15, 15),
    (100L, -123456785, 876543215),
  ]
  let payload = @buffer.Buffer()
  payload.write_int_le(source.length())
  for (id, x, y) in source {
    ignore(input.add_node(id~, location={ x, y, }))
    payload.write_int64_le(id)
    payload.write_int_le(x)
    payload.write_int_le(y)
  }
  payload.write_int_le(0)
  payload.write_int_le(0)
  payload.write_int_le(0)
  for node in input.nodes() {
    expected.process_node(node, @profile_api.ExtractionNode::new())
  }
  let compact = decode_fused_block_results(
    payload.to_bytes(),
    direct_nodes=true,
  )
  assert_eq(compact.callbacks.resulting_nodes.length(), 0)
  let records = compact.nodes.unwrap()
  assert_eq(records.count, source.length())
  actual.replay_fused_nodes(records)
  assert_true(actual_memory.all_nodes_list == expected_memory.all_nodes_list)
  assert_eq(
    actual_memory.all_nodes_list.map(node => node.node_id.value()),
    source.map(node => node.0.reinterpret_as_uint64()),
  )
}

///|
test "compact node replay validates all coordinates before exposing records" {
  let payload = @buffer.Buffer()
  payload.write_int_le(2)
  for (id, x, y) in [(1L, 0, 0), (2L, 1800000001, 0)] {
    payload.write_int64_le(id)
    payload.write_int_le(x)
    payload.write_int_le(y)
  }
  payload.write_int_le(0)
  payload.write_int_le(0)
  payload.write_int_le(0)
  try {
    ignore(decode_fused_block_results(payload.to_bytes(), direct_nodes=true))
    fail("invalid location must reject the whole block")
  } catch {
    @base.Exception(message) =>
      assert_eq(message, "invalid fused node location")
    other => raise other
  }
}

///|
test "compact decode rejects a valid node block with a damaged tail" {
  let input = @osmium.Buffer::new()
  ignore(input.add_node(id=7L, location={ x: 0, y: 0, }))
  ignore(input.add_way(id=8L, nodes=[@osmium.NodeRef::new(ref=7L)]))
  let way_result = @profile_api.ExtractionWay::new()
  let encoded = encode_fused_block_results(
    input,
    [way_result],
    [(7L, @osm_ext.Obstacle::new(@osm_ext.Type::Gate))],
    FUSED_PBF_RESULT_CAPACITY,
  ).unwrap()
  let damaged = encoded[:encoded.length() - 1].to_owned()
  try {
    ignore(decode_fused_block_results(damaged, direct_nodes=true))
    fail("damaged tail must reject the entire payload")
  } catch {
    @base.RuntimeError(code, _) =>
      assert_eq(code.value(), @base.ErrorCode::UnexpectedEndOfFile.value())
    other => raise other
  }
}

///|
test "fused PBF result codec preserves callback inputs and profile outputs" {
  let input = @osmium.Buffer::new()
  ignore(
    input.add_node(id=11L, location=@osmium.Location::new(lon=12.5, lat=48.25)),
  )
  ignore(
    input.add_node(id=12L, location=@osmium.Location::new(lon=12.6, lat=48.3)),
  )
  ignore(
    input.add_way(id=21L, nodes=[
      @osmium.NodeRef::new(ref=11L),
      @osmium.NodeRef::new(ref=12L),
    ]),
  )
  ignore(
    input.add_way(id=22L, nodes=[
      @osmium.NodeRef::new(ref=12L),
      @osmium.NodeRef::new(ref=11L),
    ]),
  )
  ignore(
    input.add_relation(
      id=31L,
      members=[
        @osmium.RelationMember::new(ref=21L, member_type=Way, role="from"),
        @osmium.RelationMember::new(ref=11L, member_type=Node, role="via"),
        @osmium.RelationMember::new(ref=22L, member_type=Way, role="to"),
      ],
      tags=[("type", "restriction"), ("restriction", "no_left_turn")],
    ),
  )
  ignore(
    input.add_relation(
      id=32L,
      members=[
        @osmium.RelationMember::new(ref=21L, member_type=Way, role="from"),
        @osmium.RelationMember::new(ref=11L, member_type=Node, role="via"),
        @osmium.RelationMember::new(ref=22L, member_type=Way, role="to"),
      ],
      tags=[
        ("type", "maneuver"),
        ("maneuver", "continue"),
        ("direction", "north"),
      ],
    ),
  )
  let way_result = @profile_api.ExtractionWay::new()
  way_result.forward_speed = 35.0
  way_result.backward_speed = 20.0
  way_result.forward_rate = 7.5
  way_result.backward_rate = 6.25
  way_result.duration = 9.5
  way_result.weight = 8.5
  way_result.forward_ref = "A12"
  way_result.backward_ref = "B12"
  way_result.pronunciation = "route-name"
  way_result.destinations = "center"
  way_result.exits = "exit-4"
  way_result.turn_lanes_forward = "left|through"
  way_result.turn_lanes_backward = "through|right"
  way_result.road_classification = @model.RoadClassification::with_values(
    true,
    true,
    false,
    @model.PRIMARY,
    3,
  )
  way_result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  way_result.backward_travel_mode = @model.TRAVEL_MODE_CYCLING
  way_result.name = "R 12"
  way_result.roundabout = true
  way_result.circular = true
  way_result.is_startpoint = true
  way_result.forward_restricted = true
  way_result.backward_restricted = false
  way_result.is_left_hand_driving = true
  way_result.highway_turn_classification = 0x31
  way_result.access_turn_classification = 0x42
  way_result.forward_classes["toll"] = true
  way_result.backward_classes["ferry"] = false
  let reverse_way_result = @profile_api.ExtractionWay::new()
  reverse_way_result.forward_speed = 18.0
  reverse_way_result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  let first_obstacle = @osm_ext.Obstacle::new(
    @osm_ext.Type::Stop,
    direction=@osm_ext.Direction::Forward,
    duration=2.5,
    weight=1.25,
  )
  let second_obstacle = @osm_ext.Obstacle::new(
    @osm_ext.Type::Gate,
    direction=@osm_ext.Direction::Backward,
    duration=7.25,
    weight=3.75,
  )
  let encoded = encode_fused_block_results(
    input,
    [way_result, reverse_way_result],
    [(12L, second_obstacle), (11L, first_obstacle)],
    1024 * 1024,
  ).unwrap()
  let decoded = decode_fused_block_results(encoded)
  assert_eq(decoded.callbacks.resulting_nodes.length(), 2)
  assert_eq(decoded.callbacks.resulting_ways.length(), 2)
  let (node, _) = decoded.callbacks.resulting_nodes[0]
  assert_eq(node.id, 11L)
  assert_eq(node.location.x, @osmium.Location::new(lon=12.5, lat=48.25).x)
  let external = @ebg.ExtractionContainers::new()
  let callbacks = ExtractorCallbacks::new(
    external,
    Map([]),
    @ds.ConcurrentIDMap::new(),
    @model.ProfileProperties::new(),
  )
  let empty_node_result = @profile_api.ExtractionNode::new()
  for (decoded_node, _) in decoded.callbacks.resulting_nodes {
    callbacks.process_node(decoded_node, empty_node_result)
  }
  assert_eq(external.all_nodes_list.length(), input.nodes().length())
  for index, original_node in input.nodes() {
    let converted = external.all_nodes_list[index]
    assert_true(
      converted.node_id ==
      @base.to_alias(original_node.id.reinterpret_as_uint64()),
    )
    assert_true(
      converted.lon ==
      @geo.to_fixed_unsafe_longitude(
        @geo.UnsafeFloatLongitude(original_node.location.lon()),
      ),
    )
    assert_true(
      converted.lat ==
      @geo.to_fixed_unsafe_latitude(
        @geo.UnsafeFloatLatitude(original_node.location.lat()),
      ),
    )
  }
  let (way, parsed) = decoded.callbacks.resulting_ways[0]
  assert_eq(way.id, 21L)
  assert_eq(way.nodes.map(node => node.ref), [11L, 12L])
  assert_eq(parsed.forward_speed, 35.0)
  assert_eq(parsed.backward_speed, 20.0)
  assert_eq(parsed.forward_rate, 7.5)
  assert_eq(parsed.backward_rate, 6.25)
  assert_eq(parsed.duration, 9.5)
  assert_eq(parsed.weight, 8.5)
  assert_eq(parsed.name, "R 12")
  assert_eq(parsed.forward_ref, "A12")
  assert_eq(parsed.backward_ref, "B12")
  assert_eq(parsed.pronunciation, "route-name")
  assert_eq(parsed.destinations, "center")
  assert_eq(parsed.exits, "exit-4")
  assert_eq(parsed.turn_lanes_forward, "left|through")
  assert_eq(parsed.turn_lanes_backward, "through|right")
  assert_eq(parsed.road_classification.get_class(), @model.PRIMARY)
  assert_eq(parsed.road_classification.get_number_of_lanes(), 3)
  assert_true(parsed.road_classification.is_ramp_class())
  assert_true(parsed.road_classification.is_link_class())
  assert_eq(parsed.forward_classes.get("toll"), Some(true))
  assert_eq(parsed.backward_classes.get("ferry"), Some(false))
  assert_eq(parsed.forward_travel_mode, @model.TRAVEL_MODE_DRIVING)
  assert_eq(parsed.backward_travel_mode, @model.TRAVEL_MODE_CYCLING)
  assert_true(parsed.roundabout)
  assert_true(parsed.circular)
  assert_true(parsed.is_startpoint)
  assert_true(parsed.forward_restricted)
  assert_false(parsed.backward_restricted)
  assert_true(parsed.is_left_hand_driving)
  assert_eq(parsed.highway_turn_classification, 0x31)
  assert_eq(parsed.access_turn_classification, 0x42)
  let relation_buffer = decoded.callbacks.osmium_buffer.unwrap()
  assert_eq(relation_buffer.relations().length(), 2)
  let expected_restrictions = @profile_api.RestrictionParser::new(true, false, []).try_parse(
    input.relations()[0],
  )
  let actual_restrictions = @profile_api.RestrictionParser::new(true, false, []).try_parse(
    relation_buffer.relations()[0],
  )
  assert_eq(actual_restrictions.length(), expected_restrictions.length())
  assert_eq(actual_restrictions[0].is_only, expected_restrictions[0].is_only)
  assert_true(
    actual_restrictions[0].turn_path == expected_restrictions[0].turn_path,
  )
  let maneuver_parser = @profile_api.ManeuverOverrideRelationParser::new()
  let expected_maneuver = maneuver_parser
    .try_parse(input.relations()[1])
    .unwrap()
  let actual_maneuver = maneuver_parser
    .try_parse(relation_buffer.relations()[1])
    .unwrap()
  assert_true(actual_maneuver.turn_path == expected_maneuver.turn_path)
  assert_eq(actual_maneuver.maneuver, expected_maneuver.maneuver)
  assert_eq(actual_maneuver.direction, expected_maneuver.direction)
  let relation = relation_buffer.relations()[0]
  assert_eq(relation.tags.get_value_by_key("restriction"), Some("no_left_turn"))
  assert_eq(relation.members.map(member => member.ref), [21L, 11L, 22L])
  assert_eq(relation.members.map(member => member.role), ["from", "via", "to"])
  assert_eq(decoded.obstacles.length(), 2)
  assert_eq(decoded.obstacles[0].0, 12L)
  assert_eq(decoded.obstacles[0].1.kind, @osm_ext.Type::Gate)
  assert_eq(decoded.obstacles[0].1.direction, @osm_ext.Direction::Backward)
  assert_eq(decoded.obstacles[0].1.duration, 7.25F)
  assert_eq(decoded.obstacles[0].1.weight, 3.75F)
  assert_eq(decoded.obstacles[1].0, 11L)
  assert_eq(decoded.obstacles[1].1.kind, @osm_ext.Type::Stop)
  assert_eq(decoded.obstacles[1].1.direction, @osm_ext.Direction::Forward)
  assert_eq(decoded.obstacles[1].1.duration, 2.5F)
  assert_eq(decoded.obstacles[1].1.weight, 1.25F)
}

///|
test "fused PBF result codec declines output beyond its bound" {
  let input = @osmium.Buffer::new()
  ignore(
    input.add_node(id=1L, location=@osmium.Location::new(lon=0.0, lat=0.0)),
  )
  assert_true(encode_fused_block_results(input, [], [], 1) is None)
}

///|
test "fused string budget includes the UTF-8 length and its prefix" {
  let writer = @buffer.Buffer()
  writer.write_int_le(42)
  let value = "A¢路🚗"
  let expected = @utf8.encode(value)
  assert_eq(expected.length(), 10)
  // There is room for all UTF-16 units, but the UTF-8 bytes need more.
  assert_false(writer.write_fused_string(value, 17))
  assert_eq(writer.length(), 4)
  assert_true(writer.write_fused_string(value, 18))
  let reader = @io.BufferReader::new(writer.to_bytes())
  let prefix : Int32 = reader.read_into()
  assert_eq(prefix, 42)
  assert_eq(reader.read_way_string(), value)
  assert_eq(reader.get_position(), 18)
}

///|
test "a single oversized relation role cannot exceed the worker slot" {
  let role = "路🚗".repeat(600_000)
  let relation = @osmium.Buffer::new()
  ignore(
    relation.add_relation(
      id=12L,
      members=[@osmium.RelationMember::new(ref=13L, member_type=Way, role~)],
      tags=[("type", "restriction")],
    ),
  )
  assert_true(
    encode_fused_block_results(relation, [], [], FUSED_PBF_RESULT_CAPACITY)
    is None,
  )
}

///|
test "large reference and member lists obey the exact encoded capacity" {
  let input = @osmium.Buffer::new()
  let refs = Array::makei(20_000, index => {
    @osmium.NodeRef::new(ref=-index.to_int64())
  })
  let members = Array::makei(20_000, index => {
    @osmium.RelationMember::new(
      ref=index.to_int64(),
      member_type=Way,
      role="沿🚗",
    )
  })
  ignore(input.add_way(id=7L, nodes=refs))
  ignore(input.add_relation(id=8L, members~))
  let results = [@profile_api.ExtractionWay::new()]
  assert_true(encode_fused_block_results(input, results, [], 64) is None)
  let full = encode_fused_block_results(input, results, [], 1024 * 1024).unwrap()
  assert_true(
    encode_fused_block_results(input, results, [], full.length() - 1) is None,
  )
  let exact = encode_fused_block_results(input, results, [], full.length()).unwrap()
  assert_eq(exact, full)
  let decoded = decode_fused_block_results(exact)
  let decoded_refs = decoded.callbacks.resulting_ways[0].0.nodes
  let decoded_members = decoded.callbacks.osmium_buffer.unwrap().relations()[0].members
  assert_eq(decoded_refs.length(), refs.length())
  assert_eq(decoded_members.length(), members.length())
  assert_eq(decoded_refs[19_999].ref, -19_999L)
  assert_eq(decoded_members[19_999].ref, 19_999L)
  assert_eq(decoded_members[19_999].role, "沿🚗")
}
