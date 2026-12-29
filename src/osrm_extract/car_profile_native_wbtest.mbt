// MoonRoute infrastructure, no OSRM source.

///|
fn assert_car_way(
  actual : @profile_api.ExtractionWay,
  expected : @profile_api.ExtractionWay,
  sample : Int32,
) -> Unit raise {
  assert_eq(
    actual.forward_speed,
    expected.forward_speed,
    msg="way \{sample} forward_speed",
  )
  assert_eq(
    actual.backward_speed,
    expected.backward_speed,
    msg="way \{sample} backward_speed",
  )
  assert_eq(
    actual.forward_rate,
    expected.forward_rate,
    msg="way \{sample} forward_rate",
  )
  assert_eq(
    actual.backward_rate,
    expected.backward_rate,
    msg="way \{sample} backward_rate",
  )
  assert_eq(actual.duration, expected.duration, msg="way \{sample} duration")
  assert_eq(actual.weight, expected.weight, msg="way \{sample} weight")
  assert_eq(actual.name, expected.name, msg="way \{sample} name")
  assert_eq(
    actual.forward_ref,
    expected.forward_ref,
    msg="way \{sample} forward_ref",
  )
  assert_eq(
    actual.backward_ref,
    expected.backward_ref,
    msg="way \{sample} backward_ref",
  )
  assert_eq(
    actual.pronunciation,
    expected.pronunciation,
    msg="way \{sample} pronunciation",
  )
  assert_eq(
    actual.destinations,
    expected.destinations,
    msg="way \{sample} destinations",
  )
  assert_eq(actual.exits, expected.exits, msg="way \{sample} exits")
  assert_eq(
    actual.turn_lanes_forward,
    expected.turn_lanes_forward,
    msg="way \{sample} turn_lanes_forward",
  )
  assert_eq(
    actual.turn_lanes_backward,
    expected.turn_lanes_backward,
    msg="way \{sample} turn_lanes_backward",
  )
  assert_eq(
    actual.forward_travel_mode,
    expected.forward_travel_mode,
    msg="way \{sample} forward_travel_mode",
  )
  assert_eq(
    actual.backward_travel_mode,
    expected.backward_travel_mode,
    msg="way \{sample} backward_travel_mode",
  )
  assert_eq(
    actual.roundabout,
    expected.roundabout,
    msg="way \{sample} roundabout",
  )
  assert_eq(actual.circular, expected.circular, msg="way \{sample} circular")
  assert_eq(
    actual.is_startpoint,
    expected.is_startpoint,
    msg="way \{sample} is_startpoint",
  )
  assert_eq(
    actual.forward_restricted,
    expected.forward_restricted,
    msg="way \{sample} forward_restricted",
  )
  assert_eq(
    actual.backward_restricted,
    expected.backward_restricted,
    msg="way \{sample} backward_restricted",
  )
  assert_eq(
    actual.is_left_hand_driving,
    expected.is_left_hand_driving,
    msg="way \{sample} is_left_hand_driving",
  )
  assert_eq(
    actual.highway_turn_classification,
    expected.highway_turn_classification,
    msg="way \{sample} highway_turn_classification",
  )
  assert_eq(
    actual.access_turn_classification,
    expected.access_turn_classification,
    msg="way \{sample} access_turn_classification",
  )
  assert_true(
    actual.forward_classes == expected.forward_classes,
    msg="way \{sample} forward_classes",
  )
  assert_true(
    actual.backward_classes == expected.backward_classes,
    msg="way \{sample} backward_classes",
  )
  let actual_road = actual.road_classification
  let expected_road = expected.road_classification
  assert_eq(
    actual_road.is_motorway_class(),
    expected_road.is_motorway_class(),
    msg="way \{sample} motorway",
  )
  assert_eq(
    actual_road.is_ramp_class(),
    expected_road.is_ramp_class(),
    msg="way \{sample} ramp",
  )
  assert_eq(
    actual_road.is_link_class(),
    expected_road.is_link_class(),
    msg="way \{sample} link",
  )
  assert_eq(
    actual_road.is_low_priority_road_class(),
    expected_road.is_low_priority_road_class(),
    msg="way \{sample} ignored",
  )
  assert_eq(
    actual_road.get_class(),
    expected_road.get_class(),
    msg="way \{sample} priority",
  )
  assert_eq(
    actual_road.get_number_of_lanes(),
    expected_road.get_number_of_lanes(),
    msg="way \{sample} lanes",
  )
}

