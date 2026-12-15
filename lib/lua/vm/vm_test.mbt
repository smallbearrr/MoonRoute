// MoonRoute infrastructure, no OSRM source.

///|
fn test_argument(values : Array[Value], index : Int32) -> Value {
  values.get(index).unwrap_or(Value::nil())
}

///|
test "value constructors preserve Lua type names" {
  assert_eq(Value::nil().type_name(), "nil")
  assert_eq(Value::bool(true).type_name(), "boolean")
  assert_eq(Value::int(4L).type_name(), "number")
  assert_eq(Value::float(4.5).type_name(), "number")
  assert_eq(Value::str("text").type_name(), "string")
  assert_eq(Value::Table(Table::new()).type_name(), "table")
}

///|
test "table indexes normalize integer-valued floats" {
  let table = Table::new()
  table.set(Value::float(1.0), Value::str("one")) catch {
    _ => ()
  }
  assert_eq(table.get(Value::int(1L)).raw_equal(Value::str("one")), true)
  table.set(Value::int(2L), Value::int(9L)) catch {
    _ => ()
  }
  table.set(Value::int(2L), Value::nil()) catch {
    _ => ()
  }
  assert_eq(table.len(), 1L)
}

///|
test "interpreter evaluates assignments tables and loops" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local values = {2, 3}; local total = 0; for i = 1, #values do total = total + values[i] end; return total",
    ),
    "sample.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 1)
  assert_eq(result[0].raw_equal(Value::int(5L)), true)
}

///|
test "nested arithmetic preserves number kinds and metamethod order" {
  let state = State::new()
  let values = state.do_string(
    (
      #|local events = ''
      #|local object = setmetatable({}, {__add = function(_, n)
      #|  events = events .. '+'
      #|  return n * 2
      #|end})
      #|local function arg(label, value)
      #|  events = events .. label
      #|  return value
      #|end
      #|local value = (arg('l', object) + arg('r', 2.5)) * arg('m', 3)
      #|local overflow = (9223372036854775807 + 1) // -1
      #|local negative_zero = 1 / -(0.0 * 2)
      #|local exact = (9007199254740992 + 1) - 9007199254740992
      #|return events, value, overflow, negative_zero < 0, exact
    )
    |> @utf8.encode,
    "=nested arithmetic",
  )
  assert_eq(values[0].as_string(), Some("lr+m"))
  assert_eq(values[1].as_float(), Some(15.0))
  assert_eq(values[2].as_int(), Some(-9223372036854775807L - 1L))
  assert_eq(values[3].as_bool(), Some(true))
  assert_eq(values[4].as_int(), Some(1L))
}

///|
test "numeric loop counters preserve nested values, writes, and captures" {
  let state = State::new()
  let values = state.do_string(
    (
      #|local total, readers = 0, {}
      #|for outer = -3, -1 do
      #|  total = total + outer % 2 + outer // 2
      #|  for inner = 1, 2 do
      #|    readers[#readers + 1] = function() return inner, outer end
      #|  end
      #|  outer = 11
      #|  total = total + outer // 2
      #|end
      #|for f = -0.0, 0.5, 0.5 do
      #|  if f == 0 then assert(1 / f < 0) end
      #|end
      #|local nesting = 0
      #|for i = 1, 2 do
      #|  for j = 1, 2 do nesting = nesting + i % 3 + j % 3 end
      #|end
      #|local inner, outer = readers[1]()
      #|return total, inner, outer, nesting
    )
    |> @utf8.encode,
    "=numeric counters",
  )
  assert_eq(values.map(value => value.as_int()), [
    Some(13L),
    Some(1L),
    Some(11L),
    Some(12L),
  ])
}

///|
test "string and scalar table keys share the same traversal order" {
  let state = State::new()
  ignore(
    state.do_string(
      (
        #|local t = { first = 1, [false] = 2, last = 3 }
        #|assert(t['fir' .. 'st'] == 1)
        #|t['fir' .. 'st'] = nil
        #|local key, value = next(t, 'first')
        #|assert(key == false and value == 2)
        #|key, value = next(t, key)
        #|assert(key == 'last' and value == 3)
        #|assert(next(t, key) == nil)
      )
      |> @utf8.encode,
      "=mixed keys",
    ),
  )
}

