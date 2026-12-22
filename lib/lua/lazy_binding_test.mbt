// MoonRoute infrastructure, no OSRM source.

///|
test "lazy and eager receivers share methods and resolve the first base path" {
  let state = @lua.new_state()
  let base : UserType[Counter] = UserType::new(state, "Base")
  let other : UserType[Counter] = UserType::new(state, "Base")
  base.property("count", x => x.count, setter=(x, v) => x.count = v)
  base.read_only("label", _ => "base")
  let retained = []
  base.method("add", (x, args) => {
    retained.push(args)
    x.count += args.int(1)
    [ToLua::to_lua(x.count)]
  })
  let left : UserType[CounterChild] = UserType::new(state, "Left")
  left.base(base, x => x.parent)
  left.read_only("label", _ => "left")
  let right : UserType[CounterChild] = UserType::new(state, "Right")
  let mut unused = 0
  let spare : Counter = { count: -1, name: None, time: 0.0, }
  right.base(base, _ => {
    unused += 1
    spare
  })
  right.read_only("label", _ => "right")
  let child : UserType[CounterChild] = UserType::new(state, "Child")
  child.base(left, x => x)
  child.base(right, x => x)
  child.base(left, x => x)
  let first : CounterChild = { parent: { count: 1, name: None, time: 0.0, }, }
  let second : CounterChild = { parent: { count: 9, name: None, time: 0.0, }, }
  let a = child.wrap_lazy(first)
  let b = child.wrap_lazy(second)
  let eager = child.wrap(first)
  assert_false(a.raw_equal(b))
  assert_eq(
    a.as_userdata().unwrap().payload(),
    b.as_userdata().unwrap().payload(),
  )
  assert_true((base.parameter().accepts)(a))
  assert_false((other.parameter().accepts)(a))
  let saved = state.index(a, Value::str("add"))
  assert_true(saved.raw_equal(state.index(eager, Value::str("add"))))
  let run = state.load(
    b"local a,b,f=...; a.count=4; return b.label,a:add(2),f(b,3),a.count", "@receivers.lua",
  )
  let result = state.call(run, [a, b, saved])
  assert_eq(result[0].as_string(), Some("left"))
  assert_eq(result[1:].map(x => x.as_int()), [Some(6L), Some(12L), Some(6L)])
  assert_true(physical_equal(base.unwrap(a), first.parent))
  first.parent = second.parent
  assert_true(physical_equal(base.unwrap(a), second.parent))
  assert_eq(state.call(saved, [a, Value::int(1L)])[0].as_int(), Some(13L))
  assert_eq(retained[0].int(1), 2)
  assert_eq(retained[1].int(1), 3)
  assert_eq(unused, 0)
  assert_true(state.protected_call(saved, [other.wrap_lazy(spare)]) is Err(_))
  assert_true(a.as_userdata().unwrap().metatable is None)
  assert_true(b.as_userdata().unwrap().metatable is None)
}

///|
test "reentrant getters retain host frames and honor changes on the next access" {
  let state = @lua.new_state()
  let binding : UserType[Int32] = UserType::new(state, "Box")
  let frames = []
  let parents = []
  let mut reads = 0
  let mut writes = 0
  let nested = state.load(b"local x=...; return x.n", "@nested.lua")
  binding.property(
    "n",
    x => {
      let stack = state.vm().calls
      let frame = stack.last().unwrap()
      frames.push(frame)
      parents.push(stack[stack.length() - 2])
      reads += 1
      let receiver = frame.values[0]
      let meta = state.vm().get_metatable(receiver).unwrap()
      let fields = Table::new()
      fields.set_str("n", Value::int(10L))
      meta.set_str("__index", Value::Table(fields))
      let n : Int32 = FromLua::from_lua(state.call(nested, [receiver])[0])
      x + n
    },
    setter=(_, _ : Int32) => {
      writes += 1
      frames.push(state.vm().calls.last().unwrap())
    },
  )
  let x = binding.wrap_lazy(5)
  let run = state.load(b"local x=...\nx.n=2\nreturn x.n,x.n", "@outer.lua")
  let result = state.call(run, [x])
  assert_eq(result.map(x => x.as_int()), [Some(15L), Some(10L)])
  assert_eq(reads, 1)
  assert_eq(writes, 1)
  ignore(state.call(run, [binding.wrap_lazy(8)]))
  assert_false(physical_equal(frames[0], frames[2]))
  assert_false(physical_equal(parents[0], parents[1]))
  assert_eq(parents[0].line, 3)
  assert_eq(frames[0].name, Some("Box.__newindex"))
  assert_eq(frames[0].values.length(), 3)
  assert_eq(frames[0].values[2].as_int(), Some(2L))
  assert_eq(frames[1].name, Some("Box.__index"))
  assert_eq(frames[1].values.length(), 2)
  for frame in frames[:2] {
    assert_true(frame.values[0].raw_equal(x))
    assert_eq(frame.values[1].as_string(), Some("n"))
    assert_false(frame.is_method)
    assert_eq(frame.chunk, None)
    assert_eq(frame.line, 0)
  }
  assert_true(state.vm().calls.is_empty())
}

