// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/scripting_environment_lua.hpp, src/extractor/scripting_environment_lua.cpp

///|
test "a standalone context runs configured element callbacks" {
  let context = @lua_runtime.LuaScriptingContext::new(
    @profile_api.LocationDependentData::new([]),
    @extractor_main.DrivingSideIndex::new(Off),
  )
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=7L, nodes=[]))
  ignore(buffer.add_node(id=8L))
  ignore(
    buffer.add_relation(id=9L, members=[
      @osmium.RelationMember::new(ref=7L, member_type=Way, role="outer"),
    ]),
  )
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let profile = @lua.Table::new()
  profile.set_str("calls", @lua.Value::Integer(0L))
  context.api_version = 2
  context.profile_table = profile
  context.way_function = context.state.do_string(
      b"return function(p, w, r) p.calls = p.calls + 1; r.forward_rate = w:id() end",
      "way callback",
    )[0]
  let way_result = @profile_api.ExtractionWay::new()
  context.process_way(buffer.ways()[0], way_result, relations)
  let calls : Int64 = @lua.FromLua::from_lua(profile.get_str("calls"))
  assert_eq(calls, 1L)
  assert_eq(way_result.forward_rate, 7.0)

  context.node_function = context.state.do_string(
      b"return function(p, n, r) p.node_id = n:id() end", "node callback",
    )[0]
  context.process_node(
    buffer.nodes()[0],
    @profile_api.ExtractionNode::new(),
    relations,
  )
  let node_id : Int64 = @lua.FromLua::from_lua(profile.get_str("node_id"))
  assert_eq(node_id, 8L)

  context.api_version = 4
  relations.add_relation(buffer.relations()[0])
  let relation_callback =
    #|return function(p, r, rs)
    #|  p.relation_id = r:id()
    #|  assert(#rs:get_relations(r) == 0)
    #|  local function check_members(members)
    #|    assert(members:size() == 1 and #members == 1)
    #|    local member = members[1]
    #|    assert(member:ref() == 7)
    #|    assert(member:type() == 2)
    #|    assert(member:role() == "outer")
    #|    local count = 0
    #|    for index, entry in pairs(members) do
    #|      assert(index == 1 and entry:ref() == 7)
    #|      count = count + 1
    #|    end
    #|    assert(count == 1)
    #|  end
    #|  check_members(r:get_members())
    #|  check_members(rs:relation(r:id()):get_members())
    #|end
  context.relation_function = context.state.do_string(
      @utf8.encode(relation_callback),
      "relation callback",
    )[0]
  context.process_relation(buffer.relations()[0], relations)
  let relation_id : Int64 = @lua.FromLua::from_lua(
    profile.get_str("relation_id"),
  )
  assert_eq(relation_id, 9L)
}

///|
async fn make_profile_test_dir(name : String) -> String {
  let dir = "src/lua_runtime/testdata/.test-\{name}-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  dir
}