///|
fn standard_car_samples() -> @osmium.Buffer {
  let buffer = @osmium.Buffer::new()
  let node_tags : Array[Array[(String, String)]] = [
    [],
    [
      ("barrier", "gate"),
      ("highway", "traffic_signals"),
      ("direction", "backward"),
      ("traffic_signals:direction", "forward"),
    ],
    [("barrier", "lift_gate"), ("highway", "stop"), ("stop", "minor")],
    [("barrier", "height_restrictor"), ("maxheight", "6'5")],
    [("barrier", "kerb"), ("kerb", "flush")],
    [("barrier", "wall"), ("access", ""), ("access", "yes")],
    [("barrier", "fence"), ("sensory", "audio")],
    [("highway", "stop"), ("direction", "both"), ("access", "no")],
    [("highway", "give_way"), ("direction", "backward")],
    [("highway", "stop_minor")],
    [("highway", "gate")],
    [("highway", "mini_roundabout")],
    [("highway", "turning_loop")],
    [("highway", "turning_circle")],
    [("highway", "traffic_calming")],
    [("highway", "crossing")],
    [("highway", "barrier")],
  ]
  for index, tags in node_tags {
    ignore(buffer.add_node(id=index.to_int64() + 1L, tags~))
  }
  let way_tags : Array[Array[(String, String)]] = [
    [],
    [("highway", ""), ("route", "")],
    [("highway", "footway"), ("name", "unused")],
    [
      ("highway", "path"),
      ("access:forward", "unknown"),
      ("street:name", "Side"),
      ("is_sidepath", "yes"),
    ],
    [("highway", "path"), ("maxspeed", "20"), ("ref", "unused")],
    [("highway", "path"), ("bridge", "movable"), ("duration", "00:01")],
    [
      ("highway", "unclassified"),
      ("lanes:forward", "2"),
      ("lanes:backward", "3"),
    ],
    [("highway", "service"), ("access", "private")],
    [("highway", "service"), ("access", "no"), ("name", "unused")],
    [
      ("highway", "service"),
      ("service", "emergency_access"),
      ("oneway", "yes"),
      ("destination", "Retained"),
    ],
    [
      ("highway", "motorway"),
      ("oneway", "alternating"),
      ("ref", "A1;A2"),
      ("destination", "A;B"),
    ],
    [("highway", "motorway"), ("oneway", "yes"), ("oneway:motorcar", "no")],
    [
      ("highway", "secondary"),
      ("oneway", "yes"),
      ("maxspeed", "30mph"),
      ("toll", "yes"),
      ("maxspeed:advisory:backward", "40"),
    ],
    [
      ("highway", "motorway_link"),
      ("oneway", "-1"),
      ("access", "private"),
      ("hov:lanes:forward", "designated|designated"),
    ],
    [("highway", "primary"), ("proposed", "cycleway")],
    [("highway", "primary"), ("railway", "construction")],
    [("highway", "primary"), ("construction", "minor")],
    [("highway", "proposed"), ("proposed", "primary")],
    [("highway", "area")],
    [("highway", "steps"), ("motorcar", "yes")],
    [("route", "ferry"), ("duration", "00:02"), ("access", "no")],
    [
      ("route", "ferry"),
      ("duration", "00:02"),
      ("access:backward", "no"),
      ("maxwidth:physical", "1.8"),
    ],
    [("route", "shuttle_train"), ("duration", "0"), ("priority", "backward")],
    [
      ("highway", "primary"),
      ("bridge", "movable"),
      ("capacity:car", "0"),
      ("oneway", "-1"),
    ],
    [
      ("highway", "primary"),
      ("maxheight:physical", "default"),
      ("maxheight", "1.2"),
      ("maxweight", "1t"),
      ("maxweightrating", "4500lbs"),
    ],
    [
      ("highway", "primary"),
      ("maxlength:forward", "15'8"),
      ("maxwidth:backward", "1,9"),
    ],
    [
      ("highway", "primary"),
      ("source:maxspeed", "FR:rural"),
      ("maxspeed:type:backward", "GB:nsl_single"),
    ],
    [
      ("highway", "primary"),
      ("maxspeed:advisory", "30.5MPH"),
      ("maxspeed", "50"),
    ],
    [
      ("highway", "primary"),
      ("maxspeed", "x-DE:motorway!"),
      ("surface", "snow"),
      ("tracktype", "grade4"),
      ("smoothness", "very_bad"),
    ],
    [
      ("highway", "residential"),
      ("width", "5.5"),
      ("lane_markings", "no"),
      ("priority", "forward"),
    ],
    [("highway", "residential"), ("lanes", "0"), ("driving_side", "left")],
    [
      ("highway", "primary"),
      ("turn:lanes:backward", "left|through|right"),
      ("lanes:psv:forward", "1"),
      ("lanes:bus:backward", "1"),
    ],
    [
      ("highway", "primary"),
      ("turn:lanes:forward", "left|through|right"),
      ("vehicle:lanes:forward", "no|yes|yes"),
    ],
    [
      ("highway", "primary"),
      ("hov", "designated"),
      ("lanes", "257"),
      ("name:pronunciation", "a"),
      ("junction:ref", "1;2"),
    ],
    [
      ("highway", "residential"),
      ("highway", "motorway"),
      ("access", ";private;yes;no"),
      ("name", ""),
      ("name", "duplicate"),
      ("ref", ";"),
    ],
    [
      ("highway", "living_street"),
      ("lanes", "2.0"),
      ("tunnel", "building_passage"),
      ("driving_side", "unknown"),
    ],
    [("highway", "residential"), ("lanes", "0x2")],
    [("highway", "cycleway"), ("motorcar", "yes"), ("name", "Straße")],
  ]
  for index, tags in way_tags {
    ignore(
      buffer.add_way(
        id=index.to_int64() + 1L,
        nodes=[@osmium.NodeRef::new(ref=1L), @osmium.NodeRef::new(ref=2L)],
        tags~,
      ),
    )
  }
  ignore(
    buffer.add_relation(
      id=100L,
      members=[
        @osmium.RelationMember::new(
          ref=7L,
          member_type=@osmium.ItemType::Way,
          role="from",
        ),
        @osmium.RelationMember::new(
          ref=2L,
          member_type=@osmium.ItemType::Node,
          role="via",
        ),
        @osmium.RelationMember::new(
          ref=8L,
          member_type=@osmium.ItemType::Way,
          role="to",
        ),
      ],
      tags=[("type", "restriction"), ("restriction:motorcar", "no_left_turn")],
    ),
  )
  ignore(
    buffer.add_relation(
      id=101L,
      members=[
        @osmium.RelationMember::new(
          ref=11L,
          member_type=@osmium.ItemType::Way,
          role="forward",
        ),
      ],
      tags=[
        ("type", "route"),
        ("route", "road"),
        ("ref", "R1"),
        ("direction", "north"),
      ],
    ),
  )
  ignore(
    buffer.add_relation(
      id=102L,
      members=[
        @osmium.RelationMember::new(ref=7L, member_type=Way, role="from"),
        @osmium.RelationMember::new(ref=2L, member_type=Node, role="via"),
        @osmium.RelationMember::new(ref=9L, member_type=Way, role="to"),
      ],
      tags=[("type", "maneuver"), ("maneuver", "turn"), ("direction", "right")],
    ),
  )
  buffer
}

