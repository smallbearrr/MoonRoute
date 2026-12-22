// MoonRoute infrastructure, no OSRM source.

///|
fn single_read(
  n : Int32,
  key : Value,
  default_value : Value,
) -> Value raise LuaError {
  let key : String = @lua.from_lua_argument("read", 1, key)
  if key == "count" {
    ToLua::to_lua(n)
  } else {
    let value : String? = @lua.from_lua_argument("read", 2, default_value)
    ToLua::to_lua(value)
  }
}

///|
test "single bound method matches ordinary results, errors and depth" {
  let state = @lua.new_state()
  let direct : UserType[Int32] = UserType::new(state, "Box")
  let regular : UserType[Int32] = UserType::new(state, "Reference")
  direct.method2_unobserved("read", single_read)
  regular.method2("read", (n, a, b) => [single_read(n, a, b)])
  let a = direct.wrap_lazy(7)
  let b = regular.wrap_lazy(7)
  for
    expr in [
      "local v=x:read('count'); return v", "return x:read('count', false) == 7",
      "return (x:read('absent'))", "return (x:read('absent', ''))", "return (x:read('absent', false))",
      "return (x:read(false))", "return (x:read('\\255'))", "return (x:read('absent', '\\255'))",
      "local a,b=x:read('count'); return a,b", "x:read('count'); return 1", "return x:read('absent', 'default')",
      "local f=x.read; return (f(x,'count',false,9))", "local f=x.read; return (f(false,'count'))",
      "local function args() return 'absent','ok' end; return (x:read(args()))",
      "local function args() return 'count',false end; return (x:read(args(),false))",
    ] {
    let run = state.load(@utf8.encode("local x=...\n" + expr), "single.lua")
    for depth in [1, 2, 10] {
      state.set_max_call_depth(depth)
      match (state.protected_call(run, [a]), state.protected_call(run, [b])) {
        (Ok(x), Ok(y)) => {
          assert_eq(x.length(), y.length())
          for i in 0..<x.length() {
            assert_true(x[i].raw_equal(y[i]))
          }
        }
        (Err(x), Err(y)) => {
          // The receiver type is included in invalid-self diagnostics.
          if !expr.contains("f(false") {
            assert_eq(x.message(), y.message())
          }
          assert_eq(@lua.error_trace(x), @lua.error_trace(y))
        }
        _ => fail(expr)
      }
    }
  }
  assert_true(a.as_userdata().unwrap().metatable is None)
}

///|
test "untrusted inherited projection retains full ordinary frame" {
  let state = @lua.new_state()
  let base : UserType[Int32] = UserType::new(state, "Base")
  base.method2_unobserved("read", single_read)
  let middle : UserType[Int32] = UserType::new(state, "Middle")
  let retained = []
  let mut projections = 0
  middle.base(base, n => {
    projections += 1
    retained.push(state.vm().calls.last().unwrap())
    n + 1
  })
  let derived : UserType[Int32] = UserType::new(state, "Derived")
  derived.base_unobserved(middle, n => n)
  derived.base_unobserved(base, _ => 99)
  let object = derived.wrap_lazy(6)
  let run = state.load(
    b"local obj=...; return obj:read('count', 5)==7", "inherit.lua",
  )
  for _ in 0..<2 {
    assert_eq(state.call(run, [object])[0].as_bool(), Some(true))
  }
  assert_eq(projections, 2)
  assert_false(physical_equal(retained[0], retained[1]))
  for frame in retained {
    assert_eq(frame.name, Some("read"))
    assert_true(frame.is_method)
    assert_eq(frame.values.length(), 3)
    assert_true(frame.values[0].raw_equal(object))
    assert_eq(frame.values[1].as_string(), Some("count"))
    assert_eq(frame.values[2].as_int(), Some(5L))
  }
}

///|
test "dynamic index and argument metatable changes preserve actual method lookup" {
  let state = @lua.new_state()
  let base : UserType[Int32] = UserType::new(state, "Box")
  base.method2_unobserved("read", single_read)
  let object = base.wrap_lazy(7)
  let saved = state.index(object, Value::str("read"))
  let meta = state.vm().get_metatable(object).unwrap()
  let original = meta.get_str("__index")
  let mut lookups = 0
  meta.set_str(
    "__index",
    Value::native("dynamic", (_, _) => {
      lookups += 1
      meta.set_str("__index", original)
      [saved]
    }),
  )
  let run = state.load(
    b"local obj=...; return obj:read('count')==7", "dynamic.lua",
  )
  assert_eq(state.call(run, [object])[0].as_bool(), Some(true))
  assert_eq(lookups, 1)
  assert_true(meta.get_str("__index").raw_equal(original))
  let deferred = base.wrap_lazy(8)
  let mut arguments = 0
  state.register_function("key", _ => {
    arguments += 1
    let meta = state.vm().get_metatable(deferred).unwrap()
    meta.set_str("__index", Value::Nil)
    [Value::str("count")]
  })
  let run = state.load(
    b"local obj=...; return (obj:read((key())))", "dynamic.lua",
  )
  assert_eq(state.call(run, [deferred])[0].as_int(), Some(8L))
  assert_eq(arguments, 1)
}

///|
struct ForeignBinding {
  callable : Value
  mut lookups : Int32
}

///|
impl @vm.UserdataBinding for ForeignBinding with fn metatable(_) {
  Table::new()
}

///|
impl @vm.UserdataBinding for ForeignBinding with fn lookup(self, _) {
  self.lookups += 1
  Immediate(self.callable)
}

///|
impl @vm.UserdataBinding for ForeignBinding with fn write(_, _, _) {
  ()
}

///|
impl @vm.UserdataBinding for ForeignBinding with fn accepts(_, _) {
  false
}

///|
impl @vm.UserdataBinding for ForeignBinding with fn extract(_, _) {
  false
}

///|
test "foreign and dynamic method resolution retain ordinary frames" {
  let state = @lua.new_state()
  let trusted_owner = Table::new()
  let frames = []
  let callable = Value::native_bound_single(
    "read",
    (vm, _) => {
      frames.push(vm.calls.last().unwrap())
      [Value::int(7L)]
    },
    trusted_owner,
    (_, _, _) => Some(Value::int(9L)),
  )
  let binding = ForeignBinding::{ callable, lookups: 0, }
  let foreign = Value::userdata(
    @vm.Userdata::with_binding("Box", Table::new(), binding),
  )
  let run = state.load(
    b"local obj=...; return obj:read('count')==7", "lookup.lua",
  )
  assert_eq(state.call(run, [foreign])[0].as_bool(), Some(true))
  assert_eq(binding.lookups, 1)
  let meta = Table::new()
  let restored = Table::new()
  restored.set_str("read", callable)
  meta.set_str(
    "__index",
    Value::native("dynamic", (_, _) => {
      meta.set_str("__index", Value::Table(restored))
      [callable]
    }),
  )
  let dynamic = Value::userdata(@vm.Userdata::new("Box", 0UL, Some(meta)))
  assert_eq(state.call(run, [dynamic])[0].as_bool(), Some(true))
  assert_eq(state.call(run, [dynamic])[0].as_bool(), Some(true))
  assert_eq(frames.length(), 3)
  for frame in frames {
    assert_eq(frame.name, Some("read"))
    assert_true(frame.is_method)
    assert_eq(frame.values[1].as_string(), Some("count"))
  }
}