///|
test "interpreter executes closures and protected calls" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local function make() local n = 0; return function() n = n + 1; return n end end; local f = make(); local ok, value = pcall(f); return ok, value, f()",
    ),
    "closure.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 3)
  assert_eq(result[0].raw_equal(Value::bool(true)), true)
  assert_eq(result[1].raw_equal(Value::int(1L)), true)
  assert_eq(result[2].raw_equal(Value::int(2L)), true)
}

///|
test "print writes through the output buffer" {
  let state = State::new()
  let _ = state.do_string(@utf8.encode("print('hello', 3)"), "output.lua")
  assert_eq(@utf8.decode(state.take_stdout()), "hello\t3\n")
}

///|
test "host callbacks retain output file and environment adapters" {
  let state = State::new()
  let output = @buffer.Buffer()
  state.set_stdout(fn(bytes) { output.write_bytesview(bytes) })
  state.set_stderr(fn(bytes) { output.write_bytesview(bytes) })
  state.set_file_reader(fn(path) {
    if path == "sample.lua" {
      Some(@utf8.encode("return 7"))
    } else {
      None
    }
  })
  state.set_getenv(fn(name) { if name == "MODE" { Some("fast") } else { None } })
  state.set_max_call_depth(17)
  let _ = state.do_string(@utf8.encode("print('out')"), "stdout.lua")
  state.write_stderr(@utf8.encode("err"))
  assert_eq(@utf8.decode(output.to_bytes()), "out\nerr")
  assert_eq(state.read_file("sample.lua"), Some(@utf8.encode("return 7")))
  assert_eq(state.read_file("missing.lua"), None)
  assert_eq(state.getenv("MODE"), Some("fast"))
  assert_eq(state.getenv("OTHER"), None)
  let result = state.do_string(
    @utf8.encode(
      "local function recurse() return 1 + recurse() end; return pcall(recurse)",
    ),
    "@callbacks.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::bool(false)), true)
  assert_eq(result[1].as_string(), Some("callbacks.lua:1: stack overflow"))
}

///|
test "tonumber accepts an explicit radix" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "return tonumber(' -ff ', 16), tonumber('110', 2), tonumber('2z', 16)",
    ),
    "radix.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 3)
  assert_eq(result[0].raw_equal(Value::int(-255L)), true)
  assert_eq(result[1].raw_equal(Value::int(6L)), true)
  assert_eq(result[2].raw_equal(Value::nil()), true)
}

///|
test "load runs a chunk in its supplied environment" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local f = assert(load('return answer', 'loaded.lua', 't', {answer = 42})); return f()",
    ),
    "load.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 1)
  assert_eq(result[0].raw_equal(Value::int(42L)), true)
}

///|
test "arithmetic and length operators dispatch metamethods" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local a = setmetatable({}, {__add = function() return 12 end, __len = function(x) return 7 end}); return a + 1, #a",
    ),
    "metatable.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::int(12L)), true)
  assert_eq(result[1].raw_equal(Value::int(7L)), true)
}

///|
test "Lua unary metamethod arity and equality dispatch" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local t = setmetatable({}, {__len = function(...) return select('#', ...) end, __unm = function(...) return select('#', ...) end, __bnot = function(...) return select('#', ...) end}); local left = setmetatable({}, {__eq = function() return true end}); local right = setmetatable({}, {__eq = function() return false end}); local left_false = setmetatable({}, {__eq = function() return false end}); local right_true = setmetatable({}, {__eq = function() return true end}); return #t, -t, ~t, left == right, left_false == right_true",
    ),
    "@meta_arity.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 5)
  assert_eq(result[0].raw_equal(Value::int(2L)), true)
  assert_eq(result[1].raw_equal(Value::int(2L)), true)
  assert_eq(result[2].raw_equal(Value::int(2L)), true)
  assert_eq(result[3].raw_equal(Value::bool(true)), true)
  assert_eq(result[4].raw_equal(Value::bool(false)), true)
}