///|
fn stash_car_routes(
  env : &@profile_api.ScriptingEnvironment,
  buffer : @osmium.Buffer,
) -> Unit raise {
  let relation_types = env.get_relations()
  assert_eq(relation_types, ["route"])
  let filter = @osmium.TagsFilter::new(false)
  for relation_type in relation_types {
    filter.add_rule(true, @osmium.TagMatcher::key_value("type", relation_type))
  }
  let stash = env.state().relations_stash
  for relation in buffer.relations() {
    if @osmium.match_any_of(relation.tags, filter) {
      stash.add_relation(relation)
    }
  }
  env.process_relation(@profile_api.ScriptingResults::new(osmium_buffer=buffer))
  assert_eq(stash.get_relations_num(), 1)
  let route = stash.get_relation(101L)
  let route_way = buffer.ways()[10]
  assert_eq(route_way.id, 11L)
  assert_eq(stash.get_relations_for(route_way).to_owned(), [101L])
  assert_eq(route.get_member_role_for_object(route_way), Some("forward"))
  assert_eq(route.get_value_by_key("ref"), Some("R1"))
  assert_eq(route.get_value_by_key("direction"), Some("north"))
}

///|
test "standard car callbacks match Lua across every observable way field" {
  let lua : &@profile_api.ScriptingEnvironment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "profiles/car.lua",
    [],
    driving_side_mode=@extractor_main.Off,
  )
  let native : &@profile_api.ScriptingEnvironment = @native_profile.NativeCarEnvironment::new()
  let buffer = standard_car_samples()
  assert_car_metadata(native, lua)
  let restrictions = @profile_api.RestrictionParser::new(
    true,
    true,
    lua.get_restrictions(),
  )
  let maneuvers = @profile_api.ManeuverOverrideRelationParser::new()
  for _ in 0..<3 {
    let lua : &@profile_api.ScriptingEnvironment = @lua_runtime.Sol2ScriptingEnvironment::new(
      "profiles/car.lua",
      [],
      driving_side_mode=@extractor_main.Off,
    )
    let native : &@profile_api.ScriptingEnvironment = @native_profile.NativeCarEnvironment::new()
    stash_car_routes(lua, buffer)
    stash_car_routes(native, buffer)
    let expected = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    let actual = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    let lua_cpu = @sys.spmd_cpu_time_microseconds()
    let lua_start = @bench.monotonic_clock_start()
    lua.process_elements(expected, restrictions, maneuvers)
    let lua_wall = @bench.monotonic_clock_end(lua_start)
    let lua_cpu_end = @sys.spmd_cpu_time_microseconds()
    let native_cpu = @sys.spmd_cpu_time_microseconds()
    let native_start = @bench.monotonic_clock_start()
    native.process_elements(actual, restrictions, maneuvers)
    let native_wall = @bench.monotonic_clock_end(native_start)
    let native_cpu_end = @sys.spmd_cpu_time_microseconds()
    assert_eq(actual.resulting_ways.length(), expected.resulting_ways.length())
    for sample, entry in actual.resulting_ways {
      assert_eq(entry.0.id, expected.resulting_ways[sample].0.id)
      assert_car_way(entry.1, expected.resulting_ways[sample].1, sample)
    }
    let route_way = expected.resulting_ways[10].1
    assert_eq(route_way.forward_ref, "A1; A2")
    assert_eq(route_way.backward_ref, "A1; A2")
    assert_car_obstacles(native, lua, buffer.nodes().length())
    assert_eq(
      actual.resulting_nodes.length(),
      expected.resulting_nodes.length(),
    )
    for index, entry in actual.resulting_nodes {
      assert_eq(entry.0.id, expected.resulting_nodes[index].0.id)
      assert_true(
        entry.1.node is None && expected.resulting_nodes[index].1.node is None,
      )
    }
    assert_eq(
      actual.resulting_restrictions.length(),
      expected.resulting_restrictions.length(),
    )
    assert_eq(actual.resulting_restrictions.length(), 1)
    for i, restriction in actual.resulting_restrictions {
      let other = expected.resulting_restrictions[i]
      assert_true(restriction.turn_path == other.turn_path)
      assert_eq(restriction.is_only, other.is_only)
      assert_true(
        restriction.condition.is_empty() && other.condition.is_empty(),
      )
    }
    assert_eq(
      actual.resulting_maneuver_overrides.length(),
      expected.resulting_maneuver_overrides.length(),
    )
    assert_eq(expected.resulting_maneuver_overrides.length(), 1)
    for i, override in actual.resulting_maneuver_overrides {
      let other = expected.resulting_maneuver_overrides[i]
      assert_true(override.turn_path == other.turn_path)
      assert_true(override.via_node == other.via_node)
      assert_eq(override.maneuver, other.maneuver)
      assert_eq(override.direction, other.direction)
    }
    let lua_cpu_us = lua_cpu_end.unwrap_or(0L) - lua_cpu.unwrap_or(0L)
    let native_cpu_us = native_cpu_end.unwrap_or(0L) - native_cpu.unwrap_or(0L)
    println(
      "car callbacks microseconds Lua wall=\{lua_wall} CPU=\{lua_cpu_us}, native wall=\{native_wall} CPU=\{native_cpu_us}",
    )
  }
}

