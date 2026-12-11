// MoonRoute infrastructure, no OSRM source.

///|
fn install_files(state : State) -> Unit {
  let files : Map[String, Bytes] = Map([])
  for (name, source) in profile_files {
    files.set(name, @utf8.encode(source))
  }
  state.set_file_reader(name => files.get(name))
  state.set_getenv(name => {
    if name == "LUATEST_PROFILES" {
      Some("profiles")
    } else {
      None
    }
  })
}

///|
fn profile_state() -> State raise LuaError {
  let state = mock_state()
  install_files(state)
  state.add_script_dir("profiles")
  state
}

///|
fn invoke_profile(
  state : State,
  functions : Table,
  name : String,
  args : Array[Value],
) -> Unit raise LuaError {
  let f = functions.get_str(name)
  if !(f is Nil) {
    ignore(state.call(f, args))
  }
}

///|
fn factory(
  state : State,
  name : String,
  args : Array[Value],
) -> Value raise LuaError {
  state.call(state.get_global(name), args)[0]
}

///|
fn sample_tags() -> Value {
  let tags = Table::new()
  tags.set_str("highway", Value::str("primary"))
  tags.set_str("name", Value::str("Main"))
  Value::Table(tags)
}

///|
fn exercise_profile(name : String, version : Int32) -> Unit raise {
  let state = profile_state()
  let result = state.run_file("profiles/" + name + ".lua")
  assert_eq(FromLua::from_lua(state.get_global("api_version")), version)
  let functions = result[0].as_table().unwrap()
  let profile = state.call(functions.get_str("setup"), [])[0]
  assert_true(profile.as_table() is Some(_))
  let way = factory(state, "new_way", [sample_tags()])
  let node = factory(state, "new_node", [Value::Table(Table::new())])
  let result_way = factory(state, "new_result_way", [])
  let result_node = factory(state, "new_result_node", [])
  let relations = factory(state, "new_relations", [])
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
  invoke_profile(state, functions, "process_relation", [
    profile,
    factory(state, "new_relation", [sample_tags()]),
  ])
}

///|
test "car profile" {
  exercise_profile("car", 4)
}

///|
test "bicycle profile" {
  exercise_profile("bicycle", 4)
}

///|
test "foot profile" {
  exercise_profile("foot", 4)
}

///|
test "foot area profile" {
  exercise_profile("foot_area", 4)
}

///|
test "testbot profile" {
  exercise_profile("testbot", 4)
}

///|
test "turnbot profile" {
  exercise_profile("turnbot", 4)
}

///|
test "rasterbot profile" {
  exercise_profile("rasterbot", 2)
}

///|
test "rasterbot interpolation profile" {
  exercise_profile("rasterbotinterp", 2)
}

///|
test "modules" {
  let state = profile_state()
  for
    label in [
      "set", "sequence", "access", "destination", "guidance", "maxspeed", "measure",
      "obstacles", "relations", "tags", "traffic_signal", "utils", "way_handlers",
      "pprint", "profile_debugger",
    ] {
    let result = state.protected_call(state.get_global("require"), [
      Value::str("lib/" + label),
    ])
    match result {
      Ok(values) => assert_true(values.length() > 0, msg=label)
      Err(error) => fail(label + ": " + error.message())
    }
  }
}

///|
test "scripts with external dependencies parse" {
  let state = profile_state()
  for name in ["profiles/debug_way.lua", "profiles/examples/postgis.lua"] {
    let source = profile_files
      .iter()
      .find_first(fn(pair) { pair.0 == name })
      .unwrap().1
    ignore(state.load(@utf8.encode(source), "@" + name))
  }
}

///|
test "profile differential" {
  for (name, source, expected) in corpus_cases {
    if !name.has_prefix("profile/") {
      continue
    }
    let state = profile_state()
    try {
      ignore(state.do_string(@utf8.encode(source), "@" + name))
      assert_eq(state.take_stdout(), @utf8.encode(expected), msg=name)
    } catch {
      error => fail(name + ": " + error.to_string())
    }
  }
}

///|
test "debug modules before host registration" {
  let state = @lua.new_state()
  install_files(state)
  state.add_script_dir("profiles")
  for name in ["lib/pprint", "lib/profile_debugger"] {
    assert_true(
      state.call(state.get_global("require"), [Value::str(name)]).length() > 0,
      msg=name,
    )
  }
}

///|
test "debug example script runs" {
  let state = profile_state()
  ignore(state.run_file("profiles/debug_example.lua"))
  let stdout = @utf8.decode_lossy(state.take_stdout())
  assert_true(stdout.contains("Magnolia Boulevard"))
  assert_true(stdout.contains("Tag fetches:"))
}

///|
test "legacy debugging script retains its runtime error" {
  let state = profile_state()
  let script = profile_files
    .iter()
    .find_first(fn(file) { file.0 == "profiles/test.lua" })
    .unwrap()
  let chunk = state.load(@utf8.encode(script.1), "@test.lua")
  match state.protected_call(chunk, []) {
    Ok(_) => fail("expected the missing legacy entry point to raise")
    Err(error) =>
      assert_eq(
        error.message(),
        "test.lua:96: attempt to call a nil value (global 'way_function')",
      )
  }
}
