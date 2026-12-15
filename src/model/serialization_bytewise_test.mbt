// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/serialization.hpp

///|
fn[T : @io.Bytewise] assert_buffer_encoding_roundtrip(value : T) -> Unit raise {
  let buffer = @buffer.Buffer()
  @io.Bytewise::encode(value, buffer, Some(T::byte_width()))
  let encoded = buffer.to_bytes()
  let previous = @io.Bytewise::to_bytes(value)
  assert_eq(encoded, previous)
  let decoded : T = @io.Bytewise::from_bytes(encoded[:])
  assert_eq(@io.Bytewise::to_bytes(decoded), previous)
}

///|
test "fixed records encode into a shared buffer with unchanged bytes" {
  assert_buffer_encoding_roundtrip(@model.TurnInstruction::new(17, 6))
  assert_buffer_encoding_roundtrip(@model.TurnBearing::TurnBearing(value=73.0))
  assert_buffer_encoding_roundtrip(@model.AreaPolygonSegment::{
    u: 1U,
    v: 2U,
    vertices_offset: 3U,
    num_vertices: 4U,
    rings_offset: 5U,
    num_rings: 6U,
    walking_speed: 7.5,
  })
  assert_buffer_encoding_roundtrip(@model.EdgeBasedNode::{
    geometry_id: @base.GeometryID::new(0xffffffffU, false),
    component_id: { id: 0xffffffffU, is_tiny: false, },
    annotation_id: 0xffffffffU,
    segregated: false,
  })
  let entry_class = @model.EntryClass::EntryClass()
  ignore(entry_class.activate(3U))
  ignore(entry_class.activate(63U))
  assert_buffer_encoding_roundtrip(entry_class)
  assert_buffer_encoding_roundtrip(@model.LaneTupleIdPair::{
    first: { lanes_in_turn: 2, first_lane_from_the_right: 3, },
    second: 0x4567,
  })
  assert_buffer_encoding_roundtrip(
    @model.EdgeBasedEdge::with_values(
      3U,
      4U,
      5U,
      @base.to_alias(-6),
      @base.to_alias(-8),
      @base.to_alias(7.5F),
      true,
      false,
    ),
  )
  assert_buffer_encoding_roundtrip(@model.StorageManeuverOverride::{
    node_sequence_offset_begin: 1U,
    node_sequence_offset_end: 2U,
    start_node: 3U,
    instruction_node: 4U,
    override_type: 5,
    direction: 6,
  })
  assert_buffer_encoding_roundtrip(
    @model.QueryNode::new(
      @geo.FixedLongitude(-7),
      @geo.FixedLatitude(8),
      @base.to_alias(9UL),
    ),
  )
  assert_buffer_encoding_roundtrip(@model.NBGToEBG::{
    u: 10U,
    v: 11U,
    forward_ebg_node: 12U,
    backward_ebg_node: 13U,
  })
  assert_buffer_encoding_roundtrip(@model.CompressedNodeBasedGraphEdge::{
    source: 14U,
    target: 15U,
  })
  assert_buffer_encoding_roundtrip(
    @model.NodeBasedEdge::with_values(
      1U,
      2U,
      @base.to_alias(-3),
      @base.to_alias(4),
      @base.to_alias(5.5),
      @base.GeometryID::new(6U, true),
      7U,
      @model.NodeBasedEdgeClassification::with_values(
        true,
        false,
        true,
        false,
        true,
        false,
        true,
        @model.RoadClassification::with_values(true, false, true, 9, 3),
        10,
        11,
      ),
    ),
  )
  assert_buffer_encoding_roundtrip(@model.NodeBasedEdgeAnnotation::{
    string_view_id: 1U,
    lane_description_id: 2,
    classes: 3,
    travel_mode: 4,
    is_left_hand_driving: true,
  })
  let sources = @model.Datasources::new()
  sources.set_source_name(2, "buffer")
  assert_buffer_encoding_roundtrip(sources)
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("distance")
  properties.set_class_name(0, "toll")
  assert_buffer_encoding_roundtrip(properties)
}