///|
async test "relation queries expose Lua containers to profile callbacks" {
  let dir = make_profile_test_dir("relation-queries")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|local function check_single(ids, expected)
    #|  assert(ids:size() == 1 and #ids == 1)
    #|  assert(ids[1] == expected and ids[2] == nil)
    #|  local count = 0
    #|  for index, id in ipairs(ids) do
    #|    assert(index == 1 and id == expected)
    #|    count = count + 1
    #|  end
    #|  assert(count == 1)
    #|  count = 0
    #|  for index, id in pairs(ids) do
    #|    assert(index == 1 and id == expected)
    #|    count = count + 1
    #|  end
    #|  assert(count == 1)
    #|end
    #|return {
    #|  setup = function() return {properties = {call_tagless_node_function = true}} end,
    #|  process_relation = function(_, relation)
    #|    if relation:get_value_by_key("type") == "multipolygon" then
    #|      area_manager:relation(relation)
    #|    end
    #|  end,
    #|  process_node = function(profile, node)
    #|    check_single(area_manager:get_relations(node), 11)
    #|    profile.node_checked = true
    #|  end,
    #|  process_way = function(profile, way, result, relations)
    #|    assert(profile.node_checked)
    #|    if way:id() == 7 then
    #|      local ids = relations:get_relations(way)
    #|      check_single(ids, 10)
    #|      assert(relations:relation(ids[1]):get_value_by_key("type") == "route")
    #|      assert(area_manager:get_relations(way):size() == 0)
    #|    elseif way:id() == 8 then
    #|      check_single(area_manager:get_relations(way), 11)
    #|    else
    #|      local ids = relations:get_relations(way)
    #|      assert(ids:size() == 0 and #ids == 0 and ids[1] == nil)
    #|      for _ in pairs(ids) do error("unexpected relation") end
    #|    end
    #|    result.forward_rate = 1
    #|  end,
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_node(id=6L))
  ignore(buffer.add_way(id=7L, nodes=[]))
  ignore(buffer.add_way(id=8L, nodes=[]))
  ignore(buffer.add_way(id=9L, nodes=[]))
  ignore(
    buffer.add_relation(id=10L, tags=[("type", "route")], members=[
      @osmium.RelationMember::new(ref=7L, member_type=Way, role=""),
    ]),
  )
  ignore(
    buffer.add_relation(id=11L, tags=[("type", "multipolygon")], members=[
      @osmium.RelationMember::new(ref=8L, member_type=Way, role="outer"),
      @osmium.RelationMember::new(ref=6L, member_type=Node, role="label"),
    ]),
  )
  environment.state().relations_stash.add_relation(buffer.relations()[0])
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_relation(results)
  environment.process_elements(
    results,
    @profile_api.RestrictionParser::new(false, false, []),
    @profile_api.ManeuverOverrideRelationParser::new(),
  )
  assert_eq(results.resulting_ways.map(entry => entry.1.forward_rate), [
    1.0, 1.0, 1.0,
  ])
}

///|
test "a way profile can iterate both directional class maps" {
  let context = @lua_runtime.LuaScriptingContext::new(
    @profile_api.LocationDependentData::new([]),
    @extractor_main.DrivingSideIndex::new(Off),
  )
  let script =
    #|return function(_, _, result)
    #|  for _ in pairs(result.forward_classes) do error("unexpected class") end
    #|  result.forward_classes.toll = true
    #|  result.forward_classes.ferry = false
    #|  result.backward_classes.motorway = true
    #|  local forward = {toll = true, ferry = false}
    #|  for name, enabled in pairs(result.forward_classes) do
    #|    assert(forward[name] ~= nil and forward[name] == enabled)
    #|    forward[name] = nil
    #|  end
    #|  assert(next(forward) == nil)
    #|  local count = 0
    #|  for name, enabled in pairs(result.backward_classes) do
    #|    assert(name == "motorway" and enabled == true)
    #|    count = count + 1
    #|  end
    #|  assert(count == 1)
    #|end
  context.way_function = context.state.do_string(
      @utf8.encode(script),
      "class map callback",
    )[0]
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=7L, nodes=[]))
  let result = @profile_api.ExtractionWay::new()
  context.process_way(
    buffer.ways()[0],
    result,
    @osm_ext.ExtractionRelationContainer::new(),
  )
  assert_eq(result.forward_classes.get("toll"), Some(true))
  assert_eq(result.forward_classes.get("ferry"), Some(false))
  assert_eq(result.backward_classes.get("motorway"), Some(true))
}

///|
async test "a symlink loads profile modules beside its target" {
  let target = @fs.realpath("src/lua_runtime/testdata/car.lua")
  let dir = make_profile_test_dir("profile-link")
  defer @fs.remove(dir, recursive=true)
  let link = dir + "/car.lua"
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(link, [])
  assert_false(environment.needs_way_locations())
  let missing_profile = try {
    ignore(environment.get_profile_properties())
    false
  } catch {
    @base.Exception::Exception(message) => message.contains(link)
    error => raise error
  }
  assert_true(missing_profile)
  @fs.symlink(target~, link)
  assert_eq(
    environment.get_profile_properties().get_weight_name(),
    "routability",
  )
}