///|
test "standard car ferry, service access and turn classes match fixed Lua" {
  let lua : &@profile_api.ScriptingEnvironment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "profiles/car.lua",
    [],
    driving_side_mode=@extractor_main.Off,
  )
  let native : &@profile_api.ScriptingEnvironment = @native_profile.NativeCarEnvironment::new()
  let ferry = @model.TRAVEL_MODE_FERRY
  let driving = @model.TRAVEL_MODE_DRIVING
  let inaccessible = @model.TRAVEL_MODE_INACCESSIBLE
  let cases = [
    (
      "forward access=no",
      [("route", "ferry"), ("access:forward", "no"), ("access:backward", "yes")],
      ferry,
      5.0,
      false,
      false,
    ),
    (
      "backward access=no",
      [("route", "ferry"), ("access:forward", "yes"), ("access:backward", "no")],
      ferry,
      5.0,
      false,
      false,
    ),
    (
      "forward oneway ferry",
      [("route", "ferry"), ("oneway", "yes")],
      ferry,
      5.0,
      false,
      false,
    ),
    (
      "reverse oneway ferry",
      [("route", "ferry"), ("oneway", "-1")],
      ferry,
      5.0,
      false,
      false,
    ),
    (
      "both ferry directions denied",
      [("route", "ferry"), ("access", "no")],
      inaccessible,
      -1.0,
      true,
      false,
    ),
    (
      "service_access=no",
      [("highway", "service"), ("service_access", "no")],
      driving,
      15.0,
      true,
      false,
    ),
    (
      "emergency access",
      [("highway", "service"), ("service", "emergency_access")],
      inaccessible,
      -1.0,
      true,
      false,
    ),
    (
      "private service",
      [("highway", "service"), ("access", "private")],
      driving,
      15.0,
      false,
      true,
    ),
    (
      "default turn classes",
      [("highway", "primary"), ("access", "yes")],
      driving,
      65.0,
      true,
      false,
    ),
  ]
  let buffer = @osmium.Buffer::new()
  for sample, (_, tags, _, _, _, _) in cases {
    ignore(
      buffer.add_way(
        id=sample.to_int64() + 1L,
        nodes=[@osmium.NodeRef::new(ref=1L), @osmium.NodeRef::new(ref=2L)],
        tags~,
      ),
    )
  }
  let restrictions = @profile_api.RestrictionParser::new(
    true,
    true,
    lua.get_restrictions(),
  )
  let maneuvers = @profile_api.ManeuverOverrideRelationParser::new()
  let expected = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  let actual = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  lua.process_elements(expected, restrictions, maneuvers)
  native.process_elements(actual, restrictions, maneuvers)
  assert_eq(expected.resulting_ways.length(), cases.length())
  assert_eq(actual.resulting_ways.length(), cases.length())
  for sample, (name, _, mode, speed, startpoint, restricted) in cases {
    let oracle = expected.resulting_ways[sample].1
    assert_car_way(actual.resulting_ways[sample].1, oracle, sample)
    assert_eq(oracle.forward_travel_mode, mode, msg=name)
    assert_eq(oracle.backward_travel_mode, mode, msg=name)
    assert_eq(oracle.forward_speed, speed, msg=name)
    assert_eq(oracle.backward_speed, speed, msg=name)
    assert_eq(oracle.is_startpoint, startpoint, msg=name)
    assert_eq(oracle.forward_restricted, restricted, msg=name)
    assert_eq(oracle.backward_restricted, restricted, msg=name)
    assert_eq(oracle.highway_turn_classification, 0, msg=name)
    assert_eq(oracle.access_turn_classification, 0, msg=name)
  }
}