///|
test "ProfileProperties Bytewise layout and field round trip" {
  let properties : @model.ProfileProperties = {
    traffic_signal_penalty: 137,
    u_turn_penalty: 249,
    max_speed_for_map_matching: 31.25,
    max_collapse_distance: 47.5,
    continue_straight_at_waypoint: false,
    use_turn_restrictions: true,
    left_hand_driving: true,
    fallback_to_duration: false,
    weight_name: "distance",
    class_names: ["toll", "", "", "", "", "", "motorway"],
    excludable_classes: [3, 255, 255, 255, 255, 255, 127],
    weight_precision: 3U,
    force_split_edges: true,
    call_tagless_node_function: false,
    area_emit_visibility_graph: true,
    area_walking_speed: 2.75,
    area_simplify_threshold: 12.5,
  }

  let bytes = @io.Bytewise::to_bytes(properties)
  assert_eq(bytes.length(), 2112)
  assert_eq(bytes[0], b'\x89')
  assert_eq(bytes[4], b'\xf9')
  assert_eq(bytes[24], b'\x00')
  assert_eq(bytes[25], b'\x01')
  assert_eq(bytes[28], b'd')
  assert_eq(bytes[284], b't')
  assert_eq(bytes[2076], b'\x03')
  assert_eq(bytes[2084], b'\x03')
  assert_eq(bytes[2088], b'\x01')

  let restored : @model.ProfileProperties = @io.Bytewise::from_bytes(bytes[:])
  assert_eq(restored.traffic_signal_penalty, 137)
  assert_eq(restored.u_turn_penalty, 249)
  assert_eq(restored.max_speed_for_map_matching, 31.25)
  assert_eq(restored.max_collapse_distance, 47.5)
  assert_false(restored.continue_straight_at_waypoint)
  assert_true(restored.use_turn_restrictions)
  assert_true(restored.left_hand_driving)
  assert_false(restored.fallback_to_duration)
  assert_eq(restored.weight_name, "distance")
  assert_eq(restored.class_names[0], "toll")
  assert_eq(restored.class_names[6], "motorway")
  assert_eq(restored.excludable_classes[0], 3)
  assert_eq(restored.excludable_classes[6], 127)
  assert_eq(restored.weight_precision, 3U)
  assert_true(restored.force_split_edges)
  assert_false(restored.call_tagless_node_function)
  assert_true(restored.area_emit_visibility_graph)
  assert_eq(restored.area_walking_speed, 2.75)
  assert_eq(restored.area_simplify_threshold, 12.5)
  assert_eq(@io.Bytewise::to_bytes(restored), bytes)
  properties.set_weight_name("x")
  let shortened = @io.Bytewise::to_bytes(properties)
  assert_eq(shortened[28], b'x')
  assert_eq(shortened[29:284].to_array(), Array::make(255, b'\x00'))

  let path = "profile-literal.test.tar"
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @model.write_profile_properties(writer, "/properties", properties)
  writer.finish()
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  assert_eq(reader.read_entry_bytes("/properties"), shortened)
  let from_archive = @model.read_profile_properties(reader, "/properties")
  assert_eq(from_archive.weight_name, "x")
  assert_eq(@io.Bytewise::to_bytes(from_archive), shortened)
}

///|
test "Datasources Bytewise fixed arrays and name round trip" {
  let sources = @model.Datasources::new()
  sources.set_source_name(1, "obsolete")
  sources.set_source_name(1, "new")
  sources.set_source_name(0, "lua profile")
  sources.set_source_name(127, "speed table")
  sources.set_source_name(254, "last")
  let bytes = @io.Bytewise::to_bytes(sources)
  assert_eq(bytes.length(), 66048)
  assert_eq(bytes[0], b'\x0b')
  assert_eq(bytes[4], b'\x03')
  assert_eq(bytes[1020], b'l')
  assert_eq(bytes[1020 + 127 * 255], b's')
  assert_eq(bytes[1020 + 255 + 3], b'o')

  let restored : @model.Datasources = @io.Bytewise::from_bytes(bytes[:])
  assert_eq(restored.get_source_name(0), "lua profile")
  assert_eq(restored.get_source_name(1), "new")
  assert_eq(restored.get_source_name(127), "speed table")
  assert_eq(restored.get_source_name(254), "last")
  assert_eq(@io.Bytewise::to_bytes(restored), bytes)
}