///|
test "lazy sequences and maps preserve key types and metamethod observation" {
  let state = @lua.new_state()
  let binding : UserType[Array[Value]] = UserType::new(state, "Entries")
  binding.sequence(xs => xs.length(), (xs, i) => xs[i])
  binding.string_map(
    (xs, name) => if name == "" { xs[0] } else { Value::Nil },
    (xs, _, v) => xs[0] = v,
  )
  for deferred in [false, true] {
    let values = [Value::bool(false), Value::int(7L)]
    let x = if deferred {
      binding.wrap_lazy(values)
    } else {
      binding.wrap(values)
    }
    let script =
      #|local x = ...
      #|assert(x[''] == false and x[1] == false and x[2.0] == 7)
      #|assert(x[nil] == nil and x[false] == nil and x[1.5] == nil)
      #|assert(x[0] == nil and x[3] == nil and x['2'] == nil)
      #|x[''] = nil
      #|assert(x[''] == nil and x[1] == nil)
      #|x.prop = 8
      #|assert(#x == 2 and getmetatable(x) == 'Entries')
      #|local sum = 0
      #|for _, v in pairs(x) do sum = sum + v end
      #|return sum
    let run = state.load(@utf8.encode(script), "@entries.lua")
    assert_eq(state.call(run, [x])[0].as_int(), Some(15L))
    assert_eq(values[0].as_int(), Some(8L))
  }
}

///|
test "lazy callback errors and depth limits match the materialized call stack" {
  let state = @lua.new_state()
  let binding : UserType[Int32] = UserType::new(state, "Item")
  let inner = state.load(b"error('inner')", "@inner.lua")
  let mut calls = 0
  binding.read_only("boom", _ => {
    calls += 1
    state.call(inner, [])[0]
  })
  binding.property_raw("n", x => x, (_, value) => {
    calls += 1
    let _ : Int32 = @lua.from_lua_argument("n", 1, value)
  })
  binding.method0("get", n => [ToLua::to_lua(n)])
  let eager = binding.wrap(3)
  let deferred = binding.wrap_lazy(3)
  for
    (expr, depth) in [
      ("return x.boom", 10),
      ("x.n = false", 10),
      ("x.unknown = 1", 10),
      ("x.get = 1", 10),
      ("x[nil] = 1", 10),
      ("return x.boom", 2),
      ("return x.boom", 1),
      ("return x.get", 1),
      ("x.n = 1", 1),
    ] {
    let run = state.load(@utf8.encode("local x = ...\n" + expr), "@item.lua")
    state.set_max_call_depth(depth)
    let a = state.protected_call(run, [eager])
    let b = state.protected_call(run, [deferred])
    guard (a, b) is (Err(expected), Err(actual)) else { fail(expr) }
    assert_eq(actual.message(), expected.message(), msg=expr)
    assert_eq(@lua.error_trace(actual), @lua.error_trace(expected), msg=expr)
    assert_true(@lua.error_trace(actual).contains("item.lua:2"))
    assert_true(state.vm().calls.is_empty())
  }
  assert_eq(calls, 6)
  state.set_max_call_depth(20)
  let run = state.load(
    b"local x=...; local ok=pcall(function() return x.boom end); return ok,x:get()",
    "@caught.lua",
  )
  let values = state.call(run, [deferred])
  assert_eq(values[0].as_bool(), Some(false))
  assert_eq(values[1].as_int(), Some(3L))
  assert_eq(calls, 7)
}

