// Ported from Lua 5.4.7 (MIT): lua/src/lstrlib.c, lua/src/ltablib.c, lua/src/lmathlib.c, lua/src/loslib.c, lua/src/liolib.c, lua/src/loadlib.c, lua/src/lbaselib.c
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
pub fn open_string(state : @vm.State) -> Unit {
  let library = @vm.Table::new()
  library.set_str("len", @vm.Value::native_reusable("string.len", string_len))
  library.set_str("sub", @vm.Value::native_reusable("string.sub", string_sub))
  library.set_str(
    "upper",
    @vm.Value::native_reusable("string.upper", string_upper),
  )
  library.set_str(
    "lower",
    @vm.Value::native_reusable("string.lower", string_lower),
  )
  library.set_str(
    "reverse",
    @vm.Value::native_reusable("string.reverse", string_reverse),
  )
  library.set_str("rep", @vm.Value::native_reusable("string.rep", string_rep))
  library.set_str(
    "byte",
    @vm.Value::native_reusable("string.byte", string_byte),
  )
  library.set_str(
    "char",
    @vm.Value::native_reusable("string.char", string_char),
  )
  library.set_str(
    "format",
    @vm.Value::native_reusable("string.format", string_format),
  )
  library.set_str(
    "find",
    @vm.Value::native_reusable("string.find", string_find),
  )
  library.set_str(
    "match",
    @vm.Value::native_reusable("string.match", string_match),
  )
  library.set_str(
    "gmatch",
    @vm.Value::native_reusable("string.gmatch", string_gmatch),
  )
  library.set_str(
    "gsub",
    @vm.Value::native_reusable("string.gsub", string_gsub),
  )
  let metatable = @vm.Table::new()
  metatable.set_str("__index", @vm.Value::Table(library))
  metatable.set_str(
    "__add",
    @vm.Value::native_reusable("string add", string_arith_add),
  )
  metatable.set_str(
    "__sub",
    @vm.Value::native_reusable("string sub", string_arith_sub),
  )
  metatable.set_str(
    "__mul",
    @vm.Value::native_reusable("string mul", string_arith_mul),
  )
  metatable.set_str(
    "__div",
    @vm.Value::native_reusable("string div", string_arith_div),
  )
  metatable.set_str(
    "__idiv",
    @vm.Value::native_reusable("string idiv", string_arith_idiv),
  )
  metatable.set_str(
    "__mod",
    @vm.Value::native_reusable("string mod", string_arith_mod),
  )
  metatable.set_str(
    "__pow",
    @vm.Value::native_reusable("string pow", string_arith_pow),
  )
  metatable.set_str(
    "__unm",
    @vm.Value::native_reusable("string unm", string_arith_unm),
  )
  state.set_string_metatable(Some(metatable))
  register_library(state, "string", library)
}

///|
pub fn open_table(state : @vm.State) -> Unit {
  let library = @vm.Table::new()
  library.set_str(
    "insert",
    @vm.Value::native_reusable("table.insert", table_insert),
  )
  library.set_str(
    "remove",
    @vm.Value::native_reusable("table.remove", table_remove),
  )
  library.set_str(
    "concat",
    @vm.Value::native_reusable("table.concat", table_concat),
  )
  library.set_str(
    "unpack",
    @vm.Value::native_reusable("table.unpack", table_unpack),
  )
  library.set_str("pack", @vm.Value::native_reusable("table.pack", table_pack))
  library.set_str("move", @vm.Value::native_reusable("table.move", table_move))
  library.set_str("sort", @vm.Value::native_reusable("table.sort", table_sort))
  register_library(state, "table", library)
}

