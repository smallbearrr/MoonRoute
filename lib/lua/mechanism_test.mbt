// MoonRoute infrastructure, no OSRM source.

///|
test "binding scripts" {
  for (name, source, expected) in corpus_cases {
    if !name.has_prefix("mech/") {
      continue
    }
    let state = mock_state()
    try {
      ignore(state.do_string(@utf8.encode(source), "@" + name))
      assert_eq(state.take_stdout(), @utf8.encode(expected), msg=name)
    } catch {
      error => fail(name + ": " + error.to_string())
    }
  }
}

///|
struct Counter {
  mut count : Int32
  mut name : String?
  mut time : Double
}

///|
test "root package host workflow" {
  let state = @lua.new_state()
  let binding : UserType[Counter] = UserType::new(state, "Counter")
  binding.property("count", x => x.count, setter=(x, v) => x.count = v)
  binding.property("name", x => x.name, setter=(x, v) => x.name = v)
  binding.property("time", x => x.time, setter=(x, v) => x.time = v)
  binding.method("advance", (x, args) => {
    x.count += args.int(1)
    x.time += args.opt_number(2).unwrap_or(1.0)
    [ToLua::to_lua(x.count)]
  })
  state.set_file_reader(path => {
    if path == "shapes/profile.lua" {
      Some(
        b"api_version=4; return {setup=function() return {properties={weight_name='time'}} end, process_turn=function(obj) obj.name=nil; return obj:advance(3, 2) end}",
      )
    } else {
      None
    }
  })
  state.add_script_dir("shapes")
  let functions = state.run_file("shapes/profile.lua")[0].as_table().unwrap()
  let version : Int32 = FromLua::from_lua(state.get_global("api_version"))
  assert_eq(version, 4)
  let callbacks = @lua.table_entries(functions)
    .map(fn(entry) { entry.0.as_string().unwrap() })
    .collect()
  assert_eq(callbacks, ["setup", "process_turn"])
  assert_true(functions.get_str("process_way") is Nil)
  let profile = state.call(functions.get_str("setup"), [])[0]
    .as_table()
    .unwrap()
  let props = profile.get_str("properties").as_table().unwrap()
  let name : String? = FromLua::from_lua(props.get_str("weight_name"))
  let missing : String? = FromLua::from_lua(props.get_str("optional"))
  assert_eq(name, Some("time"))
  assert_eq(missing, None)
  let wrong : Result[Int32?, LuaError] = Ok(
    FromLua::from_lua(props.get_str("weight_name")),
  ) catch {
    error => Err(error)
  }
  assert_true(wrong is Err(_))
  let counter : Counter = { count: 1, name: Some("input"), time: 8.0, }
  let a = binding.wrap(counter)
  let b = binding.wrap(counter)
  assert_false(a.raw_equal(b))
  assert_true(a.raw_equal(a))
  let returned = state
    .protected_call(functions.get_str("process_turn"), [a])
    .unwrap()
  let count : Int32 = FromLua::from_lua(returned[0])
  assert_eq(count, 4)
  assert_eq(counter.count, 4)
  assert_eq(counter.time, 10.0)
  assert_eq(counter.name, None)
  let from_second_wrapper : Int32 = FromLua::from_lua(
    state.index(b, Value::str("count")),
  )
  assert_eq(from_second_wrapper, 4)
  assert_true(physical_equal(binding.unwrap(b), counter))
  state.set_global_value("properties", a)
  state.set_global_value("properties", Value::Nil)
  assert_true(state.get_global("properties") is Nil)
}

///|
test "typed arrays and options" {
  let numbers : Array[Int64] = [-9223372036854775808L, 0L, 9223372036854775807L]
  let converted : Array[Int64] = FromLua::from_lua(ToLua::to_lua(numbers))
  assert_eq(converted, numbers)
  let doubles : Array[Double] = FromLua::from_lua(ToLua::to_lua(numbers))
  assert_eq(doubles.length(), 3)
  let optional : Array[String]? = FromLua::from_lua(
    ToLua::to_lua(Some(["a", "b"])),
  )
  assert_eq(optional, Some(["a", "b"]))
  let absent : Int32? = FromLua::from_lua(ToLua::to_lua((None : Int32?)))
  assert_eq(absent, None)
  let empty : Array[Int32] = FromLua::from_lua(
    ToLua::to_lua(([] : Array[Int32])),
  )
  assert_eq(empty, [])
}

