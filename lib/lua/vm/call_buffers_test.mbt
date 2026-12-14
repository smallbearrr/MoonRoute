// MoonRoute infrastructure, no OSRM source.

///|
test "Lua call buffers preserve native arguments and exported returns" {
  let state = @vm.State::new()
  let retained : Array[Array[@vm.Value]] = []
  state.set_global(
    "echo",
    @vm.Value::native("echo", fn(_, args) {
      retained.push(args)
      args
    }),
  )
  let script =
    #|local function relay(...) return echo(...) end
    #|local callable = setmetatable({}, { __call = function(_, ...) return relay(...) end })
    #|local function join(...) return 10, ... end
    #|return join(20, callable(30, nil, 40))
  let call = state.load(@utf8.encode(script), "@buffers.lua")
  let values = state.call(call, [])
  let overwritten = state.do_string(
    b"local function id(x) return x end; return id(99)", "@reuse.lua",
  )
  assert_eq(overwritten[0].as_int(), Some(99L))
  assert_eq(values.map(value => value.as_int()), [
    Some(10L),
    Some(20L),
    Some(30L),
    None,
    Some(40L),
  ])
  assert_eq(retained.length(), 1)
  assert_eq(retained[0].map(value => value.as_int()), [
    Some(30L),
    None,
    Some(40L),
  ])
}

///|
test "reused call frames report the current call site after failure" {
  let state = @vm.State::new()
  let script =
    #|local obj = {}
    #|function obj:run()
    #|  local never = obj.missing()
    #|end
    #|obj:run()
  for _ in 0..<2 {
    let trace = try
      state.do_string(@utf8.encode(script), "@diagnostic.lua")
    catch {
      @vm.LuaError::LuaError(value, trace) => {
        assert_eq(
          value.as_string(),
          Some(
            "diagnostic.lua:3: attempt to call a nil value (field 'missing')",
          ),
        )
        assert_eq(
          trace, "diagnostic.lua:3: in function <run>\ndiagnostic.lua:5: in function <anonymous>\n",
        )
        trace
      }
    } noraise {
      _ => ""
    }
    assert_false(trace.is_empty())
    let result = state.do_string(b"return 123", "@success.lua")
    assert_eq(result[0].as_int(), Some(123L))
  }
}

///|
test "argument errors resolve a native call's field name" {
  let state = @vm.State::new()
  state.set_global(
    "require_int",
    @vm.Value::native("implementation", fn(inner, _) raise @vm.LuaError {
      [@vm.Value::int(@vm.check_int(inner, 1))]
    }),
  )
  let values = state.do_string(
    b"local f = { read = require_int }; return pcall(function() return f.read('x') end)",
    "@native-field.lua",
  )
  assert_eq(values[0].as_bool(), Some(false))
  assert_eq(
    values[1].as_string(),
    Some(
      "native-field.lua:1: bad argument #1 to 'read' (number expected, got string)",
    ),
  )
}

///|
test "native callbacks see the Lua call name" {
  let state = @vm.State::new()
  state.set_global(
    "alias",
    @vm.Value::native("implementation", fn(inner, _) {
      let frame = inner.calls[inner.calls.length() - 1]
      [@vm.Value::str(frame.name.unwrap_or("?"))]
    }),
  )
  ignore(state.do_string(b"print(alias())", "@native-alias.lua"))
  assert_eq(state.take_stdout(), b"alias\n")
}

///|
test "native call frames keep their values after return" {
  let state = @vm.State::new()
  let retained : Array[@vm.CallFrame] = []
  let capture = @vm.Value::native("capture", fn(inner, _) {
    retained.push(inner.calls[inner.calls.length() - 1])
    []
  })
  let arguments = [@vm.Value::int(42L)]
  ignore(state.call(capture, arguments))
  assert_eq(retained[0].values.map(value => value.as_int()), [Some(42L)])
  ignore(state.call(capture, [@vm.Value::int(99L)]))
  assert_false(physical_equal(retained[0], retained[1]))
  assert_eq(retained[0].name, Some("capture"))
  assert_eq(retained[0].values.map(value => value.as_int()), [Some(42L)])
}

///|
test "a tail call replaces a Lua frame retained by a native callback" {
  let state = @vm.State::new()
  let retained : Array[@vm.CallFrame] = []
  state.set_global(
    "capture",
    @vm.Value::native("capture", fn(inner, _) {
      retained.push(inner.calls[inner.calls.length() - 2])
      []
    }),
  )
  let script =
    #|local function finish()
    #|  capture()
    #|  return 42
    #|end
    #|local function start()
    #|  capture()
    #|  return finish()
    #|end
    #|return start()
  let values = state.do_string(@utf8.encode(script), "@tail-frame.lua")
  assert_eq(values[0].as_int(), Some(42L))
  assert_false(physical_equal(retained[0], retained[1]))
  assert_eq(retained[0].name, Some("start"))
  assert_eq(retained[0].line, 7)
  assert_eq(retained[1].name, Some("finish"))
}