///|
fn assert_car_metadata(
  actual : &@profile_api.ScriptingEnvironment,
  expected : &@profile_api.ScriptingEnvironment,
) -> Unit raise {
  let actual_props = actual.get_profile_properties()
  let expected_props = expected.get_profile_properties()
  assert_eq(
    actual_props.traffic_signal_penalty,
    expected_props.traffic_signal_penalty,
    msg="traffic_signal_penalty",
  )
  assert_eq(
    actual_props.u_turn_penalty,
    expected_props.u_turn_penalty,
    msg="u_turn_penalty",
  )
  assert_eq(
    actual_props.max_speed_for_map_matching,
    expected_props.max_speed_for_map_matching,
    msg="max_speed_for_map_matching",
  )
  assert_eq(
    actual_props.max_collapse_distance,
    expected_props.max_collapse_distance,
    msg="max_collapse_distance",
  )
  assert_eq(
    actual_props.continue_straight_at_waypoint,
    expected_props.continue_straight_at_waypoint,
    msg="continue_straight_at_waypoint",
  )
  assert_eq(
    actual_props.use_turn_restrictions,
    expected_props.use_turn_restrictions,
    msg="use_turn_restrictions",
  )
  assert_eq(
    actual_props.left_hand_driving,
    expected_props.left_hand_driving,
    msg="left_hand_driving",
  )
  assert_eq(
    actual_props.fallback_to_duration,
    expected_props.fallback_to_duration,
    msg="fallback_to_duration",
  )
  assert_eq(
    actual_props.weight_name,
    expected_props.weight_name,
    msg="weight_name",
  )
  assert_eq(
    actual_props.class_names,
    expected_props.class_names,
    msg="class_names",
  )
  assert_eq(
    actual_props.excludable_classes,
    expected_props.excludable_classes,
    msg="excludable_classes",
  )
  assert_eq(
    actual_props.weight_precision,
    expected_props.weight_precision,
    msg="weight_precision",
  )
  assert_eq(
    actual_props.force_split_edges,
    expected_props.force_split_edges,
    msg="force_split_edges",
  )
  assert_eq(
    actual_props.call_tagless_node_function,
    expected_props.call_tagless_node_function,
    msg="call_tagless_node_function",
  )
  assert_eq(
    actual_props.area_emit_visibility_graph,
    expected_props.area_emit_visibility_graph,
    msg="area_emit_visibility_graph",
  )
  assert_eq(
    actual_props.area_walking_speed,
    expected_props.area_walking_speed,
    msg="area_walking_speed",
  )
  assert_eq(
    actual_props.area_simplify_threshold,
    expected_props.area_simplify_threshold,
    msg="area_simplify_threshold",
  )
  assert_eq(actual.get_restrictions(), expected.get_restrictions())
  assert_eq(actual.get_class_names(), expected.get_class_names())
  assert_eq(actual.get_excludable_classes(), expected.get_excludable_classes())
  assert_eq(actual.get_name_suffix_list(), expected.get_name_suffix_list())
  assert_eq(actual.get_relations(), expected.get_relations())
  assert_eq(actual.needs_way_locations(), expected.needs_way_locations())
  assert_eq(
    actual.turn_processing_is_pure(),
    expected.turn_processing_is_pure(),
  )
}