///|
async test "a profile inherits a way callback through its metatable" {
  let dir = make_profile_test_dir("profile-callback")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|local callbacks = {}
    #|function callbacks.process_way(profile, way, result)
    #|  result.forward_rate = profile.rate + way:id()
    #|end
    #|return setmetatable({setup = function() return {rate = 3} end}, {
    #|  __index = function(_, name) return callbacks[name] end
    #|})
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=7L, nodes=[]))
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_elements(
    results,
    @profile_api.RestrictionParser::new(false, false, []),
    @profile_api.ManeuverOverrideRelationParser::new(),
  )
  assert_eq(results.resulting_ways.length(), 1)
  assert_eq(results.resulting_ways[0].1.forward_rate, 10.0)
}

///|
async test "a profile can use callable tables for setup and way processing" {
  let dir = make_profile_test_dir("callable-profile")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|return {
    #|  setup = setmetatable({rate = 3}, {
    #|    __metatable = false,
    #|    __call = function(self) return {rate = self.rate} end,
    #|  }),
    #|  process_way = setmetatable({offset = 1}, {
    #|    __call = function(self, profile, way, result)
    #|      result.forward_rate = self.offset + profile.rate + way:id()
    #|    end,
    #|  }),
    #|  process_node = {},
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_node(id=1L, tags=[("highway", "stop")]))
  ignore(buffer.add_way(id=7L, nodes=[]))
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_elements(
    results,
    @profile_api.RestrictionParser::new(false, false, []),
    @profile_api.ManeuverOverrideRelationParser::new(),
  )
  assert_eq(results.resulting_nodes.length(), 1)
  assert_eq(results.resulting_ways.length(), 1)
  assert_eq(results.resulting_ways[0].1.forward_rate, 11.0)
}

///|
async test "a way profile can construct an independent result" {
  let dir = make_profile_test_dir("result-way")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|local function set_rate(way, result)
    #|  result.forward_rate = way:id()
    #|  result.forward_classes.toll = true
    #|end
    #|return {
    #|  setup = function() return {} end,
    #|  process_way = function(_, way, result)
    #|    local scratch = ResultWay.new()
    #|    assert(scratch.forward_rate == -1 and scratch.name == "")
    #|    set_rate(way, scratch)
    #|    local other = ResultWay.new()
    #|    assert(other.forward_rate == -1 and other.forward_classes.toll == nil)
    #|    assert(result.forward_rate == -1 and result.forward_classes.toll == nil)
    #|    result.forward_rate = scratch.forward_rate
    #|    result.forward_classes.toll = scratch.forward_classes.toll
    #|  end,
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=7L, nodes=[]))
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_elements(
    results,
    @profile_api.RestrictionParser::new(false, false, []),
    @profile_api.ManeuverOverrideRelationParser::new(),
  )
  assert_eq(results.resulting_ways.length(), 1)
  let result = results.resulting_ways[0].1
  assert_eq(result.forward_rate, 7.0)
  assert_eq(result.forward_classes.get("toll"), Some(true))
}

///|
async test "a way profile can reset road classification with its constructor" {
  let dir = make_profile_test_dir("road-classification")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|return {
    #|  setup = function() return {} end,
    #|  process_way = function(_, _, result)
    #|    result.road_classification.motorway_class = true
    #|    result.road_classification.road_priority_class = road_priority_class.motorway
    #|    result.road_classification.num_lanes = 3
    #|    result.road_classification = RoadClassification.new()
    #|  end,
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=7L, nodes=[]))
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_elements(
    results,
    @profile_api.RestrictionParser::new(false, false, []),
    @profile_api.ManeuverOverrideRelationParser::new(),
  )
  assert_eq(results.resulting_ways.length(), 1)
  let road = results.resulting_ways[0].1.road_classification
  assert_false(road.is_motorway_class())
  assert_eq(road.get_class(), @model.CONNECTIVITY)
  assert_eq(road.get_number_of_lanes(), 0)
}