///|
test "integer floating point bounds and wrong types" {
  let state = @lua.new_state()
  let values = state.do_string(
    b"return -9223372036854775808.0, 9223372036854775808.0, 4.0, 3.5, 0/0, math.huge, '4', 2147483648",
    "@numbers.lua",
  )
  let min : Int64 = FromLua::from_lua(values[0])
  assert_eq(min, -9223372036854775808L)
  let n : Int32 = FromLua::from_lua(values[2])
  assert_eq(n, 4)
  for i in [1, 3, 4, 5, 6] {
    let result : Result[Int64, LuaError] = Ok(FromLua::from_lua(values[i])) catch {
      error => Err(error)
    }
    assert_true(result is Err(_), msg=i.to_string())
  }
  let int_result : Result[Int32, LuaError] = Ok(FromLua::from_lua(values[7])) catch {
    error => Err(error)
  }
  assert_true(int_result is Err(_))
}

///|
test "Lua error through native callback retains value and traceback" {
  let state = @lua.new_state()
  let raise_lua = state.do_string(
      b"return function() error('failure') end", "@inner.lua",
    )[0]
  state.register_function("native", args => {
    assert_eq(args.count(), 0) catch {
      _ => raise LuaError(Value::str("unexpected arguments"), "")
    }
    state.call(raise_lua, [])
  })
  let f = state.do_string(b"return function() native() end", "@outer.lua")[0]
  match state.protected_call(f, []) {
    Ok(_) => fail("expected Lua error")
    Err(error) => {
      assert_eq(error.message(), "inner.lua:1: failure")
      let trace = @lua.error_trace(error)
      assert_true(trace.contains("inner.lua"))
      assert_true(trace.contains("outer.lua"))
      assert_true(trace.contains("native"))
    }
  }
  assert_eq(
    state.do_string(b"return 3", "=after failure")[0].as_int(),
    Some(3L),
  )
}

///|
test "registered base properties and type identity" {
  let state = @lua.new_state()
  let parent : UserType[Counter] = UserType::new(state, "Parent")
  parent.property("count", x => x.count, setter=(x, v) => x.count = v)
  let child : UserType[Counter] = UserType::new(state, "Child")
  child.base(parent, x => x)
  let unrelated : UserType[Counter] = UserType::new(state, "Parent")
  let obj : Counter = { count: 1, name: None, time: 0.0, }
  let child_value = child.wrap(obj)
  state.set_global("object", child_value)
  assert_eq(
    state.do_string(b"object.count=4; return object.count", "@inherit.lua")[0].as_int(),
    Some(4L),
  )
  assert_eq(parent.unwrap(child_value).count, 4)
  assert_false((unrelated.parameter().accepts)(child_value))
  let invalid = Ok(unrelated.unwrap(child_value)) catch { err => Err(err) }
  assert_true(invalid is Err(_))
}

///|
struct CounterChild {
  mut parent : Counter
}

///|
test "inherited members and unwrap follow a replaced parent" {
  let state = @lua.new_state()
  let parent : UserType[Counter] = UserType::new(state, "Parent")
  parent.read_only("id", x => x.count)
  parent.method("get_id", (x, _) => [ToLua::to_lua(x.count)])
  parent.property("count", x => x.count, setter=(x, v) => x.count = v)
  let child : UserType[CounterChild] = UserType::new(state, "Child")
  child.base(parent, x => x.parent)
  let previous : Counter = { count: 1, name: None, time: 0.0, }
  let current : Counter = { count: 2, name: None, time: 0.0, }
  let instance = { parent: previous, }
  let wrapped = child.wrap(instance)
  state.set_global_value("child", wrapped)
  let read = state.load(b"return child.id, child:get_id()", "@parent.lua")
  assert_eq(state.call(read, []).map(v => v.as_int()), [Some(1L), Some(1L)])
  assert_true(physical_equal(parent.unwrap(wrapped), previous))

  instance.parent = current
  assert_eq(state.call(read, []).map(v => v.as_int()), [Some(2L), Some(2L)])
  assert_true(physical_equal(parent.unwrap(wrapped), current))
  ignore(state.do_string(b"child.count = 3", "@parent.lua"))
  assert_eq(current.count, 3)
  assert_eq(previous.count, 1)
  assert_eq(state.call(read, []).map(v => v.as_int()), [Some(3L), Some(3L)])
}

