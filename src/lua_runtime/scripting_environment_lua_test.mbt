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
