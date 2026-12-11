// MoonRoute infrastructure, no OSRM source.

///|
fn make_value(state : State, expr : String) -> Value raise LuaError {
  state.do_string(@utf8.encode("return " + expr), "=sample")[0]
}

///|
fn legacy_script(state : State, name : String) -> Unit raise LuaError {
  let way = factory(state, "new_way", [sample_tags()])
  let node = factory(state, "new_node", [sample_tags()])
  let result_way = factory(state, "new_result_way", [])
  let result_node = factory(state, "new_result_node", [])
  let turn = factory(state, "new_turn", [Value::Table(Table::new())])
  let segment = factory(state, "new_segment", [Value::Table(Table::new())])
  if state.get_global("source_function") is Function(_) {
    ignore(state.call(state.get_global("source_function"), []))
  }
  if state.get_global("node_function") is Function(_) {
    ignore(state.call(state.get_global("node_function"), [node, result_node]))
  }
  ignore(state.call(state.get_global("way_function"), [way, result_way]))
  if state.get_global("turn_function") is Function(_) {
    let arg = if name.has_prefix("inline/version0") {
      Value::float(90.0)
    } else {
      turn
    }
    ignore(state.call(state.get_global("turn_function"), [arg]))
  }
  if name.has_prefix("inline/version0") {
    ignore(
      state.call(state.get_global("segment_function"), [
        state.index(segment, Value::str("source")),
        state.index(segment, Value::str("target")),
        Value::float(100.0),
        Value::float(10.0),
      ]),
    )
  } else {
    ignore(state.call(state.get_global("segment_function"), [segment]))
  }
}

///|
fn modern_script(
  state : State,
  functions : Table,
  name : String,
) -> Unit raise LuaError {
  let profile = state.call(functions.get_str("setup"), [])[0]
  let tags = if name == "inline/lua_2.lua" {
    make_value(state, "{highway='primary',_location={_invalid=true}}")
  } else {
    make_value(
      state, "{highway='primary',name='Main',_location={answer=42,boolean=true,['ISO3166-1']='HK'}}",
    )
  }
  let way = factory(state, "new_way", [tags])
  let node = factory(state, "new_node", [tags])
  let result_way = factory(state, "new_result_way", [])
  let result_node = factory(state, "new_result_node", [])
  let relations = factory(state, "new_relations", [
    Value::bool(name.has_prefix("inline/version3")),
  ])
  let turn = factory(state, "new_turn", [Value::Table(Table::new())])
  let segment = factory(state, "new_segment", [Value::Table(Table::new())])
  invoke_profile(state, functions, "process_way", [
    profile, way, result_way, relations,
  ])
  invoke_profile(state, functions, "process_node", [
    profile, node, result_node, relations,
  ])
  invoke_profile(state, functions, "process_turn", [profile, turn])
  invoke_profile(state, functions, "process_segment", [profile, segment])
  if name == "inline/lua_4.lua" {
    let other_way = factory(state, "new_way", [sample_tags()])
    invoke_profile(state, functions, "process_way", [
      profile, other_way, result_way, relations,
    ])
  }
}

///|
test "embedded inline scripts" {
  for (name, source, expected) in corpus_cases {
    if !name.has_prefix("inline/") || name == "inline/turn_function_1.lua" {
      continue
    }
    let state = profile_state()
    let returned = state.do_string(@utf8.encode(source), "@" + name) catch {
      error => fail(name + ": " + error.message())
    }
    let execution = try {
      if returned.get(0) is Some(Table(functions)) {
        modern_script(state, functions, name)
      } else {
        legacy_script(state, name)
      }
      Ok(())
    } catch {
      error => Err(error)
    }
    match execution {
      Err(error) =>
        if name == "inline/lua_2.lua" {
          assert_eq(error.message(), "invalid location", msg=name)
        } else {
          fail(name + ": " + error.message())
        }
      Ok(_) => {
        assert_false(
          name == "inline/lua_2.lua",
          msg="expected invalid location",
        )
        let actual = @utf8.decode_lossy(state.take_stdout())
        for line in expected.split("\n") {
          if line.length() > 0 {
            assert_true(
              actual.contains(line),
              msg=name + ": " + line.to_owned() + "\n" + actual,
            )
          }
        }
      }
    }
    let version : Int32? = FromLua::from_lua(state.get_global("api_version"))
    let expected_version = match name {
      "inline/version0_1.lua" => Some(0)
      "inline/version0_2.lua" => None
      "inline/version1_1.lua"
      | "inline/version1_2.lua"
      | "inline/version1_3.lua" => Some(1)
      "inline/version2_1.lua" => Some(2)
      "inline/version3_1.lua" => Some(3)
      _ => Some(4)
    }
    assert_eq(version, expected_version, msg=name)
  }
}

///|
test "inline turn output is checked for each turn" {
  let name = "inline/turn_function_1.lua"
  let (_, source, expected) = corpus_cases
    .iter()
    .find_first(case => case.0 == name)
    .unwrap()
  let state = profile_state()
  let functions = state.do_string(@utf8.encode(source), "@" + name)[0]
    .as_table()
    .unwrap()
  let profile = state.call(functions.get_str("setup"), [])[0]
  assert_eq(state.get_global("api_version").as_int(), Some(4L))

  let samples = [
    (
      "motorway to motorway", "{source_is_motorway=true,target_is_motorway=true,number_of_roads=2}",
    ),
    (
      "motorway exit", "{source_is_motorway=true,source_number_of_lanes=3,target_is_link=true,number_of_roads=2}",
    ),
    (
      "intersection I to motorway", "{number_of_roads=3,source_priority_class=4,target_priority_class=0,roads_on_the_left={{highway_turn_classification=1}}}",
    ),
    (
      "intersection I to residential", "{number_of_roads=3,source_priority_class=4,target_priority_class=10,roads_on_the_right={{highway_turn_classification=4}}}",
    ),
    (
      "intersection II from unclassified", "{number_of_roads=3,roads_on_the_right={{is_incoming=true,is_outgoing=false,highway_turn_classification=3}}}",
    ),
    (
      "intersection II from secondary", "{number_of_roads=3,roads_on_the_left={{is_incoming=true,is_outgoing=false,access_turn_classification=1}}}",
    ),
    (
      "two-way crossing roads", "{roads_on_the_left={{is_incoming=true,highway_turn_classification=4,priority_class=3}},roads_on_the_right={{is_incoming=true,highway_turn_classification=4,priority_class=4}}}",
    ),
  ]
  let expectations = expected.split("\n\n").collect()
  assert_eq(expectations.length(), samples.length())
  let process_turn = functions.get_str("process_turn")
  for i, (label, fields) in samples {
    let turn = factory(state, "new_turn", [make_value(state, fields)])
    ignore(state.take_stdout())
    ignore(state.call(process_turn, [profile, turn]))
    let actual = @utf8.decode_lossy(state.take_stdout())
    for line in expectations[i].split("\n") {
      if line.length() > 0 {
        let expected_line = "\n" + line.to_owned()
        let pattern = if line.has_prefix("roads_on_the_") {
          expected_line
        } else {
          expected_line + "\n"
        }
        assert_true(
          ("\n" + actual).contains(pattern),
          msg=label + ": " + line.to_owned() + "\n" + actual,
        )
      }
    }
  }
}