///|
pub fn open_math(state : @vm.State) -> Unit {
  let library = @vm.Table::new()
  library.set_str("abs", @vm.Value::native_reusable("math.abs", math_abs))
  library.set_str("ceil", @vm.Value::native_reusable("math.ceil", math_ceil))
  library.set_str("floor", @vm.Value::native_reusable("math.floor", math_floor))
  library.set_str("exp", @vm.Value::native_reusable("math.exp", math_exp))
  library.set_str("log", @vm.Value::native_reusable("math.log", math_log))
  library.set_str("sqrt", @vm.Value::native_reusable("math.sqrt", math_sqrt))
  library.set_str("sin", @vm.Value::native_reusable("math.sin", math_sin))
  library.set_str("cos", @vm.Value::native_reusable("math.cos", math_cos))
  library.set_str("tan", @vm.Value::native_reusable("math.tan", math_tan))
  library.set_str("asin", @vm.Value::native_reusable("math.asin", math_asin))
  library.set_str("acos", @vm.Value::native_reusable("math.acos", math_acos))
  library.set_str("atan", @vm.Value::native_reusable("math.atan", math_atan))
  library.set_str("fmod", @vm.Value::native_reusable("math.fmod", math_fmod))
  library.set_str("modf", @vm.Value::native_reusable("math.modf", math_modf))
  library.set_str(
    "tointeger",
    @vm.Value::native_reusable("math.tointeger", math_tointeger),
  )
  library.set_str("type", @vm.Value::native_reusable("math.type", math_type))
  library.set_str("ult", @vm.Value::native_reusable("math.ult", math_ult))
  library.set_str("min", @vm.Value::native_reusable("math.min", math_min))
  library.set_str("max", @vm.Value::native_reusable("math.max", math_max))
  library.set_str("pi", @vm.Value::float(3.141592653589793))
  library.set_str("huge", @vm.Value::float(1.0 / 0.0))
  library.set_str("maxinteger", @vm.Value::int(9223372036854775807L))
  library.set_str("mininteger", @vm.Value::int(-9223372036854775808L))
  register_library(state, "math", library)
}

///|
pub fn open_os(state : @vm.State) -> Unit {
  let library = @vm.Table::new()
  library.set_str("getenv", @vm.Value::native("os.getenv", os_getenv))
  register_library(state, "os", library)
}

///|
pub fn open_io(state : @vm.State) -> Unit {
  let library = @vm.Table::new()
  let file_meta = @vm.Table::new()
  file_meta.set_str("write", @vm.Value::native("write", io_file_write))
  file_meta.set_str("flush", @vm.Value::native("flush", io_flush))
  file_meta.set_str("__index", @vm.Value::Table(file_meta))
  file_meta.set_str(
    "__tostring",
    @vm.Value::native("file tostring", io_tostring),
  )
  let stdout = @vm.Value::userdata(
    @vm.Userdata::new("file", 1UL, Some(file_meta)),
  )
  let stderr = @vm.Value::userdata(
    @vm.Userdata::new("file", 2UL, Some(file_meta)),
  )
  library.set_str("stdout", stdout)
  library.set_str("stderr", stderr)
  library.set_str("write", @vm.Value::native("io.write", io_write))
  register_library(state, "io", library)
}

///|
pub fn open_package(state : @vm.State) -> Unit {
  open_package_library(state)
}

///|
pub fn open_all(state : @vm.State) -> Unit {
  open_string(state)
  open_table(state)
  open_math(state)
  open_os(state)
  open_io(state)
  open_package(state)
}

///|
fn string_len(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::int(@vm.check_string(state, 1).length().to_int64())]
}

///|
fn string_sub(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let bytes = @vm.check_string(state, 1)
  let size = bytes.length().to_int64()
  let first = @vm.check_int(state, 2)
  let last = @vm.opt_int(state, 3, -1L)
  let first = if first < 0L { size + first + 1L } else { first }
  let last = if last < 0L { size + last + 1L } else { last }
  let start = (first.max(1L) - 1L).min(size)
  let end = last.max(0L).min(size)
  if start >= end {
    [@vm.Value::bytes(b"")]
  } else {
    [@vm.Value::bytes(bytes[start.to_int():end.to_int()].to_owned())]
  }
}

///|
fn string_upper(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::bytes(map_ascii_case(@vm.check_string(state, 1), true))]
}