///|
fn assert_car_obstacles(
  actual : &@profile_api.ScriptingEnvironment,
  expected : &@profile_api.ScriptingEnvironment,
  count : Int32,
) -> Unit raise {
  let actual_map = actual.state().obstacle_map
  let expected_map = expected.state().obstacle_map
  let ids : Array[@base.OSMNodeID] = Array::makei(count, i => {
    @base.to_alias(i.to_uint64() + 1UL)
  })
  // Present every node in both directions so preprocessing preserves
  // directional obstacles when the map translates IDs.
  let way_nodes = ids.copy()
  for i in 0..<count {
    way_nodes.push(ids[count - i - 1])
  }
  let offsets = [0, count, count * 2]
  actual_map.preProcess(way_nodes[:], offsets[:])
  expected_map.preProcess(way_nodes[:], offsets[:])
  actual_map.fixupNodes(ids[:])
  expected_map.fixupNodes(ids[:])
  for index in 0..<count {
    let actual = actual_map.get_all(index.to_uint())
    let expected = expected_map.get_all(index.to_uint())
    assert_eq(actual.length(), expected.length(), msg="node \{index + 1}")
    for i, obstacle in actual {
      assert_true(
        obstacle.kind == expected[i].kind,
        msg="node \{index + 1} obstacle type",
      )
      assert_true(
        obstacle.direction == expected[i].direction,
        msg="node \{index + 1} obstacle direction",
      )
      assert_eq(
        obstacle.duration,
        expected[i].duration,
        msg="node \{index + 1} obstacle duration",
      )
      assert_eq(
        obstacle.weight,
        expected[i].weight,
        msg="node \{index + 1} obstacle weight",
      )
    }
  }
}

///|
test "standard car turns match Lua with ordered and directional obstacles" {
  let lua : &@profile_api.ScriptingEnvironment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "profiles/car.lua",
    [],
    driving_side_mode=@extractor_main.Off,
  )
  let native : &@profile_api.ScriptingEnvironment = @native_profile.NativeCarEnvironment::new()
  let obstacles = [
    (1U, @osm_ext.Obstacle::new(@osm_ext.Type::Stop, duration=2.0)),
    (1U, @osm_ext.Obstacle::new(@osm_ext.Type::StopMinor, duration=2.0)),
    (1U, @osm_ext.Obstacle::new(@osm_ext.Type::Gate, duration=60.0)),
    (0U, @osm_ext.Obstacle::new(@osm_ext.Type::TrafficSignals, duration=2.0)),
    (1U, @osm_ext.Obstacle::new(@osm_ext.Type::GiveWay, duration=1.0)),
  ]
  for env in [lua, native] {
    let map = env.state().obstacle_map
    for (from, obstacle) in obstacles {
      map.emplace(from, 2U, obstacle)
    }
    map.sort()
  }
  let driving = @model.TRAVEL_MODE_DRIVING
  for
    (
      angle,
      roads,
      left,
      uturn,
      restricted,
      roundabout,
      faster,
      left_leg,
      source_distance,
      target_distance,
      target_mode,
      initial_duration,
    ) in [
      (
        -90.0, 4, false, false, false, false, true, false, 10.0, 30.0, driving, 0.0,
      ),
      (90.0, 4, true, false, false, false, true, true, 10.0, 30.0, driving, 0.0),
      (
        90.0, 3, false, false, true, true, false, false, 10.0, 30.0, driving, 0.0,
      ),
      (
        180.0, 2, false, true, true, false, false, false, 30.0, 10.0, driving, 0.0,
      ),
      (
        0.0, 2, false, false, false, false, false, false, 19.9, 20.1, driving, 0.0,
      ),
      (
        0.0, 2, false, false, false, false, false, false, 20.0, 20.1, driving, 0.0,
      ),
      (
        0.0,
        2,
        false,
        false,
        false,
        false,
        false,
        false,
        10.0,
        30.0,
        @model.TRAVEL_MODE_FERRY,
        0.0,
      ),
      (
        -30.0, 3, false, false, false, false, false, false, 10.0, 30.0, driving,
        100000.0,
      ),
      (
        0.0, 2, false, false, false, false, false, false, 10.0, 30.0, driving, -100000.0,
      ),
    ] {
    let source = @profile_api.ExtractionTurnLeg::new(
      false,
      false,
      false,
      1,
      0,
      0,
      20,
      source_distance,
      @model.PRIMARY,
      true,
      true,
    )
    let target = @profile_api.ExtractionTurnLeg::new(
      restricted,
      false,
      false,
      1,
      0,
      0,
      15,
      target_distance,
      @model.PRIMARY,
      true,
      true,
    )
    let faster_road = @profile_api.ExtractionTurnLeg::new(
      false,
      false,
      false,
      1,
      0,
      0,
      30,
      100.0,
      @model.PRIMARY,
      true,
      true,
    )
    let make_turn = () => {
      let turn = @profile_api.ExtractionTurn::new(
        angle,
        roads,
        uturn,
        true,
        left,
        false,
        driving,
        false,
        false,
        roundabout,
        1,
        0,
        0,
        20,
        @model.PRIMARY,
        restricted,
        target_mode,
        false,
        false,
        false,
        1,
        0,
        0,
        15,
        @model.PRIMARY,
        source,
        target,
        if faster && !left_leg {
          [faster_road]
        } else {
          []
        },
        if faster && left_leg {
          [faster_road]
        } else {
          []
        },
        1U,
        2U,
        3U,
      )
      turn.duration = initial_duration
      turn
    }
    let expected = make_turn()
    let actual = make_turn()
    lua.process_turn(expected)
    native.process_turn(actual)
    assert_eq(actual.duration, expected.duration)
    assert_eq(actual.weight, expected.weight)
  }
}

