// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/scripting_environment_lua.cpp

///|
priv struct LuaObjects {
  node : @lua.UserType[@osmium.Node]
  way : @lua.UserType[@osmium.Way]
  relation : @lua.UserType[@osmium.Relation]
  result_node : @lua.UserType[@profile_api.ExtractionNode]
  result_way : @lua.UserType[@profile_api.ExtractionWay]
  relations : @lua.UserType[@osm_ext.ExtractionRelationContainer]
  relation_ids : @lua.UserType[ArrayView[Int64]]
  vector : @lua.UserType[Array[String]]
  coordinate : @lua.UserType[@geo.Coordinate]
  segment : @lua.UserType[@profile_api.ExtractionSegment]
}

///|
fn item_type_number(item : @osmium.ItemType) -> Int32 {
  match item {
    Undefined => 0
    Node => 1
    Way => 2
    Relation => 3
    Area => 4
    Changeset => 5
  }
}

///|
fn driving_location(location : @osmium.Location) -> (Double, Double)? {
  if location.valid() {
    Some((location.lat_without_check(), location.lon_without_check()))
  } else {
    None
  }
}

///|
fn LuaScriptingContext::location_tag(
  self : Self,
  location : @osmium.Location,
  key : String,
) -> @lua.Value raise @lua.LuaError {
  if self.location_dependent_data.empty() {
    return Nil
  }
  guard location.valid() else {
    raise @lua.LuaError::LuaError(@lua.Value::str("invalid location"), "")
  }
  let point = @geometry.Point::{
    x: location.lon_without_check(),
    y: location.lat_without_check(),
  }
  if self.last_location_point != point {
    self.last_location_point = point
    self.last_location_indexes = self.location_dependent_data.get_property_indexes(
      point,
    )
  }
  match
    self.location_dependent_data.find_by_key(self.last_location_indexes, key) {
    Empty => Nil
    Number(value) => Float(value)
    String(value) => @lua.Value::str(value)
    Bool(value) => Boolean(value)
  }
}

///|
fn bind_object(state : @lua.State) -> @lua.UserType[&@osmium.OsmObject] {
  let object : @lua.UserType[&@osmium.OsmObject] = @lua.UserType::new(
    state, "OSMObject",
  )
  object.method0("id", obj => [Integer(obj.id())])
  object.method0("type", obj => {
    [@lua.ToLua::to_lua(item_type_number(obj.item_type()))]
  })
  object.method0("version", obj => [Integer(obj.version().to_int64())])
  object.method2_unobserved("get_value_by_key", (obj, key_value, default_value) => {
    let key : String = @lua.from_lua_argument("get_value_by_key", 1, key_value)
    let tag = obj.tags().get_value_by_key(key)
    let value = match tag {
      Some(_) => tag
      None => @lua.from_lua_argument("get_value_by_key", 2, default_value)
    }
    @lua.ToLua::to_lua(if value == Some("") { None } else { value })
  })
  object.method1("has_key", (obj, key_value) => {
    let key : String = @lua.from_lua_argument("has_key", 1, key_value)
    [Boolean(obj.tags().get_value_by_key(key) is Some(value) && value != "")]
  })
  object.method2("has_tag", (obj, key_value, tag_value) => {
    let key : String = @lua.from_lua_argument("has_tag", 1, key_value)
    let actual = obj.tags().get_value_by_key(key)
    let expected : String = @lua.from_lua_argument("has_tag", 2, tag_value)
    [Boolean(actual == Some(expected))]
  })
  object.method1("has_true_tag", (obj, key_value) => {
    let key : String = @lua.from_lua_argument("has_true_tag", 1, key_value)
    [Boolean(@profile_api.is_true_value(obj.tags().get_value_by_key(key)))]
  })
  object.method1("has_false_tag", (obj, key_value) => {
    let key : String = @lua.from_lua_argument("has_false_tag", 1, key_value)
    [Boolean(@profile_api.is_false_value(obj.tags().get_value_by_key(key)))]
  })
  object
}

