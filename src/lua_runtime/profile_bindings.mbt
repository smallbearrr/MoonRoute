// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/scripting_environment_lua.cpp

///|
fn bind_helpers(state : @lua.State) -> Unit {
  state.register_function("durationIsValid", args => {
    [Boolean(@profile_api.durationIsValid(args.string(1)))]
  })
  state.register_function("parseDuration", args => {
    [Integer(@profile_api.parseDuration(args.string(1)).to_int64())]
  })
  state.register_function("trimLaneString", args => {
    [
      @lua.Value::str(
        @profile_api.trimLaneString(args.string(1), args.int(2), args.int(3)),
      ),
    ]
  })
  state.register_function("applyAccessTokens", args => {
    [
      @lua.Value::str(
        @profile_api.applyAccessTokens(args.string(1), args.string(2)),
      ),
    ]
  })
  state.register_function("canonicalizeStringList", args => {
    [
      @lua.Value::str(
        @profile_api.canonicalizeStringList(args.string(1), args.string(2)),
      ),
    ]
  })
  state.register_function("is_true", args => {
    [Boolean(@profile_api.is_true_value(args.opt_string(1)))]
  })
  state.register_function("is_false", args => {
    [Boolean(@profile_api.is_false_value(args.opt_string(1)))]
  })
}

///|
fn bind_enums(state : @lua.State) -> Unit {
  state.register_enum("mode", [
    ("inaccessible", @model.TRAVEL_MODE_INACCESSIBLE.to_int()),
    ("driving", @model.TRAVEL_MODE_DRIVING.to_int()),
    ("cycling", @model.TRAVEL_MODE_CYCLING.to_int()),
    ("walking", @model.TRAVEL_MODE_WALKING.to_int()),
    ("ferry", @model.TRAVEL_MODE_FERRY.to_int()),
    ("train", @model.TRAVEL_MODE_TRAIN.to_int()),
    ("pushing_bike", @model.TRAVEL_MODE_PUSHING_BIKE.to_int()),
    ("steps_up", @model.TRAVEL_MODE_STEPS_UP.to_int()),
    ("steps_down", @model.TRAVEL_MODE_STEPS_DOWN.to_int()),
    ("river_up", @model.TRAVEL_MODE_RIVER_UP.to_int()),
    ("river_down", @model.TRAVEL_MODE_RIVER_DOWN.to_int()),
    ("route", @model.TRAVEL_MODE_ROUTE.to_int()),
  ])
  state.register_enum("road_priority_class", [
    ("motorway", @model.MOTORWAY.to_int()),
    ("motorway_link", @model.MOTORWAY_LINK.to_int()),
    ("trunk", @model.TRUNK.to_int()),
    ("trunk_link", @model.TRUNK_LINK.to_int()),
    ("primary", @model.PRIMARY.to_int()),
    ("primary_link", @model.PRIMARY_LINK.to_int()),
    ("secondary", @model.SECONDARY.to_int()),
    ("secondary_link", @model.SECONDARY_LINK.to_int()),
    ("tertiary", @model.TERTIARY.to_int()),
    ("tertiary_link", @model.TERTIARY_LINK.to_int()),
    ("main_residential", @model.MAIN_RESIDENTIAL.to_int()),
    ("side_residential", @model.SIDE_RESIDENTIAL.to_int()),
    ("alley", @model.ALLEY.to_int()),
    ("parking", @model.PARKING.to_int()),
    ("link_road", @model.LINK_ROAD.to_int()),
    ("unclassified", @model.UNCLASSIFIED.to_int()),
    ("bike_path", @model.BIKE_PATH.to_int()),
    ("foot_path", @model.FOOT_PATH.to_int()),
    ("connectivity", @model.CONNECTIVITY.to_int()),
  ])
  state.register_enum("item_type", [
    ("node", item_type_number(Node)),
    ("way", item_type_number(Way)),
    ("relation", item_type_number(Relation)),
  ])
  state.register_enum("traffic_lights", [
    ("none", 0),
    ("direction_all", 3),
    ("direction_forward", 1),
    ("direction_reverse", 2),
  ])
  state.register_enum(
    "obstacle_type",
    @osm_ext.enum_type_initializer_list.map(entry => {
      let (key, kind) = entry
      (key, obstacle_type_number(kind))
    }),
  )
  state.register_enum(
    "obstacle_direction",
    @osm_ext.enum_direction_initializer_list.map(entry => {
      let (key, direction) = entry
      (key, direction_number(direction))
    }),
  )
}

///|
fn bind_constants(state : @lua.State, modern : Bool) -> Unit {
  let constants = @lua.Table::new()
  constants.set_str("precision", Float(@geo.COORDINATE_PRECISION))
  if modern {
    constants.set_str(
      "max_turn_weight",
      Integer(@base.maximal_turn_penalty.value().to_int().to_int64()),
    )
  }
  constants.freeze("constants")
  state.set_global("constants", Table(constants))
}

