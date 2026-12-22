// MoonRoute infrastructure, no OSRM source.

///|
test "all schema builders and nested route fields" {
  let builder = @flatbuffers.Builder::new(initial_size=128)
  let compact = @flatbuffers.Builder::new_compact(initial_size=1)
  let expected = build_and_check_schema(builder)
  assert_eq(build_and_check_schema(compact), expected)
  assert_eq(compact.data.length(), 0)
  compact.reset()
  assert_eq(build_and_check_schema(compact), expected)
}

///|
fn build_and_check_schema(builder : @flatbuffers.Builder) -> Bytes raise {
  let label = builder.create_string("avenue")
  let polyline = builder.create_string("_p~iF~ps|U_ulLnnqC")
  let strings = builder.create_vector_offsets([label])
  let _bytes = builder.create_vector_u8([1, 3])
  let booleans = builder.create_vector_bool([true, false])
  let shorts = builder.create_vector_i16([10, 20])
  let positions = create_position_vector(builder, [
    { longitude: 1.25, latitude: -3.5, },
    { longitude: 2.0, latitude: 4.0, },
  ])

  let error_builder = ErrorBuilder::new(builder)
  error_builder.add_code(label)
  error_builder.add_message(label)
  let error = error_builder.finish()

  let waypoint_builder = WaypointBuilder::new(builder)
  waypoint_builder.add_hint(label)
  waypoint_builder.add_distance(12.5)
  waypoint_builder.add_name(label)
  waypoint_builder.add_location({ longitude: 1.25, latitude: -3.5, })
  waypoint_builder.add_nodes({
    first: 0x1122334455667788UL,
    second: 0x8877665544332211UL,
  })
  waypoint_builder.add_matchings_index(2U)
  waypoint_builder.add_waypoint_index(1U)
  waypoint_builder.add_alternatives_count(3U)
  waypoint_builder.add_trips_index(4U)
  let waypoint = waypoint_builder.finish()

  let group_builder = WaypointGroupBuilder::new(builder)
  group_builder.add_matched(true)
  group_builder.add_waypoints(builder.create_vector_offsets([waypoint]))
  group_builder.add_error(error)
  let group = group_builder.finish()

  let table_builder = TableResultBuilder::new(builder)
  table_builder.add_durations(builder.create_vector_f32([1.5]))
  table_builder.add_rows(1U.to_uint16())
  table_builder.add_cols(1U.to_uint16())
  table_builder.add_distances(builder.create_vector_f32([2.5]))
  table_builder.add_destinations(builder.create_vector_offsets([waypoint]))
  table_builder.add_fallback_speed_cells(builder.create_vector_u32([0U]))
  let table_result = table_builder.finish()

  let metadata = create_metadata_direct(builder, ["main", "side"])
  let annotation_builder = AnnotationBuilder::new(builder)
  annotation_builder.add_distance(builder.create_vector_u32([1U]))
  annotation_builder.add_duration(builder.create_vector_u32([2U]))
  annotation_builder.add_datasources(builder.create_vector_u32([0U]))
  annotation_builder.add_nodes(builder.create_vector_u64([3UL]))
  annotation_builder.add_weight(builder.create_vector_u32([4U]))
  annotation_builder.add_speed(builder.create_vector_f32([5.5]))
  annotation_builder.add_metadata(metadata)
  let annotation = annotation_builder.finish()

  let maneuver_builder = StepManeuverBuilder::new(builder)
  maneuver_builder.add_location({ longitude: 1.25, latitude: -3.5, })
  maneuver_builder.add_bearing_before(90U.to_uint16())
  maneuver_builder.add_bearing_after(180U.to_uint16())
  maneuver_builder.add_type(ManeuverType::RoundaboutTurn)
  maneuver_builder.add_modifier(Turn::SlightLeft)
  maneuver_builder.add_exit(2)
  let maneuver = maneuver_builder.finish()

  let lane_builder = LaneBuilder::new(builder)
  lane_builder.add_indications(builder.create_vector_u8([1, 3]))
  lane_builder.add_valid(true)
  let lane = lane_builder.finish()

  let intersection_builder = IntersectionBuilder::new(builder)
  intersection_builder.add_location({ longitude: 2.0, latitude: 4.0, })
  intersection_builder.add_bearings(shorts)
  intersection_builder.add_classes(strings)
  intersection_builder.add_entry(booleans)
  intersection_builder.add_in_bearing(10U)
  intersection_builder.add_out_bearing(20U)
  intersection_builder.add_lanes(builder.create_vector_offsets([lane]))
  let intersection = intersection_builder.finish()

  let step_builder = StepBuilder::new(builder)
  step_builder.add_distance(10.5)
  step_builder.add_duration(11.5)
  step_builder.add_polyline(polyline)
  step_builder.add_coordinates(positions)
  step_builder.add_weight(12.5)
  step_builder.add_name(label)
  step_builder.add_ref(label)
  step_builder.add_pronunciation(label)
  step_builder.add_destinations(label)
  step_builder.add_exits(label)
  step_builder.add_mode(label)
  step_builder.add_maneuver(maneuver)
  step_builder.add_intersections(builder.create_vector_offsets([intersection]))
  step_builder.add_rotary_name(label)
  step_builder.add_rotary_pronunciation(label)
  step_builder.add_driving_side(true)
  let step = step_builder.finish()

  let second_step_builder = StepBuilder::new(builder)
  second_step_builder.add_distance(2.5)
  second_step_builder.add_duration(3.5)
  second_step_builder.add_polyline(polyline)
  second_step_builder.add_coordinates(positions)
  second_step_builder.add_weight(4.5)
  second_step_builder.add_name(label)
  second_step_builder.add_maneuver(maneuver)
  second_step_builder.add_intersections(
    builder.create_vector_offsets([intersection]),
  )
  let second_step = second_step_builder.finish()

  let leg_builder = LegBuilder::new(builder)
  leg_builder.add_distance(20.5)
  leg_builder.add_duration(21.5)
  leg_builder.add_weight(22.5)
  leg_builder.add_summary(label)
  leg_builder.add_annotations(annotation)
  leg_builder.add_steps(builder.create_vector_offsets([step, second_step]))
  leg_builder.add_polyline(polyline)
  leg_builder.add_coordinates(positions)
  let leg = leg_builder.finish()

  let second_leg_builder = LegBuilder::new(builder)
  second_leg_builder.add_distance(25.5)
  second_leg_builder.add_duration(26.5)
  second_leg_builder.add_weight(27.5)
  second_leg_builder.add_summary(label)
  second_leg_builder.add_annotations(annotation)
  second_leg_builder.add_steps(
    builder.create_vector_offsets([second_step, step]),
  )
  second_leg_builder.add_polyline(polyline)
  second_leg_builder.add_coordinates(positions)
  let second_leg = second_leg_builder.finish()

  let route_builder = RouteObjectBuilder::new(builder)
  route_builder.add_distance(30.5)
  route_builder.add_duration(31.5)
  route_builder.add_weight(32.5)
  route_builder.add_weight_name(label)
  route_builder.add_confidence(0.75)
  route_builder.add_polyline(polyline)
  route_builder.add_coordinates(positions)
  route_builder.add_legs(builder.create_vector_offsets([leg, second_leg]))
  let route = route_builder.finish()

  let result_builder = FBResultBuilder::new(builder)
  result_builder.add_code(error)
  result_builder.add_data_version(label)
  result_builder.add_waypoints(builder.create_vector_offsets([waypoint]))
  result_builder.add_routes(builder.create_vector_offsets([route]))
  result_builder.add_table(table_result)
  result_builder.add_waypoints_grouped(builder.create_vector_offsets([group]))
  let result = result_builder.finish()
  finish_fbresult(builder, result)

  let snapshot = builder.finished_bytes()
  let root = @flatbuffers.root_table(snapshot[:])
  assert_false(root.get_bool(0, false))
  assert_true(root.get_bool(0, true))
  assert_eq(root.get_table(1).unwrap().get_string(0), Some("avenue"))
  assert_eq(root.vector_tables(3).length(), 1)
  assert_eq(root.get_string(2), Some("avenue"))
  assert_eq(root.vector_tables(6).length(), 1)
  let route_read = root.vector_tables(4)[0]
  assert_eq(route_read.get_f32(0, 0.0), 30.5)
  assert_eq(route_read.get_f32(1, 0.0), 31.5)
  assert_eq(route_read.get_f32(2, 0.0), 32.5)
  assert_eq(route_read.get_string(3), Some("avenue"))
  assert_eq(route_read.get_f32(4, 0.0), 0.75)
  assert_eq(route_read.get_string(5), Some("_p~iF~ps|U_ulLnnqC"))
  assert_eq(route_read.vector_struct_bytes(6, 8).length(), 2)
  assert_eq(route_read.vector_tables(7).length(), 2)
  let leg_read = route_read.vector_tables(7)[0]
  assert_eq(leg_read.get_f64(0, 0.0), 20.5)
  assert_eq(leg_read.get_f64(1, 0.0), 21.5)
  assert_eq(leg_read.get_f64(2, 0.0), 22.5)
  assert_eq(leg_read.get_string(3), Some("avenue"))
  let annotation_read = leg_read.get_table(4).unwrap()
  assert_eq(annotation_read.vector_u32(0), [1U])
  assert_eq(annotation_read.vector_u32(1), [2U])
  assert_eq(annotation_read.vector_u32(2), [0U])
  assert_eq(annotation_read.vector_u64(3), [3UL])
  assert_eq(annotation_read.vector_u32(4), [4U])
  assert_eq(annotation_read.vector_f32(5), [5.5])
  assert_eq(annotation_read.get_table(6).unwrap().vector_strings(0), [
    "main", "side",
  ])
  assert_eq(leg_read.get_string(6), Some("_p~iF~ps|U_ulLnnqC"))
  assert_eq(leg_read.vector_struct_bytes(7, 8).length(), 2)
  let step_read = leg_read.vector_tables(5)[0]
  assert_eq(leg_read.vector_tables(5).length(), 2)
  assert_eq(step_read.get_f32(0, 0.0), 10.5)
  assert_eq(step_read.get_f32(1, 0.0), 11.5)
  assert_eq(step_read.get_string(2), Some("_p~iF~ps|U_ulLnnqC"))
  assert_eq(step_read.vector_struct_bytes(3, 8).length(), 2)
  let coordinate_bytes = step_read.vector_struct_bytes(3, 8)
  assert_eq(
    coordinate_bytes[0],
    Bytes::from_array(
      [b'\x00', b'\x00', b'\xa0', b'\x3f', b'\x00', b'\x00', b'\x60', b'\xc0'][:],
    ),
  )
  let maneuver_read = step_read.get_table(11).unwrap()
  assert_eq(
    maneuver_read.get_struct_bytes(0, 8).unwrap(),
    Bytes::from_array(
      [b'\x00', b'\x00', b'\xa0', b'\x3f', b'\x00', b'\x00', b'\x60', b'\xc0'][:],
    ),
  )
  assert_eq(maneuver_read.get_u8(3, 0), 12)
  assert_eq(maneuver_read.get_u8(4, 0), 6)
  assert_eq(maneuver_read.get_u16(1, 0), 90U.to_uint16())
  assert_eq(maneuver_read.get_u16(2, 0), 180U.to_uint16())
  assert_eq(maneuver_read.get_u8(5, 0), 2)
  assert_eq(step_read.get_f32(4, 0.0), 12.5)
  assert_eq(step_read.get_string(5), Some("avenue"))
  assert_eq(step_read.get_string(6), Some("avenue"))
  assert_eq(step_read.get_string(7), Some("avenue"))
  assert_eq(step_read.get_string(8), Some("avenue"))
  assert_eq(step_read.get_string(9), Some("avenue"))
  assert_eq(step_read.get_string(10), Some("avenue"))
  assert_eq(step_read.get_string(13), Some("avenue"))
  assert_eq(step_read.get_string(14), Some("avenue"))
  assert_true(step_read.get_bool(15, false))
  let intersection_read = step_read.vector_tables(12)[0]
  assert_eq(
    intersection_read.get_struct_bytes(0, 8).unwrap(),
    Bytes::from_array(
      [b'\x00', b'\x00', b'\x00', b'\x40', b'\x00', b'\x00', b'\x80', b'\x40'][:],
    ),
  )
  assert_eq(intersection_read.vector_strings(2), ["avenue"])
  assert_eq(intersection_read.vector_bool(3), [true, false])
  assert_eq(intersection_read.get_u32(4, 0U), 10U)
  assert_eq(intersection_read.get_u32(5, 0U), 20U)
  assert_eq(intersection_read.vector_i16(1), [10, 20])
  let lane_read = intersection_read.vector_tables(6)[0]
  assert_true(lane_read.get_bool(1, false))
  assert_eq(lane_read.vector_u8(0), [1, 3])
  let table_read = root.get_table(5).unwrap()
  assert_eq(table_read.vector_f32(0), [1.5])
  assert_eq(table_read.get_u16(1, 0), 1)
  assert_eq(table_read.get_u16(2, 0), 1)
  assert_eq(table_read.vector_f32(3), [2.5])
  assert_eq(table_read.vector_tables(4).length(), 1)
  assert_eq(table_read.vector_u32(5), [0U])
  let second_leg_read = route_read.vector_tables(7)[1]
  assert_eq(second_leg_read.get_f64(0, 0.0), 25.5)
  assert_eq(second_leg_read.get_f64(1, 0.0), 26.5)
  assert_eq(second_leg_read.get_f64(2, 0.0), 27.5)
  assert_eq(second_leg_read.get_string(3), Some("avenue"))
  assert_eq(second_leg_read.get_string(6), Some("_p~iF~ps|U_ulLnnqC"))
  let second_step_read = second_leg_read.vector_tables(5)[0]
  assert_eq(second_step_read.get_f32(0, 0.0), 2.5)
  assert_eq(second_step_read.get_f32(1, 0.0), 3.5)
  assert_eq(second_step_read.get_f32(4, 0.0), 4.5)
  assert_eq(second_step_read.get_string(2), Some("_p~iF~ps|U_ulLnnqC"))
  let group_read = root.vector_tables(6)[0]
  assert_true(group_read.get_bool(0, false))
  assert_eq(group_read.vector_tables(1).length(), 1)
  let error_read = group_read.get_table(2).unwrap()
  assert_eq(error_read.get_string(0), Some("avenue"))
  assert_eq(error_read.get_string(1), Some("avenue"))
  let waypoint_read = root.vector_tables(3)[0]
  assert_eq(waypoint_read.get_string(0), Some("avenue"))
  assert_eq(waypoint_read.get_f32(1, 0.0), 12.5)
  assert_eq(waypoint_read.get_string(2), Some("avenue"))
  assert_eq(waypoint_read.get_u32(5, 0U), 2U)
  assert_eq(waypoint_read.get_u32(8, 0U), 4U)
  assert_eq(waypoint_read.get_struct_bytes(3, 8).unwrap().length(), 8)
  assert_eq(
    waypoint_read.get_struct_bytes(4, 16).unwrap(),
    Bytes::from_array(
      [
        b'\x88', b'\x77', b'\x66', b'\x55', b'\x44', b'\x33', b'\x22', b'\x11', b'\x11',
        b'\x22', b'\x33', b'\x44', b'\x55', b'\x66', b'\x77', b'\x88',
      ][:],
    ),
  )
  assert_eq(waypoint_read.get_u32(6, 0U), 1U)
  assert_eq(waypoint_read.get_u32(7, 0U), 3U)
  snapshot
}

///|
test "waypoint pair field requires eight byte alignment" {
  let builder = @flatbuffers.Builder::new()
  let waypoint_builder = WaypointBuilder::new(builder)
  waypoint_builder.add_nodes({ first: 17UL, second: 29UL, })
  let waypoint = waypoint_builder.finish()
  finish_fbresult(builder, waypoint)
  assert_eq(builder.finished_size() % 8, 0)
}
