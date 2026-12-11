// MoonRoute infrastructure, no OSRM source.

///|
struct ExtractionTurnLeg {
  fields : Fields
}

///|
struct TurnLegList {
  entries : Array[ExtractionTurnLeg]
}

///|
struct ExtractionTurn {
  fields : Fields
  source : ExtractionTurnLeg
  target : ExtractionTurnLeg
  right : TurnLegList
  left : TurnLegList
}

///|
struct ExtractionSegment {
  fields : Fields
  source : Coordinate
  target : Coordinate
  flags : Fields
}

///|
struct RasterDatum {
  datum : Int32
}

///|
struct RasterContainer {}

///|
struct ProfileProperties {
  fields : Fields
}

///|
struct AreaManager {}

///|
struct StringVector {
  entries : Array[String]
}

///|
fn turn_defaults() -> Array[(String, Value)] {
  [
    ("angle", Value::float(90.0)),
    ("number_of_roads", Value::int(3L)),
    ..defaults(
      "is_u_turn has_traffic_light is_left_hand_driving source_restricted source_is_motorway source_is_link source_is_roundabout target_restricted target_is_motorway target_is_link target_is_roundabout",
      Value::bool(false),
    ),
    ..defaults("source_mode target_mode from via to", Value::int(1L)),
    ..defaults(
      "source_number_of_lanes target_number_of_lanes source_highway_turn_classification source_access_turn_classification target_highway_turn_classification target_access_turn_classification source_priority_class target_priority_class turn_type direction_modifier",
      Value::int(0L),
    ),
    ..defaults("source_speed target_speed", Value::int(36L)),
  ]
}

///|
fn leg_defaults() -> Array[(String, Value)] {
  [
    ..defaults(
      "is_restricted is_motorway is_link is_incoming",
      Value::bool(false),
    ),
    ("is_outgoing", Value::bool(true)),
    ..defaults(
      "number_of_lanes highway_turn_classification access_turn_classification priority_class",
      Value::int(0L),
    ),
    ("speed", Value::int(36L)),
    ("distance", Value::float(30.0)),
  ]
}

///|
fn leg_list(value : Value) -> TurnLegList raise LuaError {
  let values : Array[Value]? = FromLua::from_lua(value)
  {
    entries: values
    .unwrap_or([])
    .map(v => { fields: Fields::new(leg_defaults(), supplied=v), }),
  }
}

///|
fn make_turn(value : Value) -> ExtractionTurn raise LuaError {
  let fields = Fields::new(
    [..turn_defaults(), ..defaults("duration weight", Value::float(0.0))],
    supplied=value,
  )
  {
    fields,
    source: {
      fields: Fields::new(leg_defaults(), supplied=fields.get("source_road")),
    },
    target: {
      fields: Fields::new(leg_defaults(), supplied=fields.get("target_road")),
    },
    right: leg_list(fields.get("roads_on_the_right")),
    left: leg_list(fields.get("roads_on_the_left")),
  }
}

///|
fn bind_turn_segment(
  state : State,
) -> (UserType[ExtractionTurn], UserType[ExtractionSegment]) {
  let leg : UserType[ExtractionTurnLeg] = UserType::new(
    state, "ExtractionTurnLeg",
  )
  bind_fields(leg, obj => obj.fields, leg_defaults(), false)
  let legs : UserType[TurnLegList] = UserType::new(state, "TurnLegList")
  legs.sequence(obj => obj.entries.length(), (obj, i) => {
    leg.wrap(obj.entries[i])
  })
  let turn : UserType[ExtractionTurn] = UserType::new(state, "ExtractionTurn")
  bind_fields(turn, obj => obj.fields, turn_defaults(), false)
  bind_fields(
    turn,
    obj => obj.fields,
    defaults("duration weight", Value::float(0.0)),
    true,
  )
  turn.read_only("source_road", obj => leg.wrap(obj.source))
  turn.read_only("target_road", obj => leg.wrap(obj.target))
  turn.read_only("roads_on_the_right", obj => legs.wrap(obj.right))
  turn.read_only("roads_on_the_left", obj => legs.wrap(obj.left))
  state.register_function("new_turn", args => {
    [turn.wrap(make_turn(args.value(1)))]
  })
  let coordinate : UserType[Coordinate] = UserType::new(state, "Coordinate")
  coordinate.read_only("lon", obj => obj.lon)
  coordinate.read_only("lat", obj => obj.lat)
  let flags : UserType[Fields] = UserType::new(state, "SegmentFlags")
  let flag_defaults = [
    ("forward", Value::bool(true)),
    ("backward", Value::bool(false)),
  ]
  bind_fields(flags, obj => obj, flag_defaults, false)
  let segment : UserType[ExtractionSegment] = UserType::new(
    state, "ExtractionSegment",
  )
  bind_fields(
    segment,
    obj => obj.fields,
    [("distance", Value::float(100.0))],
    false,
  )
  bind_fields(
    segment,
    obj => obj.fields,
    defaults("weight duration", Value::float(10.0)),
    true,
  )
  segment.read_only("source", obj => coordinate.wrap(obj.source))
  segment.read_only("target", obj => coordinate.wrap(obj.target))
  segment.read_only("flags", obj => flags.wrap(obj.flags))
  state.register_function("new_segment", args => {
    let fields = Fields::new(
      [
        ("distance", Value::float(100.0)),
        ..defaults("weight duration", Value::float(10.0)),
      ],
      supplied=args.value(1),
    )
    [
      segment.wrap({
        fields,
        source: segment_coordinate(fields.get("source"), 0.0),
        target: segment_coordinate(fields.get("target"), 0.1),
        flags: Fields::new(flag_defaults, supplied=fields.get("flags")),
      }),
    ]
  })
  (turn, segment)
}

