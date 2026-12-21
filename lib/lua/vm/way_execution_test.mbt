// MoonRoute infrastructure, no OSRM source.

///|
test "iterator keeps live table lookups, captures and extra loop variables" {
  let state = @vm.State::new()
  let script =
    #|local t, seen = {10, 20}, {}
    #|local original = ipairs
    #|for i, v, extra in ipairs(t) do
    #|  assert(extra == nil)
    #|  seen[i] = function() return i, v end
    #|  if i == 1 then
    #|    t[2] = 21
    #|    ipairs = function() return function() return nil end end
    #|  elseif i == 2 then
    #|    setmetatable(t, {__index = function(_, k) if k == 3 then return 32 end end})
    #|  elseif i == 3 then
    #|    setmetatable(t, nil)
    #|    t[4] = 43
    #|  end
    #|end
    #|for _ in ipairs(t) do error('replaced iterator ran') end
    #|local next_index = original(t)
    #|local sum = 0
    #|for k, v in next_index, {[0]=5, 6}, -1 do sum = sum + k + v end
    #|assert(sum == 12)
    #|assert(#seen == 4)
    #|for i, get in original(seen) do
    #|  local index, value = get()
    #|  assert(index == i and value == i * 11 - 1)
    #|end
  ignore(state.do_string(@utf8.encode(script), "=iterator"))
}

///|
test "field and method dispatch follow dynamic bindings and return counts" {
  let state = @vm.State::new()
  let calls = []
  state.set_global(
    "read",
    @vm.Value::native("read", (vm, args) => {
      let frame = vm.calls[vm.calls.length() - 1]
      calls.push((frame.name, frame.is_method, args.length()))
      [args[1], @vm.Value::int(7L)]
    }),
  )
  let script =
    #|local way = {key = 4, get = read}
    #|local function value() return way.key end
    #|local function pair(w) return w:get("tag") end
    #|local function first(w) local x = w:get("tag"); return x end
    #|assert(value() == 4 and first(way) == "tag")
    #|local a, b = pair(way)
    #|assert(a == "tag" and b == 7)
    #|way = setmetatable({}, {__index = function(_, k) return read(k) end})
    #|read = function(k) if k == "key" then return 9 end
    #|  return function(self, tag) return tag, self.key end
    #|end
    #|local c, d = pair(way)
    #|assert(value() == 9 and first(way) == "tag" and c == "tag" and d == 9)
    #|way.get = function() end
    #|assert(first(way) == nil)
  ignore(state.do_string(@utf8.encode(script), "=methods"))
  assert_eq(calls.length(), 2)
  for (name, is_method, count) in calls {
    assert_eq(name, Some("get"))
    assert_true(is_method)
    assert_eq(count, 2)
  }
}

///|
test "assignment failures report the statement after multiline native calls" {
  let state = @vm.State::new()
  let source =
    #|local target
    #|target.value =
    #|  tonumber('42')
  try {
    ignore(state.do_string(@utf8.encode(source), "@assignment.lua"))
    fail("expected invalid target")
  } catch {
    @vm.LuaError(value, trace) => {
      assert_eq(
        value.as_string(),
        Some("assignment.lua:2: attempt to index a nil value (local 'target')"),
      )
      assert_true(trace.contains("assignment.lua:2:"))
    }
    error => raise error
  }
  assert_eq(state.calls.length(), 0)
}

///|
test "list constructors preserve holes, expansion and mixed field ordering" {
  let state = @vm.State::new()
  let script =
    #|local calls = 0
    #|local function next_values()
    #|  calls = calls + 1
    #|  return calls, nil, 9
    #|end
    #|local function build(...) return {next_values(), nil, false, ...} end
    #|local list = build(next_values())
    #|assert(calls == 2 and #list == 4 and list[1] == 2 and list[2] == nil)
    #|assert(list[3] == false and list[4] == 1 and list[5] == nil and list[6] == 9)
    #|local empty = build()
    #|assert(#empty == 3 and empty[3] == false)
    #|local mixed = {3, [1] = 4, 5}
    #|assert(mixed[1] == 3 and mixed[2] == 5)
  ignore(state.do_string(@utf8.encode(script), "=constructors")) catch {
    error => fail(error.message())
  }
}
