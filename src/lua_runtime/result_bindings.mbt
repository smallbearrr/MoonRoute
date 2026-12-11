// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/scripting_environment_lua.cpp

///|
fn bind_result_way(
  state : @lua.State,
  road : @lua.UserType[@model.RoadClassification],
) -> @lua.UserType[@profile_api.ExtractionWay] {
  let classes : @lua.UserType[Map[String, Bool]] = @lua.UserType::new(
    state, "ClassMap",
  )
  classes.string_map((map, key) => map.get(key), (map, key, value) => {
    let enabled : Bool? = @lua.FromLua::from_lua_property(value)
    match enabled {
      Some(flag) => map.set(key, flag)
      None => map.remove(key)
    }
  })
  let wrap_classes = map => {
    let value = classes.wrap(map)
    if value is Userdata(data) && data.get_metatable() is Some(meta) {
      meta.set_str(
        "__pairs",
        @lua.Value::native("ClassMap.__pairs", (_, _) => {
          let entries = map.iter()
          let next = @lua.Value::native("ClassMap iterator", (_, _) => {
            match entries.next() {
              Some((name, enabled)) => [@lua.Value::str(name), Boolean(enabled)]
              None => [Nil]
            }
          })
          [next, Nil, Nil]
        }),
      )
    }
    value
  }
  let way : @lua.UserType[@profile_api.ExtractionWay] = @lua.UserType::new(
    state, "ResultWay",
  )
  way.constructors([
    @lua.Overload::new([], (_, _) => @profile_api.ExtractionWay::new()),
  ])
  way.property("forward_speed", x => x.forward_speed, setter=(x, v) => {
    x.forward_speed = v
  })
  way.property("backward_speed", x => x.backward_speed, setter=(x, v) => {
    x.backward_speed = v
  })
  way.property("forward_rate", x => x.forward_rate, setter=(x, v) => {
    x.forward_rate = v
  })
  way.property("backward_rate", x => x.backward_rate, setter=(x, v) => {
    x.backward_rate = v
  })
  way.property("duration", x => x.duration, setter=(x, v) => x.duration = v)
  way.property("weight", x => x.weight, setter=(x, v) => x.weight = v)
  way.property("name", x => Some(x.get_name()), setter=(x, v) => x.set_name(v))
  way.property("ref", x => Some(x.get_forward_ref()), setter=(x, v) => {
    x.set_forward_ref(v)
    x.set_backward_ref(v)
  })
  way.property("forward_ref", x => Some(x.get_forward_ref()), setter=(x, v) => {
    x.set_forward_ref(v)
  })
  way.property("backward_ref", x => Some(x.get_backward_ref()), setter=(x, v) => {
    x.set_backward_ref(v)
  })
  way.property("pronunciation", x => Some(x.get_pronunciation()), setter=(x, v) => {
    x.set_pronunciation(v)
  })
  way.property("destinations", x => Some(x.get_destinations()), setter=(x, v) => {
    x.set_destinations(v)
  })
  way.property("exits", x => Some(x.get_exits()), setter=(x, v) => {
    x.set_exits(v)
  })
  way.property("turn_lanes_forward", x => Some(x.get_turn_lanes_forward()), setter=(
    x,
    v,
  ) => x.set_turn_lanes_forward(v))
  way.property("turn_lanes_backward", x => Some(x.get_turn_lanes_backward()), setter=(
    x,
    v,
  ) => x.set_turn_lanes_backward(v))
  way.property_raw(
    "road_classification",
    x => road.wrap(x.road_classification),
    (x, v) => {
      let value = road.unwrap(v)
      x.road_classification = @model.RoadClassification::with_values(
        value.is_motorway_class(),
        value.is_link_class(),
        value.is_low_priority_road_class(),
        value.get_class(),
        value.get_number_of_lanes(),
      )
    },
  )
  way.property_raw("forward_classes", x => wrap_classes(x.forward_classes), (
    x,
    v,
  ) => x.forward_classes = read_classes(classes, v))
  way.property_raw("backward_classes", x => wrap_classes(x.backward_classes), (
    x,
    v,
  ) => x.backward_classes = read_classes(classes, v))
  way.property("forward_mode", x => x.forward_travel_mode.to_int(), setter=(
    x,
    v,
  ) => x.forward_travel_mode = v.to_byte() & 15)
  way.property("backward_mode", x => x.backward_travel_mode.to_int(), setter=(
    x,
    v,
  ) => x.backward_travel_mode = v.to_byte() & 15)
  way.property("roundabout", x => x.roundabout, setter=(x, v) => {
    x.roundabout = v
  })
  way.property("circular", x => x.circular, setter=(x, v) => x.circular = v)
  way.property("is_startpoint", x => x.is_startpoint, setter=(x, v) => {
    x.is_startpoint = v
  })
  way.property("forward_restricted", x => x.forward_restricted, setter=(x, v) => {
    x.forward_restricted = v
  })
  way.property("backward_restricted", x => x.backward_restricted, setter=(x, v) => {
    x.backward_restricted = v
  })
  way.property("is_left_hand_driving", x => x.is_left_hand_driving, setter=(
    x,
    v,
  ) => x.is_left_hand_driving = v)
  way.property(
    "highway_turn_classification",
    x => x.highway_turn_classification.to_int(),
    setter=(x, v) => x.highway_turn_classification = v.to_byte(),
  )
  way.property(
    "access_turn_classification",
    x => x.access_turn_classification.to_int(),
    setter=(x, v) => x.access_turn_classification = v.to_byte(),
  )
  way
}