///|
fn bind_properties(
  state : @lua.State,
) -> @lua.UserType[@model.ProfileProperties] {
  let p : @lua.UserType[@model.ProfileProperties] = @lua.UserType::new(
    state, "ProfileProperties",
  )
  p.property("traffic_signal_penalty", x => x.get_traffic_signal_penalty(), setter=(
    x,
    v,
  ) => x.set_traffic_signal_penalty(v))
  p.property("u_turn_penalty", x => x.get_uturn_penalty(), setter=(x, v) => {
    x.set_uturn_penalty(v)
  })
  p.property(
    "max_speed_for_map_matching",
    x => x.get_max_speed_for_map_matching(),
    setter=(x, v) => x.set_max_speed_for_map_matching(v),
  )
  p.property("max_collapse_distance", x => x.get_max_collapse_distance(), setter=(
    x,
    v,
  ) => x.set_max_collapse_distance(v))
  p.property("weight_name", x => x.get_weight_name(), setter=(x, v) => {
    x.set_weight_name(v)
  })
  p.property(
    "continue_straight_at_waypoint",
    x => x.continue_straight_at_waypoint,
    setter=(x, v) => x.continue_straight_at_waypoint = v,
  )
  p.property("use_turn_restrictions", x => x.use_turn_restrictions, setter=(
    x,
    v,
  ) => x.use_turn_restrictions = v)
  p.property("left_hand_driving", x => x.left_hand_driving, setter=(x, v) => {
    x.left_hand_driving = v
  })
  p.property("weight_precision", x => x.weight_precision.to_int64(), setter=(
    x,
    v,
  ) => x.weight_precision = v.to_uint())
  p.property("area_walking_speed", x => x.area_walking_speed, setter=(x, v) => {
    x.area_walking_speed = v
  })
  p.property("area_emit_visibility_graph", x => x.area_emit_visibility_graph, setter=(
    x,
    v,
  ) => x.area_emit_visibility_graph = v)
  p.property("area_simplify_threshold", x => x.area_simplify_threshold, setter=(
    x,
    v,
  ) => x.area_simplify_threshold = v)
  p.read_only("max_turn_weight", x => x.get_max_turn_weight())
  p.property("force_split_edges", x => x.force_split_edges, setter=(x, v) => {
    x.force_split_edges = v
  })
  p.property("call_tagless_node_function", x => x.call_tagless_node_function, setter=(
    x,
    v,
  ) => x.call_tagless_node_function = v)
  p
}

///|
fn LuaScriptingContext::read_profile_properties(
  self : Self,
  table : @lua.Table,
) -> Unit raise @base.Exception {
  let p = self.properties
  let property = fn(name) raise @base.Exception {
    self.table_field(table, name)
  }
  if property("weight_name").as_string() is Some(v) {
    p.set_weight_name(v)
  }
  if property("traffic_signal_penalty").as_int() is Some(v) {
    p.set_traffic_signal_penalty(v.to_double())
  }
  if property("u_turn_penalty").as_int() is Some(v) {
    p.set_uturn_penalty(v.to_double())
  }
  if profile_number(property("max_speed_for_map_matching")) is Some(v) {
    p.set_max_speed_for_map_matching(v)
  }
  if profile_number(property("max_collapse_distance")) is Some(v) {
    p.set_max_collapse_distance(v)
  }
  if property("continue_straight_at_waypoint").as_bool() is Some(v) {
    p.continue_straight_at_waypoint = v
  }
  if property("use_turn_restrictions").as_bool() is Some(v) {
    p.use_turn_restrictions = v
  }
  if property("left_hand_driving").as_bool() is Some(v) {
    p.left_hand_driving = v
  }
  if property("weight_precision").as_int() is Some(v) {
    p.weight_precision = v.to_uint()
  }
  if property("force_split_edges").as_bool() is Some(v) {
    p.force_split_edges = v
  }
  if profile_number(property("area_walking_speed")) is Some(v) {
    p.area_walking_speed = v
  }
  if property("area_emit_visibility_graph").as_bool() is Some(v) {
    p.area_emit_visibility_graph = v
  }
  if profile_number(property("area_simplify_threshold")) is Some(v) {
    p.area_simplify_threshold = v
  }
}

///|
fn profile_number(value : @lua.Value) -> Double? {
  match value {
    Integer(value) => Some(value.to_double())
    Float(value) => Some(value)
    _ => None
  }
}

///|
priv struct LuaRasterDatum {
  mut datum : Int32
}

///|
fn bind_raster(
  state : @lua.State,
) -> @lua.UserType[@profile_api.RasterContainer] {
  let datum : @lua.UserType[LuaRasterDatum] = @lua.UserType::new(
    state, "RasterDatum",
  )
  datum.property("datum", x => x.datum, setter=(x, v) => x.datum = v)
  datum.static_fn("invalid_data", _ => {
    [@lua.ToLua::to_lua(@profile_api.RasterDatum::get_invalid())]
  })
  let raster : @lua.UserType[@profile_api.RasterContainer] = @lua.UserType::new(
    state, "raster",
  )
  raster.method("load", (x, args) => {
    let path = args.string(1)
    let xmin = args.number(2)
    let xmax = args.number(3)
    let ymin = args.number(4)
    let ymax = args.number(5)
    let nrows = args.int(6)
    let ncols = args.int(7)
    let id = x.load_raster_source(path, xmin, xmax, ymin, ymax, nrows, ncols) catch {
      error => raise host_error(error)
    }
    [@lua.ToLua::to_lua(id)]
  })
  raster.method("query", (x, args) => {
    let id = args.int64(1).to_uint()
    let lon = args.number(2)
    let lat = args.number(3)
    let value = x.get_raster_data_from_source(id, lon, lat) catch {
      error => raise host_error(error)
    }
    [datum.wrap({ datum: value.datum, })]
  })
  raster.method("interpolate", (x, args) => {
    let id = args.int64(1).to_uint()
    let lon = args.number(2)
    let lat = args.number(3)
    let value = x.get_raster_interpolate_from_source(id, lon, lat) catch {
      error => raise host_error(error)
    }
    [datum.wrap({ datum: value.datum, })]
  })
  raster
}