///|
fn string_lower(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::bytes(map_ascii_case(@vm.check_string(state, 1), false))]
}

///|
fn map_ascii_case(bytes : Bytes, upper : Bool) -> Bytes {
  let out = @buffer.Buffer()
  for byte in bytes {
    let value = byte.to_int()
    let mapped = if upper && value >= 97 && value <= 122 {
      (value - 32).to_byte()
    } else if !upper && value >= 65 && value <= 90 {
      (value + 32).to_byte()
    } else {
      byte
    }
    out.write_byte(mapped)
  }
  out.to_bytes()
}

///|
fn string_reverse(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let bytes = @vm.check_string(state, 1)
  let out = @buffer.Buffer()
  for at = bytes.length() - 1; at >= 0; at = at - 1 {
    out.write_byte(bytes[at])
  }
  [@vm.Value::bytes(out.to_bytes())]
}

///|
fn string_rep(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let bytes = @vm.check_string(state, 1)
  let count = @vm.check_int(state, 2)
  let separator = @vm.opt_string(state, 3, b"")
  if count <= 0L || bytes.length() == 0 {
    return [@vm.Value::bytes(b"")]
  }
  let byte_count = bytes.length().to_int64()
  let separator_count = separator.length().to_int64()
  let maximum_size = 2147483647L
  if count > maximum_size / byte_count ||
    (
      count > 1L &&
      separator_count > (maximum_size - byte_count * count) / (count - 1L)
    ) {
    raise @vm.LuaError(@vm.Value::str("resulting string too large"), "")
  }
  let out = @buffer.Buffer()
  for index = 0L; index < count; index = index + 1L {
    if index > 0L {
      out.write_bytesview(separator)
    }
    out.write_bytesview(bytes)
  }
  [@vm.Value::bytes(out.to_bytes())]
}

///|
fn string_byte(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let bytes = @vm.check_string(state, 1)
  let size = bytes.length().to_int64()
  let first = @vm.opt_int(state, 2, 1L)
  let last = @vm.opt_int(state, 3, first)
  let first = if first < 0L { size + first + 1L } else { first }
  let last = if last < 0L { size + last + 1L } else { last }
  let start = first.max(1L)
  let end = last.min(size)
  if start > end {
    return []
  }
  let result : Array[@vm.Value] = []
  for at = start; at <= end; at = at + 1L {
    result.push(
      @vm.Value::int(bytes[(at - 1L).to_int()].to_uint16().to_int64()),
    )
  }
  result
}

///|
fn string_char(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let out = @buffer.Buffer()
  for index, _ in args {
    let value = @vm.check_int(state, index + 1)
    if value < 0L || value > 255L {
      @vm.arg_error(state, index + 1, "value out of range")
    }
    out.write_byte(value.to_byte())
  }
  [@vm.Value::bytes(out.to_bytes())]
}

///|
fn table_insert(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  if args.length() != 2 && args.length() != 3 {
    raise @vm.LuaError(
      @vm.Value::str("wrong number of arguments to 'insert'"),
      "",
    )
  }
  let target = @vm.Value::Table(@vm.check_table(state, 1))
  let length = state.len(target).as_int().unwrap_or(0L)
  let (position, value) = if args.length() == 2 {
    (length + 1L, args[1])
  } else {
    (@vm.check_int(state, 2), args[2])
  }
  if position < 1L || position > length + 1L {
    @vm.arg_error(state, 2, "position out of bounds")
  }
  let mut at = length
  while at >= position {
    let item = state.index(target, @vm.Value::int(at))
    state.set_index(target, @vm.Value::int(at + 1L), item)
    at = at - 1L
  }
  state.set_index(target, @vm.Value::int(position), value)
  []
}