///|
fn read_classes(
  binding : @lua.UserType[Map[String, Bool]],
  value : @lua.Value,
) -> Map[String, Bool] raise @lua.LuaError {
  if value.as_table() is Some(table) {
    let items = Map([])
    for (key, value) in @lua.table_entries(table) {
      let name : String = @lua.FromLua::from_lua(key)
      let flag : Bool = @lua.FromLua::from_lua(value)
      items.set(name, flag)
    }
    items
  } else {
    binding.unwrap(value).copy()
  }
}

///|
fn bind_road_classification(
  state : @lua.State,
) -> @lua.UserType[@model.RoadClassification] {
  let road : @lua.UserType[@model.RoadClassification] = @lua.UserType::new(
    state, "RoadClassification",
  )
  road.property("motorway_class", x => x.is_motorway_class(), setter=(x, v) => {
    x.set_motorway_flag(v)
  })
  road.property("link_class", x => x.is_link_class(), setter=(x, v) => {
    x.set_link_class(v)
  })
  road.property("may_be_ignored", x => x.is_low_priority_road_class(), setter=(
    x,
    v,
  ) => x.set_low_priority_flag(v))
  road.property("road_priority_class", x => x.get_class().to_int(), setter=(
    x,
    v,
  ) => x.set_class(v.to_byte()))
  road.property("num_lanes", x => x.get_number_of_lanes().to_int(), setter=(
    x,
    v,
  ) => x.set_number_of_lanes(v.to_byte()))
  road.constructors([
    @lua.Overload::new([], (_, _) => @model.RoadClassification::new()),
  ])
  road
}

