// Ported from Lua 5.4.7 (MIT): lua/src/ltablib.c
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
fn table_sort(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let target = @vm.check_any(state, 1)
  check_table_access(state, target, 1, true, true, true)
  let length = table_length(state, target)
  if length > 1L {
    if length >= 2147483647L {
      @vm.arg_error(state, 1, "array too big")
    }
    let comparator = args.get(1).unwrap_or(@vm.Value::nil())
    if !(comparator is @vm.Value::Nil || comparator is @vm.Value::Function(_)) {
      @vm.arg_error(
        state,
        2,
        "function expected, got \{comparator.type_name()}",
      )
    }
    table_auxsort(state, target, comparator, 1L, length)
  }
  []
}

///|
fn check_table_access(
  state : @vm.State,
  target : @vm.Value,
  argument : Int32,
  read : Bool,
  write : Bool,
  length : Bool,
) -> Unit raise @vm.LuaError {
  if target is @vm.Value::Table(_) {
    return
  }
  if state.get_metatable(target) is Some(meta) &&
    (!read || !(meta.get_str("__index") is @vm.Value::Nil)) &&
    (!write || !(meta.get_str("__newindex") is @vm.Value::Nil)) &&
    (!length || !(meta.get_str("__len") is @vm.Value::Nil)) {
    return
  }
  @vm.arg_error(state, argument, "table expected, got \{target.type_name()}")
}

///|
fn table_length(
  state : @vm.State,
  target : @vm.Value,
) -> Int64 raise @vm.LuaError {
  match state.len(target) {
    @vm.Value::Integer(length) => length
    @vm.Value::Float(length) if length >= -9223372036854775808.0 &&
      length < 9223372036854775808.0 &&
      length.trunc() == length => length.to_int64()
    _ =>
      raise @vm.LuaError(@vm.Value::str("object length is not an integer"), "")
  }
}

///|
fn table_sort_less(
  state : @vm.State,
  comparator : @vm.Value,
  left : @vm.Value,
  right : @vm.Value,
) -> Bool raise @vm.LuaError {
  if comparator is @vm.Value::Nil {
    state.less_than(left, right)
  } else {
    lua_truthy(
      state.call(comparator, [left, right]).get(0).unwrap_or(@vm.Value::nil()),
    )
  }
}

///|
fn table_auxsort(
  state : @vm.State,
  target : @vm.Value,
  comparator : @vm.Value,
  lower : Int64,
  upper : Int64,
) -> Unit raise @vm.LuaError {
  let mut lo = lower
  let mut up = upper
  while lo < up {
    let first = state.index(target, @vm.Value::int(lo))
    let last = state.index(target, @vm.Value::int(up))
    if table_sort_less(state, comparator, last, first) {
      state.set_index(target, @vm.Value::int(lo), last)
      state.set_index(target, @vm.Value::int(up), first)
    }
    if up - lo == 1L {
      return
    }
    let middle = (lo + up) / 2L
    let center = state.index(target, @vm.Value::int(middle))
    let first = state.index(target, @vm.Value::int(lo))
    if table_sort_less(state, comparator, center, first) {
      state.set_index(target, @vm.Value::int(middle), first)
      state.set_index(target, @vm.Value::int(lo), center)
    } else {
      let last = state.index(target, @vm.Value::int(up))
      if table_sort_less(state, comparator, last, center) {
        state.set_index(target, @vm.Value::int(middle), last)
        state.set_index(target, @vm.Value::int(up), center)
      }
    }
    if up - lo == 2L {
      return
    }
    let pivot = state.index(target, @vm.Value::int(middle))
    let before_last = state.index(target, @vm.Value::int(up - 1L))
    state.set_index(target, @vm.Value::int(middle), before_last)
    state.set_index(target, @vm.Value::int(up - 1L), pivot)
    let position = table_partition(state, target, comparator, lo, up, pivot)
    if position - lo < up - position {
      table_auxsort(state, target, comparator, lo, position - 1L)
      lo = position + 1L
    } else {
      table_auxsort(state, target, comparator, position + 1L, up)
      up = position - 1L
    }
  }
}

///|
fn table_partition(
  state : @vm.State,
  target : @vm.Value,
  comparator : @vm.Value,
  lo : Int64,
  up : Int64,
  pivot : @vm.Value,
) -> Int64 raise @vm.LuaError {
  let mut i = lo
  let mut j = up - 1L
  while true {
    i = i + 1L
    let mut left = state.index(target, @vm.Value::int(i))
    while table_sort_less(state, comparator, left, pivot) {
      if i == up - 1L {
        raise @vm.LuaError(
          @vm.Value::str("invalid order function for sorting"),
          "",
        )
      }
      i = i + 1L
      left = state.index(target, @vm.Value::int(i))
    }
    j = j - 1L
    let mut right = state.index(target, @vm.Value::int(j))
    while table_sort_less(state, comparator, pivot, right) {
      if j < i {
        raise @vm.LuaError(
          @vm.Value::str("invalid order function for sorting"),
          "",
        )
      }
      j = j - 1L
      right = state.index(target, @vm.Value::int(j))
    }
    if j < i {
      state.set_index(target, @vm.Value::int(up - 1L), left)
      state.set_index(target, @vm.Value::int(i), pivot)
      return i
    }
    state.set_index(target, @vm.Value::int(i), right)
    state.set_index(target, @vm.Value::int(j), left)
  } nobreak {
    abort("unreachable partition exit")
  }
}
