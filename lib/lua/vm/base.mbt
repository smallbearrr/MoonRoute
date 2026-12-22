// Ported from Lua 5.4.7 (MIT): lua/src/lbaselib.c, lua/src/lauxlib.c
//
// Copyright (C) 1994-2024 Lua.org, PUC-Rio.
//
// Permission is hereby granted, free of charge, to any person obtaining
// a copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to
// permit persons to whom the Software is furnished to do so, subject to
// the following conditions:
//
// The above copyright notice and this permission notice shall be
// included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
// IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
// TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

///|
fn State::open_base(self : State) -> Unit {
  self.set_global("_G", Table(self.global_table))
  self.set_global("_VERSION", Value::str("Lua 5.4"))
  self.register("type", (state, _) => {
    [Value::str(check_any(state, 1).type_name())]
  })
  self.register("tostring", (state, _) => {
    [String(state.tostring(check_any(state, 1)))]
  })
  self.register("tonumber", base_tonumber)
  self.set_global("print", Value::native("print", base_print))
  self.register("assert", base_assert)
  self.register("error", base_error)
  self.register("pcall", base_pcall)
  self.register("xpcall", base_xpcall)
  self.register("rawequal", (state, _) => {
    [Boolean(check_any(state, 1).raw_equal(check_any(state, 2)))]
  })
  self.register("rawget", (state, _) => {
    [check_table(state, 1).get(check_any(state, 2))]
  })
  self.register("rawset", base_rawset)
  self.register("rawlen", base_rawlen)
  self.register("getmetatable", base_getmetatable)
  self.register("setmetatable", base_setmetatable)
  let debug = Table::new()
  debug.set_str(
    "setmetatable",
    Value::native_reusable("debug.setmetatable", debug_setmetatable),
  )
  self.set_global("debug", Table(debug))
  self.set_global("next", self.next_iterator)
  self.register("pairs", base_pairs)
  self.register("ipairs", (state, _) => {
    [state.ipairs_iterator, check_any(state, 1), Integer(0L)]
  })
  self.register("select", base_select)
  self.register("collectgarbage", (_, args) => {
    [
      if argument(args, 0).raw_equal(String(b"count")) {
        Float(0.0)
      } else {
        Integer(0L)
      },
    ]
  })
  self.register("load", base_load)
}

///|
fn State::register(self : State, name : String, f : NativeFunction) -> Unit {
  self.set_global(name, Value::native_reusable(name, f))
}

///|
fn base_print(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  for at, value in args {
    let bytes = state.tostring(value)
    if at > 0 {
      state.write_stdout(b"\t")
    }
    state.write_stdout(bytes)
  }
  state.write_stdout(b"\n")
  []
}

///|
fn base_tonumber(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  if argument(args, 1) is Nil {
    return [state.tonumber(check_any(state, 1))]
  }
  let base = check_int(state, 2)
  guard argument(args, 0) is String(bytes) else {
    raise state.type_error(1, "string")
  }
  if base < 2L || base > 36L {
    raise state.argument_error(2, "base out of range")
  }
  [
    parse_integer_bytes(bytes, base.to_int())
    .map(number => Value::int(number))
    .unwrap_or(Nil),
  ]
}

///|
fn base_assert(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  if truthy(argument(args, 0)) {
    return args
  }
  ignore(check_any(state, 1))
  raise LuaError(args.get(1).unwrap_or(Value::str("assertion failed!")), "")
}

///|
fn base_error(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let level = opt_int(state, 2, 1L).to_int()
  let value = argument(args, 0)
  if value is String(bytes) && level > 0 {
    let prefix = state.location(state.calls.length() - level - 1)
    raise LuaError(String(@utf8.encode(prefix) + bytes), state.traceback())
  }
  raise LuaError(value, state.traceback())
}

///|
fn base_pcall(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let callable = check_any(state, 1)
  let result = state.call(callable, args[1:].to_owned()) catch {
    LuaError(value, _) => return [Boolean(false), value]
  }
  [Boolean(true), ..result]
}

///|
fn base_xpcall(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let handler = argument(args, 1)
  if !(handler is Function(_)) {
    raise state.type_error(2, "function")
  }
  let result = state.call(argument(args, 0), args[2:].to_owned()) catch {
    LuaError(value, _) => {
      let handled = state.call(handler, [value]) catch {
        _ => return [Boolean(false), Value::str("error in error handling")]
      }
      return [Boolean(false), argument(handled, 0)]
    }
  }
  [Boolean(true), ..result]
}

///|
fn base_rawset(
  state : State,
  _args : Array[Value],
) -> Array[Value] raise LuaError {
  let table = check_table(state, 1)
  let key = check_any(state, 2)
  let value = check_any(state, 3)
  table.set(key, value) catch {
    error => raise state.failure(error.message())
  }
  [Table(table)]
}

///|
fn base_rawlen(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  match argument(args, 0) {
    Table(table) => [Integer(table.len())]
    String(bytes) => [Integer(bytes.length().to_int64())]
    _ => raise state.type_error(1, "table or string")
  }
}