///|
test "observed userdata respects replaced methods and removed extractors" {
  let state = @lua.new_state()
  let binding : UserType[Int32] = UserType::new(state, "Box")
  binding.read_only("n", x => x)
  binding.method0("get", x => [ToLua::to_lua(x)])
  let x = binding.wrap_lazy(5)
  let y = binding.wrap_lazy(8)
  let saved = state.index(x, Value::str("get"))
  let data = x.as_userdata().unwrap()
  let meta = data.get_metatable().unwrap()
  assert_true(physical_equal(meta, state.vm().get_metatable(x).unwrap()))
  let second = state.vm().get_metatable(y).unwrap()
  assert_false(physical_equal(meta, second))
  for key in ["__name", "__metatable"] {
    assert_eq(meta.get_str(key).as_string(), Some("Box"))
  }
  for key in ["__index", "__newindex"] {
    let f = meta.get_str(key)
    assert_true(f is Function(Native(_)))
    assert_false(f.raw_equal(second.get_str(key)))
    assert_true(f.raw_equal(data.get_metatable().unwrap().get_str(key)))
  }
  let get = meta.get_str("__index")
  assert_eq(state.call(get, [y, Value::str("n")])[0].as_int(), Some(5L))
  let redirect = Table::new()
  meta.set_str("__index", Value::Table(redirect))
  meta.set_str("__newindex", Value::Table(redirect))
  state.set_index(x, Value::str("n"), Value::bool(false))
  assert_eq(state.index(x, Value::str("n")).as_bool(), Some(false))
  for (key, value) in @lua.table_entries(meta) {
    if key is Function(_) {
      assert_true(value is Function(Native(_)))
      meta.set(key, Value::Nil)
    }
  }
  assert_false((binding.parameter().accepts)(x))
  assert_true(state.protected_call(saved, [x]) is Err(_))
  assert_eq(state.call(saved, [y])[0].as_int(), Some(8L))
  assert_true(physical_equal(meta, data.get_metatable().unwrap()))
}

///|
test "metatable replacement and removal cancel pending bindings" {
  let state = @lua.new_state()
  let binding : UserType[Int32] = UserType::new(state, "Box")
  binding.read_only("n", x => x)
  let run = state.load(b"local x=...; x.n=8; return x.n", "@replace.lua")
  let meta = state.do_string(
      b"local v; return {__index=function() return v end, __newindex=function(_,k,x) v=k..x end}",
      "@handlers.lua",
    )[0]
    .as_table()
    .unwrap()
  for observed in [false, true] {
    let x = binding.wrap_lazy(5)
    let data = x.as_userdata().unwrap()
    if observed {
      ignore(data.get_metatable())
    }
    data.set_metatable(Some(meta))
    assert_eq(state.call(run, [x])[0].as_string(), Some("n8"))
    assert_false((binding.parameter().accepts)(x))
    assert_true(physical_equal(data.get_metatable().unwrap(), meta))
    data.set_metatable(None)
    assert_true(state.protected_call(run, [x]) is Err(_))
    assert_true(data.get_metatable() is None)
  }
  let fresh = binding.wrap_lazy(9)
  fresh.as_userdata().unwrap().set_metatable(None)
  assert_false((binding.parameter().accepts)(fresh))
  assert_true(state.protected_call(run, [fresh]) is Err(_))
  let native = Value::userdata(@vm.Userdata::new("plain", 0UL, None))
  assert_false((binding.parameter().accepts)(native))
  assert_true(state.protected_call(run, [native]) is Err(_))
}

///|
test "debug metatable removal disables a fresh lazy binding" {
  let state = @lua.new_state()
  let binding : UserType[Int32] = UserType::new(state, "Box")
  binding.read_only("n", x => x)
  let x = binding.wrap_lazy(9)
  let run = state.load(
    b"local x=...; debug.setmetatable(x,nil); return x.n", "@debug-metatable.lua",
  )
  assert_true(state.protected_call(run, [x]) is Err(_))
  assert_false((binding.parameter().accepts)(x))
  assert_true(x.as_userdata().unwrap().get_metatable() is None)
}
