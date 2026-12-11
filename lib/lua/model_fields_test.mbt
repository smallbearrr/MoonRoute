// MoonRoute infrastructure, no OSRM source.

///|
using @lua {
  type Value,
  type State,
  type Table,
  type Args,
  type UserType,
  type Parameter,
  type Overload,
  type LuaError,
  trait ToLua,
  trait FromLua,
}

///|
struct Fields {
  values : Map[String, Value]
}

///|
fn Fields::new(
  defaults : Array[(String, Value)],
  supplied~ : Value = Value::Nil,
) -> Fields raise LuaError {
  let values : Map[String, Value] = Map([])
  for (name, value) in defaults {
    values.set(name, value)
  }
  if supplied.as_table() is Some(table) {
    for (key, value) in table.entries_in_order() {
      let name : String = FromLua::from_lua(key)
      let value = match values.get(name) {
        Some(Integer(_)) => {
          let v : Int32 = FromLua::from_lua(value)
          ToLua::to_lua(v)
        }
        Some(Float(_)) => {
          let v : Double = FromLua::from_lua(value)
          ToLua::to_lua(v)
        }
        Some(Boolean(_)) => {
          let v : Bool = FromLua::from_lua(value)
          ToLua::to_lua(v)
        }
        _ => value
      }
      values.set(name, value)
    }
  }
  { values, }
}

///|
fn Fields::get(self : Fields, name : String) -> Value {
  self.values.get(name).unwrap_or(Value::Nil)
}

///|
fn Fields::put(self : Fields, name : String, value : Value) -> Unit {
  self.values.set(name, value)
}

///|
fn[T] bind_fields(
  binding : UserType[T],
  fields : (T) -> Fields,
  defaults : Array[(String, Value)],
  writable : Bool,
) -> Unit {
  for (name, initial) in defaults {
    if !writable {
      binding.read_only(name, obj => fields(obj).get(name))
    } else {
      match initial {
        Integer(_) =>
          binding.property(
            name,
            obj => {
              let n : Int32 = FromLua::from_lua(fields(obj).get(name))
              n
            },
            setter=(obj, n) => fields(obj).put(name, ToLua::to_lua(n)),
          )
        Float(_) =>
          binding.property(
            name,
            obj => {
              let n : Double = FromLua::from_lua(fields(obj).get(name))
              n
            },
            setter=(obj, n) => fields(obj).put(name, ToLua::to_lua(n)),
          )
        Boolean(_) =>
          binding.property(
            name,
            obj => {
              let n : Bool = FromLua::from_lua(fields(obj).get(name))
              n
            },
            setter=(obj, n) => fields(obj).put(name, ToLua::to_lua(n)),
          )
        String(_) =>
          binding.property_raw(name, obj => fields(obj).get(name), (obj, v) => {
            let s : String? = FromLua::from_lua(v)
            fields(obj).put(name, Value::str(s.unwrap_or("")))
          })
        _ =>
          binding.property_raw(name, obj => fields(obj).get(name), (obj, v) => {
            fields(obj).put(name, v)
          })
      }
    }
  }
}

///|
fn defaults(names : String, value : Value) -> Array[(String, Value)] {
  names.split(" ").map(fn(name) { (name.to_owned(), value) }).collect()
}

///|
fn enum_names(
  state : State,
  name : String,
  names : String,
  start : Int32,
) -> Unit {
  let entries = []
  for i, key in names.split(" ").collect() {
    entries.push((key.to_owned(), start + i))
  }
  state.register_enum(name, entries)
}

///|
fn register_enums(state : State) -> Unit {
  state.register_enum("mode", [
    ("inaccessible", 0),
    ("driving", 1),
    ("cycling", 2),
    ("walking", 3),
    ("ferry", 4),
    ("train", 5),
    ("pushing_bike", 6),
    ("steps_up", 8),
    ("steps_down", 9),
    ("river_up", 10),
    ("river_down", 11),
    ("route", 12),
  ])
  state.register_enum("road_priority_class", [
    ("motorway", 0),
    ("motorway_link", 1),
    ("trunk", 2),
    ("trunk_link", 3),
    ("primary", 4),
    ("primary_link", 5),
    ("secondary", 6),
    ("secondary_link", 7),
    ("tertiary", 8),
    ("tertiary_link", 9),
    ("main_residential", 10),
    ("side_residential", 11),
    ("alley", 12),
    ("parking", 13),
    ("link_road", 14),
    ("unclassified", 15),
    ("bike_path", 16),
    ("foot_path", 18),
    ("connectivity", 31),
  ])
  state.register_enum("traffic_lights", [
    ("none", 0),
    ("direction_all", 3),
    ("direction_forward", 1),
    ("direction_reverse", 2),
  ])
  state.register_enum("obstacle_type", [
    ("none", 0),
    ("barrier", 1),
    ("traffic_signals", 2),
    ("stop", 4),
    ("stop_minor", 512),
    ("give_way", 8),
    ("crossing", 16),
    ("traffic_calming", 32),
    ("mini_roundabout", 64),
    ("turning_loop", 128),
    ("turning_circle", 256),
    ("gate", 1024),
  ])
  enum_names(state, "obstacle_direction", "none forward backward both", 0)
  enum_names(state, "item_type", "node way relation", 1)
  state.register_enum("turn_type", [
    ("invalid", 0),
    ("new_name", 1),
    ("continue", 2),
    ("turn", 3),
    ("merge", 4),
    ("on_ramp", 5),
    ("off_ramp", 6),
    ("fork", 7),
    ("end_of_road", 8),
    ("notification", 9),
    ("enter_roundabout", 10),
    ("enter_and_exit_roundabout", 11),
    ("enter_rotary", 12),
    ("enter_and_exit_rotary", 13),
    ("enter_roundabout_intersection", 14),
    ("enter_and_exit_roundabout_intersection", 15),
    ("use_lane", 18),
    ("no_turn", 17),
    ("suppressed", 18),
    ("enter_roundabout_at_exit", 19),
    ("exit_roundabout", 20),
    ("enter_rotary_at_exit", 21),
    ("exit_rotary", 22),
    ("enter_roundabout_intersection_at_exit", 23),
    ("exit_roundabout_intersection", 24),
    ("stay_on_roundabout", 25),
    ("sliproad", 26),
  ])
  enum_names(
    state, "direction_modifier", "u_turn sharp_right right slight_right straight slight_left left sharp_left",
    0,
  )
  state.register_enum("constants", [
    ("precision", 1000000),
    ("max_turn_weight", 32767),
  ])
}