///|
test "host functions can use argument validation helpers" {
  let state = State::new()
  let native = Value::native("host_number", fn(state, _args) {
    [Value::int(check_int(state, 1))]
  })
  state.set_global("host_number", native)
  let result = state.do_string(
    @utf8.encode("return host_number(23)"),
    "host.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 1)
  assert_eq(result[0].raw_equal(Value::int(23L)), true)
}

///|
test "host methods receive self before the user arguments" {
  let state = State::new()
  let method = Value::native("sample.run", fn(state, _args) {
    [Value::int(check_int(state, 2))]
  })
  let object = Table::new()
  object.set_str("run", method)
  state.set_global("sample", Value::Table(object))
  let result = state.do_string(
    @utf8.encode("return sample:run(31)"),
    "method.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 1)
  assert_eq(result[0].raw_equal(Value::int(31L)), true)
}

///|
test "table iteration remains valid when deleting current entries" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local t = {10, 20, 30}; local sum = 0; for k, v in pairs(t) do sum = sum + v; t[k] = nil end; return sum, next(t)",
    ),
    "delete_during_pairs.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::int(60L)), true)
  assert_eq(result[1].raw_equal(Value::nil()), true)
}

///|
test "integer keys remain unique across array table literal writes" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local t = {10, [1] = 20}; local key, value = next(t); return t[1], key, value, #t",
    ),
    "array_key.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 4)
  assert_eq(result[0].raw_equal(Value::int(10L)), true)
  assert_eq(result[1].raw_equal(Value::int(1L)), true)
  assert_eq(result[2].raw_equal(Value::int(10L)), true)
  assert_eq(result[3].raw_equal(Value::int(1L)), true)
}

///|
test "call and concat metamethods receive Lua arguments" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local t = setmetatable({}, {__call = function(self, x) return x + 2 end, __concat = function(a, b) return 'joined' end}); return t(5), 'x' .. t",
    ),
    "call_meta.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::int(7L)), true)
  assert_eq(result[1].as_string(), Some("joined"))
}

///|
test "userdata host contract supports properties methods and metamethods" {
  let state = State::new()
  let properties = Table::new()
  properties.set_str("score", Value::int(5L))
  let meta = Table::new()
  meta.set_str(
    "__index",
    Value::native("point.__index", fn(state, args) {
      let property = test_argument(args, 1).as_string().unwrap_or("")
      if property == "add" {
        [
          Value::native("Point.add", fn(inner_state, method_args) {
            let delta = check_int(inner_state, 2)
            let current = properties.get_str("score").as_int().unwrap_or(0L)
            properties.set_str("score", Value::int(current + delta))
            []
          }),
        ]
      } else {
        [properties.get(test_argument(args, 1))]
      }
    }),
  )
  meta.set_str(
    "__newindex",
    Value::native("point.__newindex", fn(_, args) {
      properties.set(test_argument(args, 1), test_argument(args, 2))
      []
    }),
  )
  meta.set_str(
    "__tostring",
    Value::native("point.__tostring", fn(_, _) { [Value::str("Point")] }),
  )
  meta.set_str(
    "__len",
    Value::native("point.__len", fn(_, _) { [Value::int(3L)] }),
  )
  meta.set_str(
    "__call",
    Value::native("point.__call", fn(_, args) { [test_argument(args, 1)] }),
  )
  meta.set_str(
    "__pairs",
    Value::native("point.__pairs", fn(_, args) {
      let iterator = Value::native("point iterator", fn(_, iter_args) {
        match properties.next(test_argument(iter_args, 1)) {
          Some((key, value)) => [key, value]
          None => [Value::nil()]
        }
      })
      [iterator, test_argument(args, 0), Value::nil()]
    }),
  )
  let object = Value::userdata(Userdata::new("Point", 1UL, Some(meta)))
  state.set_global("point", object)
  let result = state.do_string(
    @utf8.encode(
      "point.score = 8; point:add(4); local total = 0; for k, v in pairs(point) do total = total + v end; return point.score, #point, tostring(point), point(21), total",
    ),
    "userdata.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 5)
  assert_eq(result[0].raw_equal(Value::int(12L)), true)
  assert_eq(result[1].raw_equal(Value::int(3L)), true)
  assert_eq(result[2].as_string(), Some("Point"))
  assert_eq(result[3].raw_equal(Value::int(21L)), true)
  assert_eq(result[4].raw_equal(Value::int(12L)), true)
}

///|
test "goto can repeat a loop body as continue" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local i = 0; local sum = 0; while i < 5 do i = i + 1; if i % 2 == 0 then goto continue end; sum = sum + i; ::continue:: end; return sum",
    ),
    "continue.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 1)
  assert_eq(result[0].raw_equal(Value::int(9L)), true)
}

