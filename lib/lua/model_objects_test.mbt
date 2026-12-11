// MoonRoute infrastructure, no OSRM source.

///|
struct OSMObject {
  id : Int32
  kind : Int32
  tags : Table
  locations : Table
}

///|
struct Way {
  object : OSMObject
}

///|
struct Node {
  object : OSMObject
}

///|
struct Relation {
  object : OSMObject
}

///|
struct StoredRelation {
  object : OSMObject
}

///|
struct RelationMember {
  ref_id : Int32
  kind : Int32
  role : String
}

///|
struct NodeRef {
  id : Int32
}

///|
struct Relations {
  entries : Array[StoredRelation]
}

///|
struct Coordinate {
  lon : Double
  lat : Double
}

///|
struct Location {
  lon : Double
  lat : Double
}

///|
fn OSMObject::tag(self : OSMObject, key : String) -> String? {
  match self.tags.get_str(key).as_string() {
    Some(s) if s != "" => Some(s)
    _ => None
  }
}

///|
fn OSMObject::make(kind : Int32, value : Value) -> OSMObject raise LuaError {
  guard value.as_table() is Some(tags) else {
    raise LuaError(Value::str("tags table expected"), "")
  }
  let id : Int32? = FromLua::from_lua(tags.get_str("_id"))
  {
    id: id.unwrap_or(1),
    kind,
    tags,
    locations: tags.get_str("_location").as_table().unwrap_or(Table::new()),
  }
}

///|
fn bind_objects(
  state : State,
) -> (UserType[Way], UserType[Node], UserType[Relation]) raise LuaError {
  let location : UserType[Location] = UserType::new(state, "Location")
  location.method("lon", (obj, _) => [Value::float(obj.lon)])
  location.method("lat", (obj, _) => [Value::float(obj.lat)])
  location.method("valid", (_, _) => [Value::bool(true)])
  let object : UserType[OSMObject] = UserType::new(state, "OSMObject")
  object.method("id", (obj, _) => [ToLua::to_lua(obj.id)])
  object.method("type", (obj, _) => [ToLua::to_lua(obj.kind)])
  object.method("version", (_, _) => [Value::int(1L)])
  object.overload("get_value_by_key", [
    Overload::new([Parameter::string()], (obj, args) => {
      [ToLua::to_lua(obj.tag(args.string(1)))]
    }),
    Overload::new([Parameter::string(), Parameter::string()], (obj, args) => {
      let value = obj.tags
        .get_str(args.string(1))
        .as_string()
        .unwrap_or(args.string(2))
      [ToLua::to_lua(if value == "" { None } else { Some(value) })]
    }),
  ])
  object.method("has_key", (obj, args) => {
    [Value::bool(obj.tag(args.string(1)) is Some(_))]
  })
  object.method("has_tag", (obj, args) => {
    [
      Value::bool(
        obj.tags.get_str(args.string(1)).as_string() == Some(args.string(2)),
      ),
    ]
  })
  object.method("has_true_tag", (obj, args) => {
    [Value::bool(true_tag(obj.tag(args.string(1)).unwrap_or("")))]
  })
  object.method("has_false_tag", (obj, args) => {
    [Value::bool(false_tag(obj.tag(args.string(1)).unwrap_or("")))]
  })
  let ndref : UserType[NodeRef] = UserType::new(state, "NodeRef")
  ndref.method("id", (obj, _) => [ToLua::to_lua(obj.id)])
  ndref.method("location", (_, _) => [location.wrap({ lon: 0.1, lat: 0.2, })])
  let way : UserType[Way] = UserType::new(state, "Way")
  way.base(object, obj => obj.object)
  way.method("size", (_, _) => [Value::int(2L)])
  way.method("is_closed", (_, _) => [Value::bool(false)])
  way.method("get_nodes", (_, _) => {
    [ToLua::to_lua([ndref.wrap({ id: 1, }), ndref.wrap({ id: 2, })])]
  })
  way.method("get_location_tag", (obj, args) => {
    if obj.object.locations.get_str("_invalid") is Boolean(true) {
      raise LuaError(Value::str("invalid location"), "")
    }
    [obj.object.locations.get_str(args.string(1))]
  })
  way.method("is_left_hand_traffic", (obj, _) => {
    [obj.object.locations.get_str("left_hand")]
  })
  let node : UserType[Node] = UserType::new(state, "Node")
  node.base(object, obj => obj.object)
  node.method("get_location_tag", (obj, args) => {
    [obj.object.locations.get_str(args.string(1))]
  })
  node.method("location", (_, _) => [location.wrap({ lon: 0.1, lat: 0.2, })])
  let relation : UserType[Relation] = UserType::new(state, "Relation")
  relation.base(object, obj => obj.object)
  let stored : UserType[StoredRelation] = UserType::new(
    state, "ExtractionRelation",
  )
  stored.base(object, obj => obj.object)
  let relation_member : UserType[RelationMember] = UserType::new(
    state, "RelationMember",
  )
  relation_member.read_only("ref", obj => obj.ref_id)
  relation_member.read_only("type", obj => obj.kind)
  relation_member.read_only("role", obj => obj.role)
  relation.method("get_role", (_, args) => {
    ignore(object.unwrap(args.value(1)))
    [Value::str("north")]
  })
  relation.method("get_members", (_, _) => {
    [
      ToLua::to_lua([
        relation_member.wrap({ ref_id: 1, kind: 2, role: "north", }),
      ]),
    ]
  })
  stored.method("get_role", (_, args) => {
    ignore(object.unwrap(args.value(1)))
    [Value::str("north")]
  })
  stored.method("get_members", (_, _) => {
    [
      ToLua::to_lua([
        relation_member.wrap({ ref_id: 1, kind: 2, role: "north", }),
      ]),
    ]
  })
  let relations : UserType[Relations] = UserType::new(
    state, "ExtractionRelationContainer",
  )
  relations.overload("get_relations", [
    Overload::new([stored.parameter()], (_, _) => {
      [ToLua::to_lua(([] : Array[Int32]))]
    }),
    Overload::new([object.parameter()], (obj, _) => {
      [ToLua::to_lua(obj.entries.map(fn(r) { r.object.id }))]
    }),
  ])
  relations.method("relation", (obj, args) => {
    for r in obj.entries {
      if r.object.id == args.int(1) {
        return [stored.wrap(r)]
      }
    }
    [Value::Nil]
  })
  state.register_function("new_way", args => {
    [way.wrap({ object: OSMObject::make(2, args.value(1)), })]
  })
  state.register_function("new_node", args => {
    [node.wrap({ object: OSMObject::make(1, args.value(1)), })]
  })
  state.register_function("new_relation", args => {
    [relation.wrap({ object: OSMObject::make(3, args.value(1)), })]
  })
  state.register_function("new_relations", args => {
    let entries : Array[StoredRelation] = if args.opt_bool(1).unwrap_or(false) {
      let tags = Table::new()
      tags.set_str("_id", Value::int(7L))
      tags.set_str("type", Value::str("route"))
      tags.set_str("route", Value::str("road"))
      [{ object: OSMObject::make(3, Value::Table(tags)), }]
    } else {
      []
    }
    [relations.wrap({ entries, })]
  })
  (way, node, relation)
}