///|
fn table_remove(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let target = @vm.Value::Table(@vm.check_table(state, 1))
  let length = state.len(target).as_int().unwrap_or(0L)
  let position = @vm.opt_int(state, 2, length)
  if position == length + 1L {
    return [@vm.Value::nil()]
  }
  if position != length && (position < 1L || position > length) {
    @vm.arg_error(state, 2, "position out of bounds")
  }
  let removed = state.index(target, @vm.Value::int(position))
  let mut at = position
  while at < length {
    let item = state.index(target, @vm.Value::int(at + 1L))
    state.set_index(target, @vm.Value::int(at), item)
    at = at + 1L
  }
  state.set_index(target, @vm.Value::int(length), @vm.Value::nil())
  [removed]
}

///|
fn table_concat(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let target = @vm.Value::Table(@vm.check_table(state, 1))
  let separator = @vm.opt_string(state, 2, b"")
  let length = state.len(target).as_int().unwrap_or(0L)
  let first = @vm.opt_int(state, 3, 1L)
  let last = @vm.opt_int(state, 4, length)
  let out = @buffer.Buffer()
  let mut at = first
  while at <= last {
    if at > first {
      out.write_bytesview(separator)
    }
    let value = state.index(target, @vm.Value::int(at))
    match value {
      @vm.Value::String(bytes) => out.write_bytesview(bytes)
      @vm.Value::Integer(_) | @vm.Value::Float(_) =>
        out.write_bytesview(state.tostring(value))
      _ =>
        raise @vm.LuaError(
          @vm.Value::str(
            "invalid value (\{value.type_name()}) at index \{at} in table for 'concat'",
          ),
          "",
        )
    }
    at = at + 1L
  }
  [@vm.Value::bytes(out.to_bytes())]
}

///|
fn table_unpack(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let target = @vm.Value::Table(@vm.check_table(state, 1))
  let first = @vm.opt_int(state, 2, 1L)
  let last = @vm.opt_int(state, 3, state.len(target).as_int().unwrap_or(0L))
  if last < first {
    return []
  }
  if last - first > 1000000L {
    @vm.arg_error(state, 1, "too many results to unpack")
  }
  let result = []
  for at = first; at <= last; at = at + 1L {
    result.push(state.index(target, @vm.Value::int(at)))
  }
  result
}

///|
fn table_pack(
  _state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let target = @vm.Table::new()
  target.set_str("n", @vm.Value::int(args.length().to_int64()))
  for index, value in args {
    ignore(target.set(@vm.Value::int(index.to_int64() + 1L), value))
  }
  [@vm.Value::Table(target)]
}

///|
fn math_abs(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let value = @vm.check_any(state, 1)
  match state.tonumber(value) {
    @vm.Value::Integer(integer) =>
      [
        @vm.Value::int(
          if integer < 0L && integer != -9223372036854775808L {
            -integer
          } else {
            integer
          },
        ),
      ]
    @vm.Value::Float(number) => [@vm.Value::float(number.abs())]
    _ => {
      @vm.arg_error(state, 1, "number expected")
      []
    }
  }
}

///|
fn math_ceil(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  math_round(state, args, true)
}

///|
fn math_floor(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  math_round(state, args, false)
}

///|
fn math_round(
  state : @vm.State,
  args : Array[@vm.Value],
  ceiling : Bool,
) -> Array[@vm.Value] raise @vm.LuaError {
  let value = args.get(0).unwrap_or(@vm.Value::nil())
  if value is @vm.Value::Integer(_) {
    return [value]
  }
  let number = @vm.check_number(state, 1)
  match state.tonumber(value) {
    @vm.Value::Integer(integer) => return [@vm.Value::int(integer)]
    _ => ()
  }
  let rounded = if ceiling { number.ceil() } else { number.floor() }
  if rounded >= -9223372036854775808.0 && rounded < 9223372036854775808.0 {
    [@vm.Value::int(rounded.to_int64())]
  } else {
    [@vm.Value::float(rounded)]
  }
}

///|
fn math_exp(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.exp(@vm.check_number(state, 1)))]
}

///|
fn math_log(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let value = @vm.check_number(state, 1)
  let base = @vm.opt_number(state, 2, 0.0)
  let result = if base == 2.0 {
    @math.log2(value)
  } else if base == 10.0 {
    @math.log10(value)
  } else if base == 0.0 {
    @math.ln(value)
  } else {
    @math.ln(value) / @math.ln(base)
  }
  [@vm.Value::float(result)]
}

