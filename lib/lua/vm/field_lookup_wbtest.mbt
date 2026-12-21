// MoonRoute infrastructure, no OSRM source.

///|
test "a displaced field cannot hide a reinserted key in an index chain" {
  let state = State::new()
  let fields = Table::new()
  fields.set_str("name", Integer(1L))
  let meta = Table::new()
  meta.set_str("__index", Table(fields))
  let receiver = Table::new()
  receiver.set_metatable(Some(meta))
  fn read() -> Int64? raise LuaError {
    state.index_bytes_operand(Table(receiver), b"name").as_integer()
  }
  assert_eq(read(), Some(1L))
  let old = fields.even_field
  assert_true(old >= 0)
  fields.set_str("name", Nil)
  // Reinsert at a new position with the original key still in the array.
  // Even a surviving hint to the tombstone must fall through.
  let next = fields.keys.length()
  fields.keys.push(String(b"name"))
  fields.values.push(RuntimeValue::integer(2L))
  fields.bind_slot(fields.string_positions, b"name", next)
  assert_eq(fields.even_field, -1)
  fields.even_field = old
  assert_eq(read(), Some(2L))
  assert_eq(fields.even_field, next)
  // A rebuild may publish the new position before erasing the old value.
  fields.values[old] = RuntimeValue::integer(3L)
  fields.bind_slot(fields.string_positions, b"name", old)
  assert_eq(read(), Some(3L))
  fields.set_str("name", Nil)
  assert_eq(read(), None)
  fields.set_str("name", Integer(4L))
  assert_eq(read(), Some(4L))
}

///|
test "slot hints verify receiver, bounds, key and current value" {
  let first = Table::new()
  first.set_str("name", Integer(1L))
  first.set_str("size", Integer(2L))
  let second = Table::new()
  second.set_str("size", Integer(3L))
  second.set_str("name", Integer(4L))
  for _ in 0..<2 {
    assert_eq(first.get_field_operand(b"name").as_integer(), Some(1L))
    assert_eq(second.get_field_operand(b"name").as_integer(), Some(4L))
  }
  first.even_field = first.keys.length()
  assert_eq(first.get_field_operand(b"name").as_integer(), Some(1L))
  first.even_field = first.string_positions.get(b"size").unwrap()
  assert_eq(first.get_field_operand(b"name").as_integer(), Some(1L))
  first.set_str("name", Boolean(false))
  assert_true(first.get_field_operand(b"name").to_value() is Boolean(false))
  assert_true(first.get_field_operand(b"absent").is_nil())
  first.set_str("absent", Integer(5L))
  assert_eq(first.get_field_operand(b"absent").as_integer(), Some(5L))
}

///|
test "method lookup follows live index handlers before evaluating arguments" {
  let state = State::new()
  let script =
    #|local log, obj, mt = "", {}, {}
    #|local function arg() log = log .. "a"; return 7 end
    #|local function call() return obj:read(arg()) end
    #|local function read(self, n)
    #|  assert(self == obj)
    #|  log = log .. "r"
    #|  return n, nil, false
    #|end
    #|rawset(obj, "read", read)
    #|call()
    #|setmetatable(obj, mt)
    #|mt.__index = function(self, key)
    #|  assert(self == obj and key == "read")
    #|  log = log .. "i"
    #|  return read
    #|end
    #|rawset(obj, "read", nil)
    #|call()
    #|local x, y, z = call()
    #|assert(x == 7 and y == nil and z == false)
    #|rawset(mt, "__index", function()
    #|  log = log .. "e"
    #|  error("bad getter", 0)
    #|end)
    #|local ok, message = pcall(call)
    #|assert(not ok and message == "bad getter")
    #|local fallback = {read = read}
    #|setmetatable(obj, {__index = fallback})
    #|call()
    #|fallback.read = function() return 9, 10 end
    #|local a, b = call()
    #|assert(a == 9 and b == 10)
    #|rawset(obj, "read", read)
    #|return log, call()
  let result = state.do_string(@utf8.encode(script), "=methods")
  assert_eq(result[0].as_string(), Some("ariariareara"))
  assert_eq(result.length(), 4)
  assert_eq(result[1].as_int(), Some(7L))
  assert_true(result[2] is Nil)
  assert_true(result[3] is Boolean(false))
}

///|
test "closures re-read the receiver and globals after environment changes" {
  let state = State::new()
  let script =
    #|local obj = {score = 2}
    #|local function read() return obj.score + factor end
    #|factor = 3
    #|local a = read()
    #|factor = 4
    #|local b = read()
    #|obj = {extra = true, score = 5}
    #|local c = read()
    #|_ENV = {other = true, factor = 7}
    #|local d = read()
    #|factor = 10
    #|return a, b, c, d, read()
  let result = state.do_string(@utf8.encode(script), "=globals")
  assert_eq(result.map(v => v.as_int()), [
    Some(5L),
    Some(6L),
    Some(9L),
    Some(12L),
    Some(15L),
  ])
}