///|
fn duration_seconds(s : String) -> Int32? {
  let parts = s.split(":").collect()
  if parts.length() > 3 {
    return None
  }
  let mut seconds = 0
  for part in parts {
    if part.length() == 0 {
      return None
    }
    let mut number = 0
    for ch in part {
      if ch < '0' || ch > '9' {
        return None
      }
      number = number * 10 + ch.to_int() - '0'.to_int()
    }
    seconds = seconds * 60 + number
  }
  Some(seconds)
}

///|
fn true_tag(s : String) -> Bool {
  s == "yes" || s == "true" || s == "1"
}

///|
fn false_tag(s : String) -> Bool {
  s == "no" || s == "false" || s == "0"
}

///|
fn register_functions(state : State) -> Unit {
  state.register_function("durationIsValid", args => {
    [Value::bool(duration_seconds(args.string(1)) is Some(_))]
  })
  state.register_function("parseDuration", args => {
    [ToLua::to_lua(duration_seconds(args.string(1)).unwrap_or(0))]
  })
  for name in ["trimLaneString", "applyAccessTokens", "canonicalizeStringList"] {
    state.register_function(name, args => [Value::str(args.string(1))])
  }
  state.register_function("is_true", args => {
    [Value::bool(true_tag(args.string(1)))]
  })
  state.register_function("is_false", args => {
    [Value::bool(false_tag(args.string(1)))]
  })
}

///|
struct ClassMap {
  fields : Map[String, Bool]
}

///|
struct RoadClassification {
  fields : Fields
}

///|
struct ResultWay {
  fields : Fields
  road : RoadClassification
  forward : ClassMap
  backward : ClassMap
}

///|
struct ResultNode {
  mut lights : Int32
  mut barrier : Bool
}

///|
fn way_defaults() -> Array[(String, Value)] {
  [
    ..defaults(
      "forward_speed backward_speed forward_rate backward_rate duration weight",
      Value::float(-1.0),
    ),
    ..defaults(
      "name forward_ref backward_ref pronunciation destinations exits turn_lanes_forward turn_lanes_backward",
      Value::str(""),
    ),
    ..defaults(
      "forward_mode backward_mode highway_turn_classification access_turn_classification",
      Value::int(0L),
    ),
    ..defaults(
      "roundabout circular forward_restricted backward_restricted is_left_hand_driving",
      Value::bool(false),
    ),
    ("is_startpoint", Value::bool(true)),
  ]
}

///|
fn road_defaults() -> Array[(String, Value)] {
  [
    ..defaults("motorway_class link_class may_be_ignored", Value::bool(false)),
    ("road_priority_class", Value::int(31L)),
    ("num_lanes", Value::int(0L)),
  ]
}

///|
fn bind_results(state : State) -> (UserType[ResultWay], UserType[ResultNode]) {
  let mapping : UserType[ClassMap] = UserType::new(state, "ClassMap")
  mapping.string_map((obj, key) => obj.fields.get(key), (obj, key, value) => {
    let flag : Bool = FromLua::from_lua_property(value)
    obj.fields.set(key, flag)
  })
  let road : UserType[RoadClassification] = UserType::new(
    state, "RoadClassification",
  )
  bind_fields(road, obj => obj.fields, road_defaults(), true)
  let way : UserType[ResultWay] = UserType::new(state, "ResultWay")
  bind_fields(way, obj => obj.fields, way_defaults(), true)
  way.property_raw("ref", obj => obj.fields.get("forward_ref"), (obj, v) => {
    let s : String? = FromLua::from_lua(v)
    let value = Value::str(s.unwrap_or(""))
    obj.fields.put("forward_ref", value)
    obj.fields.put("backward_ref", value)
  })
  way.read_only("road_classification", obj => road.wrap(obj.road))
  way.read_only("forward_classes", obj => mapping.wrap(obj.forward))
  way.read_only("backward_classes", obj => mapping.wrap(obj.backward))
  state.register_function("new_result_way", _ => {
    [
      way.wrap({
        fields: Fields::new(way_defaults()),
        road: { fields: Fields::new(road_defaults()), },
        forward: { fields: {}, },
        backward: { fields: {}, },
      }),
    ]
  })
  let node : UserType[ResultNode] = UserType::new(state, "ResultNode")
  node.property_raw("traffic_lights", obj => obj.lights, (obj, value) => {
    obj.lights = match value {
      Boolean(true) => 3
      Boolean(false) | Nil => 0
      _ => FromLua::from_lua(value)
    }
  })
  node.property("barrier", obj => obj.barrier, setter=(obj, flag) => {
    obj.barrier = flag
  })
  state.register_function("new_result_node", _ => {
    [node.wrap({ lights: 0, barrier: false, })]
  })
  (way, node)
}