///|
fn math_sqrt(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@vm.check_number(state, 1).sqrt())]
}

///|
fn math_sin(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.sin(@vm.check_number(state, 1)))]
}

///|
fn math_cos(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.cos(@vm.check_number(state, 1)))]
}

///|
fn math_tan(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.tan(@vm.check_number(state, 1)))]
}

///|
fn math_asin(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.asin(@vm.check_number(state, 1)))]
}

///|
fn math_acos(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::float(@math.acos(@vm.check_number(state, 1)))]
}

///|
fn math_atan(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let y = @vm.check_number(state, 1)
  let x = @vm.opt_number(state, 2, 1.0)
  [@vm.Value::float(@math.atan2(y, x))]
}

///|
fn math_min(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  math_extreme(state, args, false)
}

///|
fn math_max(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  math_extreme(state, args, true)
}

///|
fn math_extreme(
  state : @vm.State,
  args : Array[@vm.Value],
  maximum : Bool,
) -> Array[@vm.Value] raise @vm.LuaError {
  if args.length() == 0 {
    @vm.arg_error(state, 1, "value expected")
  }
  let mut selected = args[0]
  ignore(@vm.check_number(state, 1))
  let mut selected_numeric = state.tonumber(selected)
  for index = 1; index < args.length(); index = index + 1 {
    ignore(@vm.check_number(state, index + 1))
    let candidate_numeric = state.tonumber(args[index])
    let is_better = if maximum {
      state.less_than(selected_numeric, candidate_numeric)
    } else {
      state.less_than(candidate_numeric, selected_numeric)
    }
    if is_better {
      selected = args[index]
      selected_numeric = candidate_numeric
    }
  }
  [selected]
}

///|
fn os_getenv(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let name = @utf8.decode_lossy(@vm.check_string(state, 1))
  [state.getenv(name).map(@vm.Value::str).unwrap_or(@vm.Value::nil())]
}

///|
fn io_write(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  for index, value in args {
    io_write_value(state, value, index + 1, false)
  }
  let library = state.get_global("io").as_table().unwrap()
  [library.get_str("stdout")]
}

///|
fn io_file_write(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let file = @vm.check_any(state, 1).as_userdata().unwrap()
  let error_stream = file.payload() == 2UL
  for index = 1; index < args.length(); index = index + 1 {
    io_write_value(state, args[index], index + 1, error_stream)
  }
  [@vm.Value::Userdata(file)]
}

///|
fn io_write_value(
  state : @vm.State,
  value : @vm.Value,
  index : Int32,
  error_stream : Bool,
) -> Unit raise @vm.LuaError {
  let bytes = match value {
    @vm.Value::String(bytes) => bytes
    @vm.Value::Integer(number) => @utf8.encode(number.to_string())
    @vm.Value::Float(number) =>
      @utf8.encode(@vm.format_double(number, 'g', 14, false))
    _ => {
      @vm.arg_error(state, index, "string expected, got \{value.type_name()}")
      b""
    }
  }
  if error_stream {
    state.write_stderr(bytes)
  } else {
    state.write_stdout(bytes)
  }
}

///|
fn io_flush(
  _state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  [@vm.Value::bool(true)]
}

///|
fn io_tostring(
  _state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let file = args[0].as_userdata().unwrap()
  [@vm.Value::str("file (0x\{file.payload().to_string(radix=16)})")]
}

///|
fn register_library(
  state : @vm.State,
  name : String,
  library : @vm.Table,
) -> Unit {
  let value = @vm.Value::Table(library)
  state.set_global(name, value)
  match state.get_global("package").as_table() {
    Some(package_table) =>
      match package_table.get_str("loaded").as_table() {
        Some(loaded) => safe_table_set(loaded, @vm.Value::str(name), value)
        None => ()
      }
    None => ()
  }
}