///|
test "EdgeBasedNode Bytewise bit fields" {
  let node : @model.EdgeBasedNode = {
    geometry_id: @base.GeometryID::new(123U, true),
    component_id: { id: 456U, is_tiny: true, },
    annotation_id: 789U,
    segregated: true,
  }
  let bytes = @io.Bytewise::to_bytes(node)
  assert_eq(bytes.to_array(), [
    b'\x7b', b'\x00', b'\x00', b'\x80', b'\xc8', b'\x01', b'\x00', b'\x80', b'\x15',
    b'\x03', b'\x00', b'\x80',
  ])
  let restored : @model.EdgeBasedNode = @io.Bytewise::from_bytes(bytes[:])
  assert_eq(restored.geometry_id.id, node.geometry_id.id)
  assert_eq(restored.geometry_id.forward, node.geometry_id.forward)
  assert_eq(restored.component_id.id, node.component_id.id)
  assert_eq(restored.component_id.is_tiny, node.component_id.is_tiny)
  assert_eq(restored.annotation_id, node.annotation_id)
  assert_eq(restored.segregated, node.segregated)
}

///|
test "extractor records preserve archive entry sizes and values" {
  let path = "extractor-records.test.tar"
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("distance")
  let sources = @model.Datasources::new()
  sources.set_source_name(1, "speed table")
  let nodes = @model.EdgeBasedNodeDataContainer::from_arrays(
    [
      {
        geometry_id: @base.GeometryID::new(73U, true),
        component_id: { id: 8U, is_tiny: false, },
        annotation_id: 0U,
        segregated: true,
      },
    ],
    [
      {
        string_view_id: 0x11223344U,
        lane_description_id: 0x6655,
        classes: 3,
        travel_mode: @model.TRAVEL_MODE_CYCLING,
        is_left_hand_driving: true,
      },
    ],
  )
  let penalty : @model.ConditionalTurnPenalty = {
    turn_offset: 0x0102030405060708UL,
    location: @geo.Coordinate::new(
      @geo.FixedLongitude(123),
      @geo.FixedLatitude(-456),
    ),
    conditions: [
      {
        modifier: @ds.Off,
        times: [
          {
            from: { event: @ds.Sunset, minutes: -30, },
            to: { event: @ds.NoEvent, minutes: 1500, },
          },
        ],
        weekdays: [{ weekdays: 65, overnight_weekdays: 131, }],
        monthdays: [
          {
            from: { year: 2026, month: 12, day: 1, },
            to: { year: 2027, month: 1, day: 2, },
          },
        ],
      },
    ],
  }
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @model.write_profile_properties(writer, "/properties", properties)
  @model.write_datasources(writer, "/datasources", sources)
  @model.write_edge_based_node_data(writer, "/node_data", nodes)
  @model.write_conditional_turn_penalties(writer, "/penalties", [penalty])
  writer.finish()

  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  assert_eq(reader.read_element_count64("/properties"), 1UL)
  assert_eq(reader.read_entry_bytes("/properties").length(), 2112)
  assert_eq(reader.read_element_count64("/datasources"), 1UL)
  assert_eq(reader.read_entry_bytes("/datasources").length(), 66048)
  assert_eq(
    @model.read_profile_properties(reader, "/properties").weight_name,
    "distance",
  )
  assert_eq(
    @model.read_datasources(reader, "/datasources").get_source_name(1),
    "speed table",
  )
  assert_eq(reader.read_entry_bytes("/node_data/nodes").length(), 12)
  assert_eq(
    reader.read_entry_bytes("/node_data/annotations"),
    b"\x44\x33\x22\x11\x55\x66\x03\x12",
  )
  let nodes = @model.read_edge_based_node_data(reader, "/node_data")
  assert_eq(nodes.get_geometry_id(0U).id, 73U)
  assert_true(nodes.get_geometry_id(0U).forward)
  assert_true(nodes.is_segregated(0U))
  assert_eq(nodes.get_name_id(0U), 0x11223344U)
  assert_eq(nodes.get_travel_mode(0U), @model.TRAVEL_MODE_CYCLING)
  assert_true(nodes.is_left_hand_driving(0U))

  let bytes = reader.read_entry_bytes("/penalties")
  assert_eq(reader.read_element_count64("/penalties"), 100UL)
  assert_eq(
    bytes,
    b"\x01\x00\x00\x00\x00\x00\x00\x00" +
    b"\x08\x07\x06\x05\x04\x03\x02\x01\x38\xfe\xff\xff\x7b\x00\x00\x00" +
    b"\x01\x00\x00\x00\x00\x00\x00\x00\x03\x00\x00\x00" +
    b"\x01\x00\x00\x00\x00\x00\x00\x00\x04\x00\x00\x00\xe2\xff\xff\xff\x01\x00\x00\x00\xdc\x05\x00\x00" +
    b"\x01\x00\x00\x00\x00\x00\x00\x00\x41\x00\x00\x00\x83\x00\x00\x00" +
    b"\x01\x00\x00\x00\x00\x00\x00\x00\xea\x07\x00\x00\x0c\x01\x00\x00\xeb\x07\x00\x00\x01\x02\x00\x00",
  )
  let penalties = @model.read_conditional_turn_penalties(reader, "/penalties")
  assert_eq(penalties.length(), 1)
  let restored = penalties[0]
  assert_eq(restored.turn_offset, penalty.turn_offset)
  assert_eq(restored.location, penalty.location)
  assert_true(restored.conditions[0].modifier is Off)
  assert_eq(restored.conditions[0].times, penalty.conditions[0].times)
  assert_eq(restored.conditions[0].weekdays, penalty.conditions[0].weekdays)
  assert_eq(restored.conditions[0].monthdays, penalty.conditions[0].monthdays)
}