///|
async test "native selection validates the resolved entry and all first-search modules" {
  let standard = "profiles/car.lua"
  let config = @extractor_main.ExtractorConfig::new()
  config.profile_path = standard
  config.driving_side_index = "off"
  assert_true(use_native_car(true, config, @extractor_main.Off))
  assert_false(use_native_car(false, config, @extractor_main.Off))
  config.driving_side_index = "auto"
  assert_false(use_native_car(true, config, @extractor_main.Auto))
  config.driving_side_index = "off"
  config.location_dependent_data_paths = ["unused.geojson"]
  assert_false(use_native_car(true, config, @extractor_main.Off))

  let dir = "src/osrm_extract/testdata/.profile-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let original = @fs.read_binary(standard)
  let renamed = dir + "/alternate.lua"
  @fs.symlink(target=@fs.realpath(standard), renamed)
  assert_true(native_car_source_supported(renamed))
  @fs.remove(renamed)
  @fs.write_binary(renamed, original)
  assert_false(native_car_source_supported(renamed))
  @fs.mkdir(dir + "/lib")
  for i, entry in standard_car_sources {
    if i == 0 {
      continue
    }
    let (relative, _, _) = entry
    @fs.symlink(
      target=@fs.realpath("profiles/" + relative),
      dir + "/" + relative,
    )
  }
  assert_true(native_car_source_supported(renamed))
  let module = dir + "/lib/guidance.lua"
  let original_module = @fs.read_binary(module)
  @fs.remove(module)
  let changed = Buffer()
  changed.write_byte(b'X')
  changed.write_bytesview(original_module[1:])
  @fs.write_binary(module, changed.to_bytes())
  assert_false(native_car_source_supported(renamed))
  @fs.write_binary(module, original_module)
  let changed = Buffer()
  changed.write_byte(b'X')
  changed.write_bytesview(original[1:])
  @fs.write_binary(renamed, changed.to_bytes())
  assert_false(native_car_source_supported(renamed))
}

///|
async test "standard car way fields match Lua on every way in the PBF fixture" {
  let source = @osmium.BytesSource::new(
    @fs.read_binary("src/osrm_extract/testdata/monaco.osm.pbf"),
  )
  let reader = @osmium.Reader::new(source)
  let lua : &@profile_api.ScriptingEnvironment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "profiles/car.lua",
    [],
    driving_side_mode=@extractor_main.Off,
  )
  let native : &@profile_api.ScriptingEnvironment = @native_profile.NativeCarEnvironment::new()
  let restrictions = @profile_api.RestrictionParser::new(
    true,
    false,
    lua.get_restrictions(),
  )
  let maneuvers = @profile_api.ManeuverOverrideRelationParser::new()
  let mut ways = 0
  while reader.read() is Some(buffer) {
    let expected = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    let actual = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    lua.process_elements(expected, restrictions, maneuvers)
    native.process_elements(actual, restrictions, maneuvers)
    assert_eq(actual.resulting_ways.length(), expected.resulting_ways.length())
    for index, entry in actual.resulting_ways {
      assert_eq(entry.0.id, expected.resulting_ways[index].0.id)
      assert_car_way(entry.1, expected.resulting_ways[index].1, ways + index)
    }
    ways += actual.resulting_ways.length()
  }
  assert_eq(ways, 27377)
}