///|
test "tail calls preserve multiple values and stack overflow is catchable" {
  let state = State::new()
  state.set_max_call_depth(24)
  let result = state.do_string(
    @utf8.encode(
      "local function values() return 4, 5 end; local function pass() return values() end; local ok, message = pcall(function() local function recurse() return 1 + recurse() end; recurse() end); local a, b = pass(); return ok, message, a, b",
    ),
    "calls.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 4)
  assert_eq(result[0].raw_equal(Value::bool(false)), true)
  assert_eq(
    result[1].as_string(),
    Some("[string \"calls.lua\"]:1: stack overflow"),
  )
  assert_eq(result[2].raw_equal(Value::int(4L)), true)
  assert_eq(result[3].raw_equal(Value::int(5L)), true)
}

///|
test "setmetatable rejects invalid and protected metatables" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local ok, message = pcall(setmetatable, {}, 1); local t = setmetatable({}, {__metatable = 'locked'}); local changed, protected = pcall(setmetatable, t, {}); return ok, message, changed, protected",
    ),
    "protected_meta.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 4)
  assert_eq(result[0].raw_equal(Value::bool(false)), true)
  assert_eq(
    result[1].as_string(),
    Some(
      "bad argument #2 to 'setmetatable' (nil or table expected, got number)",
    ),
  )
  assert_eq(result[2].raw_equal(Value::bool(false)), true)
  assert_eq(result[3].as_string(), Some("cannot change a protected metatable"))
}

///|
test "table array fields are evaluated before following keyed fields" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local count = 0; local t = {(function() count = count + 1; return count end)(), key = count}; return t.key, count",
    ),
    "field_order.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::int(1L)), true)
  assert_eq(result[1].raw_equal(Value::int(1L)), true)
}

///|
test "double formatting rounds decimal ties to even" {
  assert_eq(format_double(2.25, 'f', 1, false), "2.2")
  assert_eq(format_double(2.75, 'f', 1, false), "2.8")
  assert_eq(format_double(0.5, 'f', 0, false), "0")
  assert_eq(format_double(1.5, 'f', 0, false), "2")
  assert_eq(format_double(0.0001, 'g', 3, false), "0.0001")
  assert_eq(format_double(1.0e20, 'g', 6, false), "1e+20")
  assert_eq(format_double(0.0, 'g', 14, false), "0")
  assert_eq(format_double(-0.0, 'g', 14, false), "-0")
}

///|
test "error adds the source position before pcall returns it" {
  let state = State::new()
  let result = state.do_string(
    @utf8.encode(
      "local ok, message = pcall(function() error('stop') end); return ok, message",
    ),
    "@error_case.lua",
  ) catch {
    _ => []
  }
  assert_eq(result.length(), 2)
  assert_eq(result[0].raw_equal(Value::bool(false)), true)
  assert_eq(result[1].as_string(), Some("error_case.lua:1: stop"))
}

///|
test "qualified native errors use field names for method calls" {
  let state = State::new()
  let direct = Value::native("string.char", fn(inner_state, _args) {
    arg_error(inner_state, 1, "value out of range")
    []
  })
  let method = Value::native("string.rep", fn(inner_state, _args) {
    arg_error(inner_state, 2, "number expected, got no value")
    []
  })
  let object = Table::new()
  object.set_str("rep", method)
  let string_library = Table::new()
  string_library.set_str("char", direct)
  state.set_global("string", Value::Table(string_library))
  state.set_global("object", Value::Table(object))
  let direct_result = state.do_string(
    @utf8.encode(
      "local ok, message = pcall(string.char, 256); return ok, message",
    ),
    "native_error.lua",
  ) catch {
    _ => []
  }
  assert_eq(direct_result[0].raw_equal(Value::bool(false)), true)
  assert_eq(
    direct_result[1].as_string(),
    Some("bad argument #1 to 'string.char' (value out of range)"),
  )
  let method_result = state.do_string(
    @utf8.encode(
      "local ok, message = pcall(function() return object:rep() end); return ok, message",
    ),
    "method_error.lua",
  ) catch {
    _ => []
  }
  assert_eq(method_result[0].raw_equal(Value::bool(false)), true)
  assert_eq(
    method_result[1].as_string(),
    Some(
      "[string \"method_error.lua\"]:1: bad argument #1 to 'rep' (number expected, got no value)",
    ),
  )
}