///|
struct Obstacle {
  kind : Int32
  direction : Int32
  duration : Double
  weight : Double
}

///|
struct ObstacleMap {
  entries : Map[Int32, Array[Obstacle]]
}

///|
struct ObstacleList {
  entries : Array[Obstacle]
}

///|
fn obstacle_matches(
  obj : ObstacleMap,
  args : Args,
) -> Array[Obstacle] raise LuaError {
  let id = args.int(if args.count() == 1 { 1 } else { 2 })
  let kind = if args.count() == 3 { args.int(3) } else { 65535 }
  obj.entries.get(id).unwrap_or([]).filter(fn(obs) { (obs.kind & kind) != 0 })
}

///|
fn bind_obstacles(state : State, node : UserType[Node]) -> Unit {
  let obstacle : UserType[Obstacle] = UserType::new(state, "Obstacle")
  obstacle.read_only("type", obj => obj.kind)
  obstacle.read_only("direction", obj => obj.direction)
  obstacle.read_only("duration", obj => obj.duration)
  obstacle.read_only("weight", obj => obj.weight)
  let make = fn(_ : Unit, args : Args) raise LuaError {
    {
      kind: args.int(1),
      direction: args.opt_int(2).unwrap_or(0),
      duration: args.opt_number(3).unwrap_or(0.0),
      weight: args.opt_number(4).unwrap_or(0.0),
    }
  }
  let integer = Parameter::int()
  obstacle.constructors([
    Overload::new([integer], make),
    Overload::new([integer, integer], make),
    Overload::new(
      [integer, integer, Parameter::number(), Parameter::number()],
      make,
    ),
  ])
  let list : UserType[ObstacleList] = UserType::new(state, "ObstacleList")
  list.sequence(obj => obj.entries.length(), (obj, i) => {
    let obs = obj.entries[i]
    obstacle.wrap({
      kind: obs.kind,
      direction: obs.direction,
      duration: obs.duration,
      weight: obs.weight,
    })
  })
  let map : UserType[ObstacleMap] = UserType::new(state, "ObstacleMap")
  map.method("add", (obj, args) => {
    let id = node.unwrap(args.value(1)).object.id
    let obs = obstacle.unwrap(args.value(2))
    let entries = obj.entries.get(id).unwrap_or([])
    entries.push(obs)
    obj.entries.set(id, entries)
    []
  })
  let signatures = [[integer], [integer, integer], [integer, integer, integer]]
  map.overload(
    "get",
    signatures.map(fn(signature) {
      Overload::new(signature, (obj, args) => {
        [list.wrap({ entries: obstacle_matches(obj, args), })]
      })
    }),
  )
  map.overload(
    "any",
    signatures.map(fn(signature) {
      Overload::new(signature, (obj, args) => {
        [Value::bool(!obstacle_matches(obj, args).is_empty())]
      })
    }),
  )
  state.set_global_value("obstacle_map", map.wrap({ entries: {}, }))
}