///|
fn segment_coordinate(
  value : Value,
  fallback : Double,
) -> Coordinate raise LuaError {
  let fields = Fields::new(
    defaults("lon lat", Value::float(fallback)),
    supplied=value,
  )
  {
    lon: FromLua::from_lua(fields.get("lon")),
    lat: FromLua::from_lua(fields.get("lat")),
  }
}

///|
fn bind_misc(state : State) -> Unit raise LuaError {
  let datum : UserType[RasterDatum] = UserType::new(state, "RasterDatum")
  datum.read_only("datum", obj => obj.datum)
  datum.static_fn("invalid_data", _ => [Value::int(-9999L)])
  let raster : UserType[RasterContainer] = UserType::new(
    state, "RasterContainer",
  )
  raster.method("load", (_, args) => {
    ignore(args.string(1))
    for i in 2..<=5 {
      ignore(args.number(i))
    }
    ignore(args.int(6))
    ignore(args.int(7))
    [Value::int(1L)]
  })
  for action in ["query", "interpolate"] {
    raster.method(action, (_, args) => {
      ignore(args.int(1))
      ignore(args.number(3))
      [datum.wrap({ datum: (args.number(2) * 100.0).to_int(), })]
    })
  }
  let raster_value = raster.wrap(RasterContainer::{ })
  state.set_global_value("raster", raster_value)
  state.set_global_value("sources", raster_value)
  let props : UserType[ProfileProperties] = UserType::new(
    state, "ProfileProperties",
  )
  let props_defaults = [
    ..defaults(
      "use_turn_restrictions continue_straight_at_waypoint force_split_edges process_call_tagless_node left_hand_driving",
      Value::bool(false),
    ),
    ..defaults(
      "max_speed_for_map_matching u_turn_penalty traffic_signal_penalty",
      Value::float(0.0),
    ),
    ("weight_precision", Value::int(1L)),
    ("weight_name", Value::str("duration")),
  ]
  bind_fields(props, obj => obj.fields, props_defaults, true)
  props.read_only("max_turn_weight", obj => {
    let n : Int32 = FromLua::from_lua(obj.fields.get("weight_precision"))
    32767.0 / @math.pow(10.0, n.to_double())
  })
  state.set_global_value(
    "properties",
    props.wrap({ fields: Fields::new(props_defaults), }),
  )
  let area : UserType[AreaManager] = UserType::new(state, "AreaManager")
  for action in ["init", "way", "relation"] {
    area.method(action, (_, _) => [])
  }
  state.set_global_value("area_manager", area.wrap(AreaManager::{ }))
  let vector : UserType[StringVector] = UserType::new(state, "vector")
  vector.sequence(obj => obj.entries.length(), (obj, i) => obj.entries[i])
  vector.method("Add", (obj, args) => {
    obj.entries.push(args.string(1))
    []
  })
  vector.constructors([Overload::new([], (_, _) => { entries: [], })])
}

///|
fn mock_state() -> State raise LuaError {
  let state = @lua.new_state()
  register_enums(state)
  register_functions(state)
  ignore(bind_results(state))
  let (_, node, _) = bind_objects(state)
  bind_obstacles(state, node)
  ignore(bind_turn_segment(state))
  bind_misc(state)
  state
}