///|
fn run_native_standard_car_block_profile(
  input : String,
  output : String,
  workers : UInt32,
  worker_markers : @sys.ForkJoinBuffer?,
  serial~ : Bool = false,
) -> Unit raise {
  let config = @extractor_main.ExtractorConfig::new()
  config.input_path = input
  config.use_default_output_names(output + "/map")
  config.requested_num_threads = workers
  config.dump_nbg_graph = worker_markers is Some(_)
  let environment = @native_profile.NativeCarEnvironment::new(
    driving_side_index=@lua_runtime.new_driving_side_index(
      @extractor_main.Always,
    ),
  )
  let extractor = @extractor_main.Extractor::new(config)
  if serial {
    assert_eq(extractor.run(environment), 0)
    return
  }
  guard worker_markers is Some(worker_markers) else {
    assert_eq(
      extractor.run_with_block_profile(environment, () => {
        Some(environment.block_profile())
      }),
      0,
    )
    return
  }
  let restrictions = @profile_api.RestrictionParser::new(
    true,
    false,
    @profile_api.ScriptingEnvironment::get_restrictions(environment),
  )
  let maneuvers = @profile_api.ManeuverOverrideRelationParser::new()
  let state = @profile_api.ScriptingEnvironment::state(environment)
  let profile = @extractor_main.BlockProfile::new(buffer => {
    let pid = @sys.shm_process_id()
    let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    environment.process_elements(results, restrictions, maneuvers)
    let ways = []
    for (_, way) in results.resulting_ways {
      ways.push(way)
    }
    let node_ids : Array[@base.OSMNodeID] = []
    for (node, _) in results.resulting_nodes {
      node_ids.push(@base.to_alias(node.id.reinterpret_as_uint64()))
    }
    node_ids.sort()
    state.obstacle_map.fixupNodes(node_ids[:])
    let obstacles = []
    for index, node_id in node_ids {
      for obstacle in state.obstacle_map.get_all(index.reinterpret_as_uint()) {
        obstacles.push((node_id.value().reinterpret_as_int64(), obstacle))
      }
    }
    worker_markers.set_int(pid % 256, pid)
    (ways, obstacles)
  })
  assert_eq(
    extractor.run_with_block_profile(environment, () => Some(profile)),
    0,
  )
}

///|
// Run one arm per process so external CPU affinity and resource accounting
// can be applied to the same release test executable.
test "measure standard car on PBF block replay" {
  guard @sys.fs_getenv("MOONROUTE_BLOCK_BENCH_ARM") is Some(arm) else { return }
  let serial = match arm {
    "serial" => true
    "single" | "multi" | "legacy" => false
    _ => fail("unknown PBF block benchmark arm")
  }
  guard @sys.fs_getenv("MOONROUTE_BLOCK_BENCH_INPUT") is Some(input) &&
    @sys.fs_getenv("MOONROUTE_BLOCK_BENCH_OUTPUT") is Some(output) else {
    fail("the PBF block benchmark needs input and output paths")
  }
  @sys.fs_setenv("MOONROUTE_PBF_TIMING", Some("1"))
  @sys.fs_setenv(
    "MOONROUTE_PBF_SINGLE_WORKER",
    Some(if arm == "single" { "1" } else { "0" }),
  )
  @sys.fs_setenv(
    "MOONROUTE_PBF_LEGACY_BLOCK_DECODE",
    Some(if arm == "legacy" { "1" } else { "0" }),
  )
  @sys.fs_setenv("OSRM_EXTRACT_STAGE_TIMING", Some("1"))
  let cpu_start = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
  let start = @bench.monotonic_clock_start()
  run_native_standard_car_block_profile(input, output, 12U, None, serial~)
  let wall_us = @bench.monotonic_clock_end(start)
  let cpu_us = @sys.spmd_cpu_time_microseconds().unwrap_or(cpu_start) -
    cpu_start
  let parent_rss_bytes = @sys.peak_resident_memory_bytes().unwrap_or(0UL)
  println(
    "PBF block bench arm=\{arm} wall_us=\{wall_us} cpu_us=\{cpu_us} parent_rss_bytes=\{parent_rss_bytes}",
  )
}

///|
async test "native standard car on block workers complete and replay in input order" {
  let dir = "src/osrm_extract/testdata/.native-on-block-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = "src/osrm_extract/testdata/monaco.osm.pbf"
  let serial = dir + "/serial"
  let parallel = dir + "/parallel"
  @fs.mkdir(serial)
  @fs.mkdir(parallel)
  let serial_markers = @sys.ForkJoinBuffer::new(256, 4)
  defer serial_markers.close()
  let parallel_markers = @sys.ForkJoinBuffer::new(256, 4)
  defer parallel_markers.close()
  run_native_standard_car_block_profile(input, serial, 1U, Some(serial_markers))
  run_native_standard_car_block_profile(
    input,
    parallel,
    4U,
    Some(parallel_markers),
  )
  let mut completed_workers = 0
  for index in 0..<256 {
    if parallel_markers.get_int(index) != 0 {
      completed_workers += 1
    }
  }
  assert_true(completed_workers >= 2)
  let files = @fs.readdir(serial, sort=true)
  assert_eq(files.filter(file => file != "map.osrm.nbg").length(), 21)
  assert_eq(@fs.readdir(parallel, sort=true), files)
  for file in files {
    assert_eq(
      @fs.read_binary(parallel + "/" + file),
      @fs.read_binary(serial + "/" + file),
      msg=file,
    )
  }
}
