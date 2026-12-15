// Ported from Lua 5.4.7 (MIT): lua/src/lauxlib.c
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
pub fn arg_error(
  state : State,
  index : Int32,
  message : String,
) -> Unit raise LuaError {
  raise state.argument_error(index, message)
}

///|
fn State::argument_error(
  self : State,
  index : Int32,
  message : String,
) -> LuaError {
  let frame = self.calls.get(self.calls.length() - 1)
  let name = frame.bind(item => item.name).unwrap_or("?")
  let visible_index = if frame is Some(item) && item.is_method {
    index - 1
  } else {
    index
  }
  if visible_index == 0 && index == 1 {
    self.failure("calling '\{name}' on bad self (\{message})")
  } else {
    self.failure("bad argument #\{visible_index} to '\{name}' (\{message})")
  }
}

///|
fn State::arg(self : State, index : Int32) -> Value? {
  self.calls
  .get(self.calls.length() - 1)
  .bind(item => item.values.get(index - 1))
}

///|
fn State::type_error(
  self : State,
  index : Int32,
  expected : String,
) -> LuaError {
  let actual = match self.arg(index) {
    Some(value) =>
      self.metafield(value, b"__name").as_string().unwrap_or(value.type_name())
    None => "no value"
  }
  self.argument_error(index, "\{expected} expected, got \{actual}")
}

///|
pub fn check_any(state : State, index : Int32) -> Value raise LuaError {
  match state.arg(index) {
    Some(value) => value
    None => raise state.argument_error(index, "value expected")
  }
}

///|
pub fn check_int(state : State, index : Int32) -> Int64 raise LuaError {
  let number = state.tonumber(state.arg(index).unwrap_or(Nil))
  if integer_value(number) is Some(integer) {
    return integer
  }
  if !(number is Nil) {
    raise state.argument_error(index, "number has no integer representation")
  }
  raise state.type_error(index, "number")
}

///|
pub fn check_number(state : State, index : Int32) -> Double raise LuaError {
  match numeric_value(state.tonumber(state.arg(index).unwrap_or(Nil))) {
    Some(number) => number
    None => raise state.type_error(index, "number")
  }
}

///|
pub fn check_string(state : State, index : Int32) -> Bytes raise LuaError {
  match string_or_number(state.arg(index).unwrap_or(Nil)) {
    Some(bytes) => bytes
    None => raise state.type_error(index, "string")
  }
}

///|
pub fn check_table(state : State, index : Int32) -> Table raise LuaError {
  match state.arg(index) {
    Some(Table(table)) => table
    _ => raise state.type_error(index, "table")
  }
}

///|
pub fn opt_int(
  state : State,
  index : Int32,
  default : Int64,
) -> Int64 raise LuaError {
  if state.arg(index).unwrap_or(Nil) is Nil {
    default
  } else {
    check_int(state, index)
  }
}

///|
pub fn opt_number(
  state : State,
  index : Int32,
  default : Double,
) -> Double raise LuaError {
  if state.arg(index).unwrap_or(Nil) is Nil {
    default
  } else {
    check_number(state, index)
  }
}

///|
pub fn opt_string(
  state : State,
  index : Int32,
  default : Bytes,
) -> Bytes raise LuaError {
  if state.arg(index).unwrap_or(Nil) is Nil {
    default
  } else {
    check_string(state, index)
  }
}
