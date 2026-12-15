// MoonRoute infrastructure, no OSRM source.

///|
test "discarded host calls preserve arguments retained by native callbacks" {
  let state = @vm.State::new()
  let retained : Array[Array[@vm.Value]] = []
  let callback = @vm.Value::native("capture", (_, args) => {
    retained.push(args)
    args
  })
  let arguments = [@vm.Value::int(41L)]
  state.call_discarding_results(callback, arguments)
  arguments[0] = @vm.Value::int(42L)
  state.call_discarding_results(callback, arguments)
  assert_eq(retained[0][0].as_int(), Some(41L))
  assert_eq(retained[1][0].as_int(), Some(42L))
}

///|
test "lazy userdata builds its metatable once on first access" {
  let state = @vm.State::new()
  let mut built = 0
  let object = @vm.Value::userdata(
    @vm.Userdata::with_lazy_metatable("sample", 0UL, () => {
      built += 1
      let meta = @vm.Table::new()
      let fields = @vm.Table::new()
      fields.set_str("value", @vm.Value::int(42L))
      meta.set_str("__index", @vm.Value::Table(fields))
      meta
    }),
  )
  state.set_global("sample", object)
  ignore(state.do_string(b"assert(type(sample) == 'userdata')", "=lazy"))
  assert_eq(built, 0)
  let values = state.do_string(b"return sample.value, sample.value", "=lazy")
  assert_eq(values.map(value => value.as_int()), [Some(42L), Some(42L)])
  assert_eq(built, 1)
}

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
test "first results and discarded results preserve Lua call effects" {
  let state = @vm.State::new()
  state.set_global(
    "observe",
    @vm.Value::native("observe", fn(runtime, args) {
      let chunk = runtime.load(
        b"local function zero() return -0.0 end; local value = zero(); assert(1 / value < 0)",
        "=nested",
      )
      ignore(runtime.call(chunk, []))
      [args[0], @vm.Value::int(99L)]
    }),
  )
  let source =
    #|local effects = 0
    #|local function side()
    #|  effects = effects + 1
    #|end
    #|local function pair(a, b)
    #|  return observe(a), b, side()
    #|end
    #|local function relay(a)
    #|  return pair(a, -0.0)
    #|end
    #|local first = relay(9007199254740993)
    #|relay(7)
    #|local function fail_after_first()
    #|  return 42, error('failure')
    #|end
    #|assert(not pcall(function() local unused = fail_after_first() end))
    #|local function empty() end
    #|local missing = empty()
    #|return first, effects, missing
  let values = state.do_string(@utf8.encode(source), "=call-results")
  assert_eq(values[0].as_int(), Some(9007199254740993L))
  assert_eq(values[1].as_int(), Some(2L))
  assert_true(values[2] is @vm.Value::Nil)
}

///|
test "Lua varargs and expanded results preserve exact values across calls" {
  let state = @vm.State::new()
  let retained : Array[Array[@vm.Value]] = []
  state.set_global(
    "retain",
    @vm.Value::native("retain", fn(_, arguments) {
      retained.push(arguments)
      arguments
    }),
  )
  let source =
    #|local function forward(head, ...)
    #|  local count = select('#', ...)
    #|  return head, count, ...
    #|end
    #|local function produce()
    #|  return 9007199254740993, -0.0, nil, false, nil
    #|end
    #|local callable = setmetatable({}, {
    #|  __call = function(_, ...) return forward(...) end
    #|})
    #|local head, count, n, zero, hole, flag, last = callable(17, produce())
    #|local native = setmetatable({}, { __call = retain })
    #|local _, a, b, c, d, e = native(n, zero, hole, flag, last)
    #|forward(23, 1, 2, 3, 4, 5)
    #|return head, count, a, 1 / b, c, d, e
  let values = state.do_string(@utf8.encode(source), "=vararg-buffers")
  assert_eq(values.length(), 7)
  assert_eq(values[0].as_int(), Some(17L))
  assert_eq(values[1].as_int(), Some(5L))
  assert_eq(values[2].as_int(), Some(9007199254740993L))
  assert_true(values[3].as_float().unwrap() < -1.0e300)
  assert_true(values[4] is @vm.Value::Nil)
  assert_eq(values[5].as_bool(), Some(false))
  assert_true(values[6] is @vm.Value::Nil)
  assert_eq(retained[0].length(), 6)
  assert_eq(retained[0][1].as_int(), Some(9007199254740993L))
  assert_true(1.0 / retained[0][2].as_float().unwrap() < 0.0)
  assert_true(retained[0][5] is @vm.Value::Nil)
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
test "numeric values survive tables, captures, and tail calls" {
  let state = @vm.State::new()
  let source =
    #|local total = 9007199254740993
    #|local function relay(...)
    #|  local n, zero, flag, hole = ...
    #|  local t = { n, zero, flag, name = n, hole = hole }
    #|  total = total + t[1] - t.name + 1
    #|  return total, 1 / t[2], t[3], t.hole, #t
    #|end
    #|return relay(17, -0.0, false, nil)
  let result = state.do_string(@utf8.encode(source), "@scalars.lua")
  assert_eq(result.length(), 5)
  assert_eq(result[0].as_int(), Some(9007199254740994L))
  assert_true(result[1].as_float().unwrap() < -1.0e300)
  assert_eq(result[2].as_bool(), Some(false))
  assert_true(result[3] is @vm.Value::Nil)
  assert_eq(result[4].as_int(), Some(3L))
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