///|
fn base_getmetatable(
  state : State,
  _args : Array[Value],
) -> Array[Value] raise LuaError {
  match state.get_metatable(check_any(state, 1)) {
    Some(table) => {
      let protection = table.get_str("__metatable")
      [if protection is Nil { Table(table) } else { protection }]
    }
    None => [Nil]
  }
}

///|
fn base_setmetatable(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let table = check_table(state, 1)
  let metatable = match args.get(1) {
    Some(Table(meta)) => Some(meta)
    Some(Nil) => None
    _ => raise state.type_error(2, "nil or table")
  }
  if table.get_metatable() is Some(old) && !(old.get_str("__metatable") is Nil) {
    raise state.failure("cannot change a protected metatable")
  }
  table.set_metatable(metatable)
  [Table(table)]
}

///|
fn debug_setmetatable(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let target = check_any(state, 1)
  let metatable = match args.get(1) {
    Some(Table(meta)) => Some(meta)
    Some(Nil) => None
    _ => raise state.type_error(2, "nil or table")
  }
  match target {
    Table(table) => table.set_metatable(metatable)
    Userdata(data) => data.set_metatable(metatable)
    _ => raise state.type_error(1, "table or userdata")
  }
  [target]
}

///|
fn base_next(state : State, args : Array[Value]) -> Array[Value] raise LuaError {
  let table = check_table(state, 1)
  let next = table.next(argument(args, 1)) catch {
    error => raise state.failure(error.message())
  }
  match next {
    Some((key, value)) => [key, value]
    None => [Nil]
  }
}

///|
fn base_pairs(
  state : State,
  _args : Array[Value],
) -> Array[Value] raise LuaError {
  let value = check_any(state, 1)
  let handler = state.metafield(value, b"__pairs")
  if handler is Nil {
    return [state.next_iterator, value, Nil]
  }
  let results = state.call(handler, [value])
  [argument(results, 0), argument(results, 1), argument(results, 2)]
}

///|
fn ipairs_next(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  let index = Integer(check_int(state, 2) + 1L)
  let value = state.index(argument(args, 0), index)
  if value is Nil {
    [Nil]
  } else {
    [index, value]
  }
}

///|
fn base_select(
  state : State,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  if argument(args, 0) is String(bytes) && bytes.get(0) == Some(b'#') {
    return [Integer(args.length().to_int64() - 1L)]
  }
  let count = args.length().to_int64()
  let position = check_int(state, 1)
  let index = if position < 0L { count + position } else { position.min(count) }
  if index < 1L {
    raise state.argument_error(1, "index out of range")
  }
  args[index.to_int():].to_owned()
}

///|
fn base_load(state : State, args : Array[Value]) -> Array[Value] raise LuaError {
  let source = check_string(state, 1)
  let chunkname = @utf8.decode_lossy(opt_string(state, 2, source))
  let mode = opt_string(state, 3, b"bt")
  if source.get(0) == Some(b'\x1b') {
    let message = if has_load_mode(mode, b'b') {
      "binary chunks are not supported"
    } else {
      "attempt to load a binary chunk (mode is '\{@utf8.decode_lossy(mode)}')"
    }
    return [Nil, Value::str(message)]
  }
  if !has_load_mode(mode, b't') {
    return [
      Nil,
      Value::str(
        "attempt to load a text chunk (mode is '\{@utf8.decode_lossy(mode)}')",
      ),
    ]
  }
  let env = args.get(3).unwrap_or(Table(state.global_table))
  let loaded = state.load_environment(source, chunkname, env) catch {
    LuaError(message, _) => return [Nil, message]
  }
  [loaded]
}

///|
fn has_load_mode(mode : Bytes, requested : Byte) -> Bool {
  for byte in mode {
    if byte == b'\x00' {
      break
    }
    if byte == requested {
      return true
    }
  }
  false
}

///|
fn parse_integer_bytes(bytes : Bytes, base : Int32) -> Int64? {
  let mut start = 0
  let mut end = bytes.length()
  while start < end && base_space(bytes[start]) {
    start += 1
  }
  while end > start && base_space(bytes[end - 1]) {
    end -= 1
  }
  let mut negative = false
  if start < end && (bytes[start] == b'+' || bytes[start] == b'-') {
    negative = bytes[start] == b'-'
    start += 1
  }
  if start == end {
    return None
  }
  let mut number = 0UL
  for at = start; at < end; at = at + 1 {
    let digit = base_digit(bytes[at])
    if digit < 0 || digit >= base {
      return None
    }
    number = number * base.to_uint64() + digit.to_uint64()
  }
  Some((if negative { 0UL - number } else { number }).reinterpret_as_int64())
}

///|
fn base_space(byte : Byte) -> Bool {
  byte == b' ' ||
  byte == b'\f' ||
  byte == b'\n' ||
  byte == b'\r' ||
  byte == b'\t' ||
  byte == b'\x0b'
}

///|
fn base_digit(byte : Byte) -> Int32 {
  if byte >= b'0' && byte <= b'9' {
    byte.to_int() - b'0'.to_int()
  } else if byte >= b'a' && byte <= b'z' {
    byte.to_int() - b'a'.to_int() + 10
  } else if byte >= b'A' && byte <= b'Z' {
    byte.to_int() - b'A'.to_int() + 10
  } else {
    -1
  }
}