///|
test "shorter profile names zero all bytes after the name" {
  let path = "profile-short-names.test.tar"
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("distance")
  properties.set_weight_name("x")
  properties.set_class_name(0, "motorway")
  properties.set_class_name(0, "m")
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @model.write_profile_properties(writer, "/properties", properties)
  writer.finish()

  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let bytes = reader.read_entry_bytes("/properties")
  assert_eq(bytes[28], b'x')
  assert_eq(bytes[29:284].to_array(), Array::make(255, b'\x00'))
  assert_eq(bytes[284], b'm')
  assert_eq(bytes[285:540].to_array(), Array::make(255, b'\x00'))
  let restored = @model.read_profile_properties(reader, "/properties")
  assert_eq(restored.get_weight_name(), "x")
  assert_eq(restored.get_class_name_for_index(0), "m")
  assert_eq(@io.Bytewise::to_bytes(restored), bytes)
}

///|
test "profile archive writes do not affect later direct name assignments" {
  let path = "profile-name-write-history.test.tar"
  let written = @model.ProfileProperties::new()
  let unwritten = @model.ProfileProperties::new()
  written.weight_name = "distance"
  unwritten.weight_name = "distance"
  written.class_names[0] = "motorway"
  unwritten.class_names[0] = "motorway"
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @model.write_profile_properties(writer, "/before", written)
  written.weight_name = "x"
  unwritten.weight_name = "x"
  written.class_names[0] = "m"
  unwritten.class_names[0] = "m"
  @model.write_profile_properties(writer, "/with_prior_write", written)
  @model.write_profile_properties(writer, "/without_prior_write", unwritten)
  writer.finish()

  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let bytes = reader.read_entry_bytes("/with_prior_write")
  assert_eq(bytes, reader.read_entry_bytes("/without_prior_write"))
  assert_eq(bytes[28], b'x')
  assert_eq(bytes[29:284].to_array(), Array::make(255, b'\x00'))
  assert_eq(bytes[284], b'm')
  assert_eq(bytes[285:540].to_array(), Array::make(255, b'\x00'))
}

///|
test "profile name byte limit and legacy terminator" {
  let properties = @model.ProfileProperties::new()
  let prefix = "é".repeat(127) + "x"
  properties.weight_name = prefix + "y"
  properties.class_names[0] = "toll\u0000old"
  let bytes = @io.Bytewise::to_bytes(properties)
  assert_eq(properties.weight_name, prefix + "y")
  assert_eq(properties.class_names[0], "toll\u0000old")
  assert_eq(bytes[28:283].to_owned(), @utf8.encode(prefix))
  assert_eq(bytes[283], b'\x00')
  assert_eq(bytes[284:289].to_owned(), b"toll\x00")
  assert_eq(bytes[289:540].to_array(), Array::make(251, b'\x00'))

  let legacy_bytes = bytes.to_array()
  legacy_bytes[289] = b'o'
  let restored : @model.ProfileProperties = @io.Bytewise::from_bytes(
    Bytes::from_array(legacy_bytes)[:],
  )
  assert_eq(restored.weight_name, prefix)
  assert_eq(restored.class_names[0], "toll")
  assert_eq(@io.Bytewise::to_bytes(restored), bytes)
}