///|
test "optional profile boolean fields require boolean values" {
  let state = @lua.new_state()
  let values = state.do_string(
    b"return {properties={left_hand_driving='false', use_turn_restrictions=false, force_split_edges=true}}",
    "@profile.lua",
  )
  let properties = values[0]
    .as_table()
    .unwrap()
    .get_str("properties")
    .as_table()
    .unwrap()
  let missing : Bool? = FromLua::from_lua(properties.get_str("missing"))
  let disabled : Bool? = FromLua::from_lua(
    properties.get_str("use_turn_restrictions"),
  )
  let enabled : Bool? = FromLua::from_lua(
    properties.get_str("force_split_edges"),
  )
  assert_eq(missing, None)
  assert_eq(disabled, Some(false))
  assert_eq(enabled, Some(true))
  let wrong : Result[Bool?, LuaError] = Ok(
    FromLua::from_lua(properties.get_str("left_hand_driving")),
  ) catch {
    err => Err(err)
  }
  match wrong {
    Ok(_) => fail("expected a boolean field error")
    Err(error) => assert_eq(error.message(), "boolean expected, got string")
  }
}

///|
test "boolean property assignment uses Lua truth values" {
  let state = mock_state()
  ignore(
    state.do_string(
      (
        #|local way = new_result_way()
        #|way.roundabout = "false"
        #|assert(way.roundabout == true)
        #|way.roundabout = nil
        #|assert(way.roundabout == false)
        #|way.roundabout = {}
        #|assert(way.roundabout == true)
        #|way.roundabout = false
        #|assert(way.roundabout == false)
      )
      |> @utf8.encode,
      "@properties.lua",
    ),
  )
}

///|
test "argument views preserve count and optional values" {
  let args = Args::new("example", [
    Value::int(7L),
    Value::float(2.25),
    Value::str("name"),
    Value::bool(false),
    Value::Nil,
  ])
  assert_eq(args.count(), 5)
  assert_eq(args.int(1), 7)
  assert_eq(args.int64(1), 7L)
  assert_eq(args.opt_int(1), Some(7))
  assert_eq(args.opt_int64(1), Some(7L))
  assert_eq(args.number(2), 2.25)
  assert_eq(args.opt_number(2), Some(2.25))
  assert_eq(args.string(3), "name")
  assert_eq(args.opt_string(3), Some("name"))
  assert_eq(args.bool(4), false)
  assert_eq(args.opt_bool(4), Some(false))
  assert_eq(args.opt_bool(5), None)
  assert_eq(args.opt_string(6), None)
  assert_true(args.value(0) is Nil)
  let invalid = Ok(args.bool(1)) catch { err => Err(err) }
  match invalid {
    Ok(_) => fail("expected a boolean argument error")
    Err(error) =>
      assert_eq(
        error.message(),
        "bad argument #1 to 'example' (boolean expected, got number)",
      )
  }
}

///|
test "file loading reports the requested chunk" {
  let state = @lua.new_state()
  state.set_file_reader(path => {
    if path == "sample.lua" {
      Some(b"error('file failure')")
    } else {
      None
    }
  })
  let missing = Ok(state.run_file("missing.lua")) catch { err => Err(err) }
  match missing {
    Ok(_) => fail("expected file lookup to fail")
    Err(error) => assert_eq(error.message(), "cannot open missing.lua")
  }
  let runtime = Ok(state.run_file("sample.lua")) catch { err => Err(err) }
  match runtime {
    Ok(_) => fail("expected a Lua runtime error")
    Err(error) => assert_eq(error.message(), "sample.lua:1: file failure")
  }
}

///|
test "cyclic inheritance is rejected" {
  let state = @lua.new_state()
  let a : UserType[Counter] = UserType::new(state, "A")
  let b : UserType[Counter] = UserType::new(state, "B")
  a.base(b, x => x)
  let result = Ok(b.base(a, x => x)) catch { err => Err(err) }
  match result {
    Ok(_) => fail("expected inheritance cycle to raise")
    Err(error) => assert_eq(error.message(), "inheritance cycle for B")
  }
}