///|
fn bind_result_node(
  state : @lua.State,
  properties : @model.ProfileProperties,
  obstacles : @osm_ext.ObstacleMap,
) -> @lua.UserType[@profile_api.ExtractionNode] {
  let node : @lua.UserType[@profile_api.ExtractionNode] = @lua.UserType::new(
    state, "ResultNode",
  )
  node.property_raw("traffic_lights", _ => @lua.Value::nil(), (x, value) => {
    let direction = match value {
      Boolean(true) => Some(@osm_ext.Direction::Both)
      Integer(number) => direction_from_number(number)
      _ => None
    }
    if (x.node, direction) is (Some(node), Some(direction)) {
      obstacles.emplace_osm(
        @base.to_alias(node.id.reinterpret_as_uint64()),
        @osm_ext.Obstacle::new(
          @osm_ext.Type::TrafficSignals,
          direction~,
          duration=Float::from_double(properties.get_traffic_signal_penalty()),
        ),
      )
    }
  })
  node.property_raw("barrier", _ => @lua.Value::nil(), (x, value) => {
    if x.node is Some(node) && value is Boolean(true) {
      obstacles.emplace_osm(
        @base.to_alias(node.id.reinterpret_as_uint64()),
        @osm_ext.Obstacle::new(@osm_ext.Type::Barrier, direction=Both),
      )
    }
  })
  node
}

///|
fn bind_coordinate(state : @lua.State) -> @lua.UserType[@geo.Coordinate] {
  let coordinate : @lua.UserType[@geo.Coordinate] = @lua.UserType::new(
    state, "Coordinate",
  )
  coordinate.read_only("lon", x => @geo.to_floating_longitude(x.lon).0)
  coordinate.read_only("lat", x => @geo.to_floating_latitude(x.lat).0)
  let target : @lua.UserType[@model.QueryNode] = @lua.UserType::new(
    state, "EdgeTarget",
  )
  target.method("lon", (x, _) => [Float(@geo.to_floating_longitude(x.lon).0)])
  target.method("lat", (x, _) => [Float(@geo.to_floating_latitude(x.lat).0)])
  let source : @lua.UserType[@model.InternalExtractorEdge] = @lua.UserType::new(
    state, "EdgeSource",
  )
  let edge_value : @lua.UserType[@model.ByEdgeOrByMeterValue] = @lua.UserType::new(
    state, "ByEdgeOrByMeterValue",
  )
  source.read_only("source_coordinate", x => {
    coordinate.wrap(x.source_coordinate)
  })
  source.read_only("weight", x => edge_value.wrap(x.weight_data))
  source.read_only("duration", x => edge_value.wrap(x.duration_data))
  coordinate
}

///|
fn bind_segment(
  state : @lua.State,
  coordinate : @lua.UserType[@geo.Coordinate],
  road : @lua.UserType[@model.RoadClassification],
) -> @lua.UserType[@profile_api.ExtractionSegment] {
  let flags : @lua.UserType[@model.NodeBasedEdgeClassification] = @lua.UserType::new(
    state, "NodeBasedEdgeClassification",
  )
  flags.read_only("forward", x => x.forward)
  flags.read_only("backward", x => x.backward)
  flags.read_only("is_split", x => x.is_split)
  flags.read_only("roundabout", x => x.roundabout)
  flags.read_only("circular", x => x.circular)
  flags.read_only("startpoint", x => x.startpoint)
  flags.read_only("restricted", x => x.restricted)
  flags.read_only("road_classification", x => {
    let value = x.road_classification
    road.wrap(
      @model.RoadClassification::with_values(
        value.is_motorway_class(),
        value.is_link_class(),
        value.is_low_priority_road_class(),
        value.get_class(),
        value.get_number_of_lanes(),
      ),
    )
  })
  flags.read_only("highway_turn_classification", x => {
    x.highway_turn_classification.to_int()
  })
  flags.read_only("access_turn_classification", x => {
    x.access_turn_classification.to_int()
  })
  let segment : @lua.UserType[@profile_api.ExtractionSegment] = @lua.UserType::new(
    state, "ExtractionSegment",
  )
  segment.read_only("source", x => coordinate.wrap(x.source))
  segment.read_only("target", x => coordinate.wrap(x.target))
  segment.read_only("distance", x => x.distance)
  segment.property("weight", x => x.weight, setter=(x, v) => x.weight = v)
  segment.property("duration", x => x.duration, setter=(x, v) => x.duration = v)
  segment.read_only("flags", x => flags.wrap(x.flags))
  segment
}