///|
async test "a profile inherits its properties and lists through metatables" {
  let dir = make_profile_test_dir("profile-config")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|local defaults = {
    #|  properties = setmetatable({}, {__index = {
    #|    weight_name = "routability",
    #|    max_speed_for_map_matching = 20.5,
    #|  }}),
    #|  restrictions = {"motorcar"},
    #|  classes = {"toll"},
    #|  excludable = {{"toll"}},
    #|  suffix_list = {"Road"},
    #|  relation_types = {"route"},
    #|}
    #|return {setup = function()
    #|  return setmetatable({}, {__index = function(_, key) return defaults[key] end})
    #|end}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let properties = environment.get_profile_properties()
  assert_eq(properties.get_weight_name(), "routability")
  assert_eq(properties.get_max_speed_for_map_matching(), 20.5)
  assert_eq(environment.get_restrictions(), ["motorcar"])
  assert_eq(environment.get_class_names(), ["toll"])
  assert_eq(environment.get_excludable_classes(), [["toll"]])
  assert_eq(environment.get_name_suffix_list(), ["Road"])
  assert_eq(environment.get_relations(), ["route"])
}

///|
async test "a turn profile can count and iterate roads on both sides" {
  let dir = make_profile_test_dir("turn-roads")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|return {
    #|  setup = function() return {} end,
    #|  process_turn = function(_, turn)
    #|    local right, left = turn.roads_on_the_right, turn.roads_on_the_left
    #|    assert(right:size() == 1 and left:size() == 2)
    #|    assert(#right == 1 and #left == 2)
    #|    assert(right[1].speed == 30 and left[2].speed == 30)
    #|    local distance = 0
    #|    for _, leg in pairs(left) do distance = distance + leg.distance end
    #|    turn.duration = distance
    #|  end
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let edge = @model.NodeBasedEdgeData::new()
  let leg = @profile_api.ExtractionTurnLeg::new(
    false, false, false, 1, 0, 0, 30, 6.0, 0, true, true,
  )
  let turn = @profile_api.ExtractionTurn::from_edges(
    1U,
    2U,
    3U,
    edge,
    edge,
    [leg],
    [leg, leg],
    false,
  )
  environment.process_turn(turn)
  assert_eq(turn.duration, 12.0)
}

///|
async test "a turn profile can count and iterate obstacle lookup results" {
  let dir = make_profile_test_dir("turn-obstacles")
  defer @fs.remove(dir, recursive=true)
  let file = dir + "/profile.lua"
  let script =
    #|api_version = 4
    #|return {
    #|  setup = function() return {} end,
    #|  process_turn = function(_, turn)
    #|    local found = obstacle_map:get(turn.from, turn.via)
    #|    assert(found:size() == 2 and #found == 2 and found[3] == nil)
    #|    assert(obstacle_map:get(turn.via):size() == 3)
    #|    local stops = obstacle_map:get(turn.from, turn.via, obstacle_type.stop)
    #|    assert(stops:size() == 1 and stops[1].type == obstacle_type.stop)
    #|    local missing = obstacle_map:get(turn.from, turn.to)
    #|    assert(missing:size() == 0 and #missing == 0 and missing[1] == nil)
    #|    local duration = 0
    #|    for _, obstacle in pairs(found) do duration = duration + obstacle.duration end
    #|    for _, obstacle in ipairs(found) do duration = duration + obstacle.duration end
    #|    turn.duration = duration
    #|  end,
    #|}
  @fs.write_text(file, script)
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(file, [])
  let obstacles = environment.state().obstacle_map
  obstacles.emplace(1U, 2U, @osm_ext.Obstacle::new(Stop, duration=2.0))
  obstacles.emplace(1U, 2U, @osm_ext.Obstacle::new(GiveWay, duration=3.0))
  obstacles.emplace(9U, 2U, @osm_ext.Obstacle::new(Stop, duration=7.0))
  obstacles.sort()
  let edge = @model.NodeBasedEdgeData::new()
  let turn = @profile_api.ExtractionTurn::from_edges(
    1U,
    2U,
    3U,
    edge,
    edge,
    [],
    [],
    false,
  )
  environment.process_turn(turn)
  assert_eq(turn.duration, 10.0)
}