///|
fn LuaScriptingContext::bind_objects(
  self : Self,
  obstacles : @osm_ext.ObstacleMap,
) -> LuaObjects raise @lua.LuaError {
  let state = self.state
  let object = bind_object(state)
  let location : @lua.UserType[@osmium.Location] = @lua.UserType::new(
    state, "Location",
  )
  location.method("lon", (x, _) => {
    let result = x.lon() catch { error => raise host_error(error) }
    [Float(result)]
  })
  location.method("lat", (x, _) => {
    let result = x.lat() catch { error => raise host_error(error) }
    [Float(result)]
  })
  location.method("valid", (x, _) => [Boolean(x.valid())])
  let node_ref : @lua.UserType[@osmium.NodeRef] = @lua.UserType::new(
    state, "NodeRef",
  )
  node_ref.method("id", (x, _) => [Integer(x.ref)])
  node_ref.method("location", (x, _) => [location.wrap(x.location)])

  let node : @lua.UserType[@osmium.Node] = @lua.UserType::new(state, "Node")
  node.base_unobserved(object, x => x)
  node.method("location", (x, _) => [location.wrap(x.location)])
  node.method("get_location_tag", (x, args) => {
    [self.location_tag(x.location, args.string(1))]
  })
  let way : @lua.UserType[@osmium.Way] = @lua.UserType::new(state, "Way")
  way.base_unobserved(object, x => x)
  way.method("size", (x, _) => [@lua.ToLua::to_lua(x.nodes.length())])
  way.method("is_closed", (x, _) => [Boolean(x.is_closed())])
  way.method("get_nodes", (x, _) => {
    [@lua.ToLua::to_lua(x.nodes.map(n => node_ref.wrap(n)))]
  })
  way.method("get_location_tag", (x, args) => {
    let coordinate = x.nodes
      .last()
      .map(n => n.location)
      .unwrap_or(@osmium.Location::undefined())
    [self.location_tag(coordinate, args.string(1))]
  })
  way.method("is_left_hand_traffic", (x, _) => {
    let nodes = x.nodes.map(n => {
      @extractor_main.WayNode::new(driving_location(n.location))
    })
    [
      @lua.ToLua::to_lua(
        self.driving_side_index.is_left_hand_traffic(
          @extractor_main.DrivingWay::new(nodes),
        ),
      ),
    ]
  })

  let relation_member : @lua.UserType[@osm_ext.RelationMember] = @lua.UserType::new(
    state, "RelationMember",
  )
  relation_member.method("ref", (x, _) => [Integer(x.ref())])
  relation_member.method("type", (x, _) => {
    [@lua.ToLua::to_lua(item_type_number(x.item_type()))]
  })
  relation_member.method("role", (x, _) => [@lua.Value::str(x.role())])
  let members : @lua.UserType[ArrayView[@osm_ext.RelationMember]] = @lua.UserType::new(
    state, "RelationMembers",
  )
  members.sequence(items => items.length(), (items, index) => {
    relation_member.wrap(items[index])
  })
  members.method("size", (items, _) => [@lua.ToLua::to_lua(items.length())])

  let relation : @lua.UserType[@osmium.Relation] = @lua.UserType::new(
    state, "Relation",
  )
  relation.base_unobserved(object, x => x)
  relation.method("get_role", (x, args) => {
    [
      @lua.ToLua::to_lua(
        @osm_ext.get_osmium_member_role(x, object.unwrap(args.value(1))),
      ),
    ]
  })
  relation.method("get_members", (x, _) => {
    let items = @osm_ext.get_osmium_relation_members(x)
    [members.wrap(items[:])]
  })

  let stored : @lua.UserType[@osm_ext.Relation] = @lua.UserType::new(
    state, "ExtractionRelation",
  )
  stored.base(object, x => x)
  stored.method("get_value_by_key", (x, args) => {
    let key = args.string(1)
    let value = match args.opt_string(2) {
      Some(default_value) =>
        Some(x.get_value_by_key_default(key, default_value))
      None => x.get_value_by_key(key)
    }
    [@lua.ToLua::to_lua(value)]
  })
  stored.method("get_role", (x, args) => {
    [
      @lua.ToLua::to_lua(
        x.get_member_role_for_object(object.unwrap(args.value(1))),
      ),
    ]
  })
  stored.method("get_members", (x, _) => [members.wrap(x.members())])
  let relation_ids : @lua.UserType[ArrayView[Int64]] = @lua.UserType::new(
    state, "RelationIds",
  )
  relation_ids.sequence(ids => ids.length(), (ids, index) => ids[index])
  relation_ids.method("size", (ids, _) => [@lua.ToLua::to_lua(ids.length())])
  let relations : @lua.UserType[@osm_ext.ExtractionRelationContainer] = @lua.UserType::new(
    state, "ExtractionRelationContainer",
  )
  relations.method("get_relations", (x, args) => {
    [relation_ids.wrap(x.get_relations_for(object.unwrap(args.value(1))))]
  })
  relations.method("relation", (x, args) => {
    let id = args.int64(1)
    let value = x.get_relation(id) catch { error => raise host_error(error) }
    [stored.wrap(value)]
  })

  let road = bind_road_classification(state)
  let result_node = bind_result_node(state, self.properties, (id, obstacle) => {
    self.add_obstacle(obstacles, id, obstacle)
  })
  let result_way = bind_result_way(state, road)
  let coordinate = bind_coordinate(state)
  let segment = bind_segment(state, coordinate, road)
  let vector = bind_string_vector(state)
  {
    node,
    way,
    relation,
    result_node,
    result_way,
    relations,
    relation_ids,
    vector,
    coordinate,
    segment,
  }
}

///|
fn bind_string_vector(state : @lua.State) -> @lua.UserType[Array[String]] {
  let vector : @lua.UserType[Array[String]] = @lua.UserType::new(
    state, "vector",
  )
  vector.constructors([@lua.Overload::new([], (_, _) => [])])
  vector.sequence(items => items.length(), (items, index) => items[index])
  vector.method("Add", (items, args) => {
    items.push(args.string(1))
    []
  })
  vector
}

///|
fn bind_shared(
  context : LuaScriptingContext,
  shared : @profile_api.ScriptingEnvironmentState,
  objects : LuaObjects,
) -> Unit {
  let state = context.state
  let area : @lua.UserType[@area_core.AreaManager] = @lua.UserType::new(
    state, "AreaManager",
  )
  area.method("init", (x, args) => {
    x.init(args.string(1))
    []
  })
  area.method("way", (x, args) => {
    x.way(objects.way.unwrap(args.value(1)))
    []
  })
  area.method("relation", (x, args) => {
    x.relation(objects.relation.unwrap(args.value(1)))
    []
  })
  area.overload("get_relations", [
    @lua.Overload::new([objects.node.parameter()], (x, args) => {
      let ids = x.get_relations_for_node(objects.node.unwrap(args.value(1)))
      [objects.relation_ids.wrap(ids[:])]
    }),
    @lua.Overload::new([objects.way.parameter()], (x, args) => {
      let ids = x.get_relations_for_way(objects.way.unwrap(args.value(1)))
      [objects.relation_ids.wrap(ids[:])]
    }),
  ])
  state.set_global("area_manager", area.wrap(shared.area_manager))
  let obstacles = bind_obstacles(state, objects.node, (map, id, obstacle) => {
    context.add_obstacle(map, id, obstacle)
  })
  state.set_global("obstacle_map", obstacles.wrap(shared.obstacle_map))
}
