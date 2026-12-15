// Ported from Lua 5.4.7 (MIT): lua/src/lstrlib.c, lua/src/ltablib.c, lua/src/lmathlib.c, lua/src/loadlib.c, lua/src/lbaselib.c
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
fn math_fmod(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let left_value = args.get(0).unwrap_or(@vm.Value::nil())
  let right_value = args.get(1).unwrap_or(@vm.Value::nil())
  match (left_value, right_value) {
    (@vm.Value::Integer(left), @vm.Value::Integer(right)) => {
      if right == 0L {
        @vm.arg_error(state, 2, "zero")
      }
      let remainder = if right == -1L { 0L } else { left % right }
      [@vm.Value::int(remainder)]
    }
    _ => {
      let left = @vm.check_number(state, 1)
      let right = @vm.check_number(state, 2)
      [@vm.Value::float(left - (left / right).trunc() * right)]
    }
  }
}

///|
fn math_modf(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  match @vm.check_any(state, 1) {
    @vm.Value::Integer(value) => [@vm.Value::int(value), @vm.Value::float(0.0)]
    _ => {
      let number = @vm.check_number(state, 1)
      let integer = number.trunc()
      let integer_part = if integer >= -9223372036854775808.0 &&
        integer < 9223372036854775808.0 {
        @vm.Value::int(integer.to_int64())
      } else {
        @vm.Value::float(integer)
      }
      let fractional_part = if number == integer {
        @vm.Value::float(0.0)
      } else {
        @vm.Value::float(number - integer)
      }
      [integer_part, fractional_part]
    }
  }
}

///|
fn math_tointeger(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let value = state.tonumber(@vm.check_any(state, 1))
  match value {
    @vm.Value::Integer(number) => [@vm.Value::int(number)]
    @vm.Value::Float(number) if number >= -9223372036854775808.0 &&
      number < 9223372036854775808.0 &&
      number.floor() == number => [@vm.Value::int(number.to_int64())]
    _ => [@vm.Value::nil()]
  }
}

///|
fn math_type(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  match @vm.check_any(state, 1) {
    @vm.Value::Integer(_) => [@vm.Value::str("integer")]
    @vm.Value::Float(_) => [@vm.Value::str("float")]
    _ => [@vm.Value::nil()]
  }
}

///|
fn math_ult(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let left = @vm.check_int(state, 1).reinterpret_as_uint64()
  let right = @vm.check_int(state, 2).reinterpret_as_uint64()
  [@vm.Value::bool(left < right)]
}

///|
fn table_move(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let source = @vm.check_any(state, 1)
  let first = @vm.check_int(state, 2)
  let last = @vm.check_int(state, 3)
  let destination = @vm.check_int(state, 4)
  let target = args.get(4).unwrap_or(source)
  if last >= first {
    if destination > first && destination <= last {
      let mut index = last
      while index >= first {
        let value = state.index(source, @vm.Value::int(index))
        state.set_index(
          target,
          @vm.Value::int(destination + index - first),
          value,
        )
        index = index - 1L
      }
    } else {
      for index = first; index <= last; index = index + 1L {
        let value = state.index(source, @vm.Value::int(index))
        state.set_index(
          target,
          @vm.Value::int(destination + index - first),
          value,
        )
      }
    }
  }
  [target]
}

///|
fn string_arith_add(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Add)
}

///|
fn string_arith_sub(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Subtract)
}

///|
fn string_arith_mul(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Multiply)
}

///|
fn string_arith_div(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Divide)
}

///|
fn string_arith_idiv(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::FloorDivide)
}

///|
fn string_arith_mod(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Modulo)
}

///|
fn string_arith_pow(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  string_arith(state, args, @vm.ArithOp::Power)
}

///|
fn string_arith_unm(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let value = state.tonumber(args.get(0).unwrap_or(@vm.Value::nil()))
  if value is @vm.Value::Nil {
    raise @vm.LuaError(
      @vm.Value::str("attempt to unm a 'string' with a 'string'"),
      "",
    )
  }
  [state.arith(@vm.ArithOp::Negate, value, @vm.Value::nil())]
}

///|
fn string_arith(
  state : @vm.State,
  args : Array[@vm.Value],
  op : @vm.ArithOp,
) -> Array[@vm.Value] raise @vm.LuaError {
  let left = args.get(0).unwrap_or(@vm.Value::nil())
  let right = args.get(1).unwrap_or(@vm.Value::nil())
  let left_number = state.tonumber(left)
  let right_number = state.tonumber(right)
  if left_number is @vm.Value::Nil || right_number is @vm.Value::Nil {
    let opname = match op {
      Add => "add"
      Subtract => "sub"
      Multiply => "mul"
      Divide => "div"
      FloorDivide => "idiv"
      Modulo => "mod"
      Power => "pow"
      _ => "arith"
    }
    raise @vm.LuaError(
      @vm.Value::str(
        "attempt to \{opname} a '\{left.type_name()}' with a '\{right.type_name()}'",
      ),
      "",
    )
  }
  [state.arith(op, left_number, right_number)]
}

///|
fn string_find(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let source = @vm.check_string(state, 1)
  let needle = @vm.check_string(state, 2)
  let size = source.length().to_int64()
  let init = @vm.opt_int(state, 3, 1L)
  let init = if init < 0L { (size + init + 1L).max(1L) } else { init }
  if init > size + 1L {
    return [@vm.Value::nil()]
  }
  let plain = args.get(3).unwrap_or(@vm.Value::nil())
    is @vm.Value::Boolean(true)
  let start = (init - 1L).max(0L).to_int()
  if plain {
    return match byte_find(source, needle, start) {
      Some(at) =>
        [
          @vm.Value::int(at.to_int64() + 1L),
          @vm.Value::int((at + needle.length()).to_int64()),
        ]
      None => [@vm.Value::nil()]
    }
  }
  match pattern_search_full(state, source, needle, start) {
    Some(hit) =>
      [
        @vm.Value::int(hit.start.to_int64() + 1L),
        @vm.Value::int(hit.end.to_int64()),
        ..pattern_capture_values(source, hit),
      ]
    None => [@vm.Value::nil()]
  }
}

///|
fn byte_find(source : Bytes, needle : Bytes, start : Int32) -> Int32? {
  if needle.length() == 0 {
    return Some(start.min(source.length()))
  }
  if needle.length() > source.length() {
    return None
  }
  for at = start; at <= source.length() - needle.length(); at = at + 1 {
    if source[at:at + needle.length()] == needle {
      return Some(at)
    }
  }
  None
}

///|
fn string_match(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let source = @vm.check_string(state, 1)
  let pattern = @vm.check_string(state, 2)
  let init = @vm.opt_int(state, 3, 1L)
  let init = if init < 0L {
    (source.length().to_int64() + init + 1L).max(1L)
  } else {
    init
  }
  if init > source.length().to_int64() + 1L {
    return [@vm.Value::nil()]
  }
  match
    pattern_search_full(state, source, pattern, (init - 1L).max(0L).to_int()) {
    Some(hit) => pattern_hit_values(source, hit)
    None => [@vm.Value::nil()]
  }
}

///|
fn string_gmatch(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let source = @vm.check_string(state, 1)
  let pattern = @vm.check_string(state, 2)
  let initial = @vm.opt_int(state, 3, 1L)
  let initial = if initial < 0L {
    (source.length().to_int64() + initial + 1L).max(1L)
  } else {
    initial
  }
  let mut cursor = (initial - 1L).max(0L).to_int()
  let mut previous_end = -1
  let iterator = @vm.Value::native_reusable("gmatch iterator", fn(
    inner_state,
    _arguments,
  ) {
    while cursor <= source.length() {
      match pattern_search_full(inner_state, source, pattern, cursor) {
        Some(hit) if hit.start == hit.end && hit.start == previous_end =>
          cursor = hit.start + 1
        Some(hit) => {
          cursor = hit.end
          previous_end = hit.end
          return pattern_hit_values(source, hit)
        }
        None => {
          cursor = source.length() + 1
          return []
        }
      }
    }
    []
  })
  [iterator]
}

///|
fn string_gsub(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let source = @vm.check_string(state, 1)
  let pattern = @vm.check_string(state, 2)
  let replacement = @vm.check_any(state, 3)
  let limit = @vm.opt_int(state, 4, source.length().to_int64() + 1L).max(0L)
  let output = @buffer.Buffer()
  let mut cursor = 0
  let mut replacements = 0L
  let mut previous_end = -1
  while cursor <= source.length() && replacements < limit {
    match pattern_search_full(state, source, pattern, cursor) {
      Some(hit) => {
        let first = hit.start
        let last = hit.end
        if first == last && first == previous_end {
          output.write_bytesview(source[cursor:first])
          if first < source.length() {
            output.write_byte(source[first])
          }
          cursor = first + 1
          continue
        }
        output.write_bytesview(source[cursor:first])
        let matched = @vm.Value::bytes(source[first:last].to_owned())
        let captures = pattern_hit_values(source, hit)
        let replacement_value = match replacement {
          @vm.Value::String(bytes) =>
            @vm.Value::bytes(replace_captures(state, bytes, source, hit))
          @vm.Value::Function(_) =>
            state.call(replacement, captures).get(0).unwrap_or(@vm.Value::nil())
          @vm.Value::Table(table) =>
            table.get(captures.get(0).unwrap_or(matched))
          _ => {
            @vm.arg_error(state, 3, "string/function/table expected")
            @vm.Value::nil()
          }
        }
        match replacement_value {
          @vm.Value::Nil | @vm.Value::Boolean(false) =>
            output.write_bytesview(source[first:last])
          @vm.Value::String(bytes) => output.write_bytesview(bytes)
          @vm.Value::Integer(_) | @vm.Value::Float(_) =>
            output.write_bytesview(state.tostring(replacement_value))
          other =>
            raise @vm.LuaError(
              @vm.Value::str(
                "invalid replacement value (a \{other.type_name()})",
              ),
              "",
            )
        }
        replacements = replacements + 1L
        previous_end = last
        if first == last {
          if first < source.length() {
            output.write_byte(source[first])
          }
          cursor = first + 1
        } else {
          cursor = last
        }
      }
      None => break
    }
  }
  if cursor <= source.length() {
    output.write_bytesview(source[cursor:])
  }
  [@vm.Value::bytes(output.to_bytes()), @vm.Value::int(replacements)]
}

///|
fn replace_captures(
  state : @vm.State,
  replacement : Bytes,
  source : Bytes,
  hit : PatternHit,
) -> Bytes raise @vm.LuaError {
  let output = @buffer.Buffer()
  let mut at = 0
  while at < replacement.length() {
    if replacement[at] != '%'.to_int().to_byte() {
      output.write_byte(replacement[at])
      at = at + 1
      continue
    }
    if at + 1 >= replacement.length() {
      raise @vm.LuaError(
        @vm.Value::str("invalid use of '%' in replacement string"),
        "",
      )
    }
    let code = replacement[at + 1]
    if code == '%'.to_int().to_byte() {
      output.write_byte(code)
    } else if code == '0'.to_int().to_byte() {
      output.write_bytesview(source[hit.start:hit.end])
    } else if code >= '1'.to_int().to_byte() && code <= '9'.to_int().to_byte() {
      let capture_index = code.to_int() - '1'.to_int()
      if capture_index >= hit.captures.length() {
        raise @vm.LuaError(
          @vm.Value::str("invalid capture index %\{capture_index + 1}"),
          "",
        )
      }
      let capture = hit.captures[capture_index]
      let value = if capture.2 {
        @vm.Value::int(capture.0.to_int64() + 1L)
      } else {
        @vm.Value::bytes(source[capture.0:capture.1].to_owned())
      }
      output.write_bytesview(state.tostring(value))
    } else {
      raise @vm.LuaError(
        @vm.Value::str("invalid use of '%' in replacement string"),
        "",
      )
    }
    at = at + 2
  }
  output.to_bytes()
}

///|
fn pattern_search(
  source : Bytes,
  pattern : Bytes,
  start : Int32,
) -> (Int32, Int32)? {
  let anchored = pattern.length() > 0 && pattern[0] == '^'.to_int().to_byte()
  let pattern = if anchored { pattern[1:].to_owned() } else { pattern }
  let first = if anchored { start } else { start }
  let last_candidate = if anchored { start } else { source.length() }
  for candidate = first; candidate <= last_candidate; candidate = candidate + 1 {
    match pattern_match_at(source, pattern, 0, candidate, 0) {
      Some(end) => return Some((candidate, end))
      None => ()
    }
  }
  None
}

///|
fn pattern_match_at(
  source : Bytes,
  pattern : Bytes,
  pattern_at : Int32,
  source_at : Int32,
  depth : Int32,
) -> Int32? {
  if depth > 200 {
    return None
  }
  if pattern_at >= pattern.length() {
    return Some(source_at)
  }
  if pattern[pattern_at] == '$'.to_int().to_byte() &&
    pattern_at + 1 == pattern.length() {
    return if source_at == source.length() { Some(source_at) } else { None }
  }
  let (next_pattern, quantifier) = pattern_quantifier(pattern, pattern_at)
  let maximum = pattern_maximum(source, pattern, pattern_at, source_at)
  let maximum = if quantifier == '*'.to_int().to_byte() ||
    quantifier == '+'.to_int().to_byte() ||
    quantifier == '-'.to_int().to_byte() {
    maximum
  } else if maximum > 0 {
    1
  } else {
    0
  }
  if quantifier == '-'.to_int().to_byte() {
    for amount = 0; amount <= maximum; amount = amount + 1 {
      match
        pattern_match_at(
          source,
          pattern,
          next_pattern + 1,
          source_at + amount,
          depth + 1,
        ) {
        Some(end) => return Some(end)
        None => ()
      }
    }
    return None
  }
  for amount = maximum; amount >= 0; amount = amount - 1 {
    if quantifier == '+'.to_int().to_byte() && amount == 0 {
      break
    }
    match
      pattern_match_at(
        source,
        pattern,
        next_pattern + 1,
        source_at + amount,
        depth + 1,
      ) {
      Some(end) => return Some(end)
      None => ()
    }
  }
  None
}

///|
fn pattern_quantifier(pattern : Bytes, at : Int32) -> (Int32, Byte) {
  let atom_end = pattern_atom_end(pattern, at)
  if atom_end < pattern.length() &&
    (
      pattern[atom_end] == '*'.to_int().to_byte() ||
      pattern[atom_end] == '+'.to_int().to_byte() ||
      pattern[atom_end] == '-'.to_int().to_byte() ||
      pattern[atom_end] == '?'.to_int().to_byte()
    ) {
    (atom_end, pattern[atom_end])
  } else {
    (atom_end - 1, '0'.to_int().to_byte() - '0'.to_int().to_byte())
  }
}

///|
fn pattern_atom_end(pattern : Bytes, at : Int32) -> Int32 {
  if at >= pattern.length() {
    return at
  }
  if pattern[at] == '%'.to_int().to_byte() {
    return (at + 2).min(pattern.length())
  }
  if pattern[at] == '['.to_int().to_byte() {
    let mut index = at + 1
    if index < pattern.length() && pattern[index] == '^'.to_int().to_byte() {
      index = index + 1
    }
    while index < pattern.length() && pattern[index] != ']'.to_int().to_byte() {
      if pattern[index] == '%'.to_int().to_byte() {
        index = index + 1
      }
      index = index + 1
    }
    return (index + 1).min(pattern.length())
  }
  at + 1
}

///|
fn pattern_maximum(
  source : Bytes,
  pattern : Bytes,
  at : Int32,
  source_at : Int32,
) -> Int32 {
  let mut count = 0
  let atom_end = pattern_atom_end(pattern, at)
  while source_at + count < source.length() &&
        pattern_atom_matches(source[source_at + count], pattern, at, atom_end) {
    count = count + 1
  }
  count
}

///|
fn pattern_atom_matches(
  value : Byte,
  pattern : Bytes,
  at : Int32,
  end : Int32,
) -> Bool {
  if at >= pattern.length() {
    return false
  }
  if pattern[at] == '.'.to_int().to_byte() {
    return true
  }
  if pattern[at] == '%'.to_int().to_byte() {
    if at + 1 >= pattern.length() {
      return false
    }
    let code = pattern[at + 1].to_int()
    let byte = value.to_int()
    let matched = match code {
      97 => (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122)
      99 => byte < 32 || byte == 127
      100 => byte >= 48 && byte <= 57
      103 => byte > 32 && byte < 127
      108 => byte >= 97 && byte <= 122
      112 =>
        (byte >= 33 && byte <= 47) ||
        (byte >= 58 && byte <= 64) ||
        (byte >= 91 && byte <= 96) ||
        (byte >= 123 && byte <= 126)
      115 => byte == 32 || (byte >= 9 && byte <= 13)
      117 => byte >= 65 && byte <= 90
      119 =>
        (byte >= 48 && byte <= 57) ||
        (byte >= 65 && byte <= 90) ||
        (byte >= 97 && byte <= 122)
      120 =>
        (byte >= 48 && byte <= 57) ||
        (byte >= 65 && byte <= 70) ||
        (byte >= 97 && byte <= 102)
      _ => value == pattern[at + 1]
    }
    let inverted = code >= 65 && code <= 90
    return if inverted { !matched } else { matched }
  }
  if pattern[at] == '['.to_int().to_byte() {
    let inverse = at + 1 < end && pattern[at + 1] == '^'.to_int().to_byte()
    let mut index = at + (if inverse { 2 } else { 1 })
    let mut matched = false
    while index < end - 1 {
      if index + 2 < end - 1 && pattern[index + 1] == '-'.to_int().to_byte() {
        matched = matched ||
          (value >= pattern[index] && value <= pattern[index + 2])
        index = index + 3
      } else {
        matched = matched || value == pattern[index]
        index = index + 1
      }
    }
    return if inverse { !matched } else { matched }
  }
  value == pattern[at]
}

///|
fn string_format(
  state : @vm.State,
  args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let format_bytes = @vm.check_string(state, 1)
  let format = @utf8.decode_lossy(format_bytes)
  let output = @buffer.Buffer()
  let mut argument = 1
  let mut at = 0
  while at < format.length() {
    if format[at] != '%' {
      output.write_bytesview(@utf8.encode(format[at:at + 1].to_owned()))
      at = at + 1
      continue
    }
    at = at + 1
    if at < format.length() && format[at] == '%' {
      output.write_bytesview(b"%")
      at = at + 1
      continue
    }
    let start = at - 1
    let mut left_justify = false
    let mut plus_sign = false
    let mut space_sign = false
    let mut alternate = false
    let mut zero_pad = false
    while at < format.length() &&
          (
            format[at] == '-' ||
            format[at] == '+' ||
            format[at] == ' ' ||
            format[at] == '#' ||
            format[at] == '0'
          ) {
      match format[at] {
        '-' => left_justify = true
        '+' => plus_sign = true
        ' ' => space_sign = true
        '#' => alternate = true
        '0' => zero_pad = true
        _ => ()
      }
      at = at + 1
    }
    let mut width = 0
    while at < format.length() && format[at] >= '0' && format[at] <= '9' {
      width = (width * 10 + format[at].to_int() - '0'.to_int()).min(100)
      at = at + 1
    }
    let mut precision = -1
    if at < format.length() && format[at] == '.' {
      at = at + 1
      precision = 0
      while at < format.length() && format[at] >= '0' && format[at] <= '9' {
        precision = (precision * 10 + format[at].to_int() - '0'.to_int()).min(
          100,
        )
        at = at + 1
      }
    }
    if at >= format.length() {
      raise @vm.LuaError(@vm.Value::str("invalid conversion specification"), "")
    }
    let conversion = format[at].to_char().unwrap()
    at = at + 1
    if argument >= args.length() {
      @vm.arg_error(state, argument + 1, "no value")
    }
    let value = args[argument]
    let value_index = argument
    argument = argument + 1
    let specification = format[start:at].to_owned()
    let known_conversion = supported_format_conversion(conversion)
    if known_conversion &&
      (
        width > 99 ||
        precision > 99 ||
        (
          conversion != 'q' &&
          !valid_format_flags(
            conversion, left_justify, plus_sign, space_sign, alternate, zero_pad,
            precision,
          )
        )
      ) {
      raise @vm.LuaError(
        @vm.Value::str("invalid conversion specification: '\{specification}'"),
        "",
      )
    }
    if !known_conversion {
      raise @vm.LuaError(
        @vm.Value::str("invalid conversion '\{specification}' to 'format'"),
        "",
      )
    }
    let rendered = match conversion {
      's' => @utf8.decode_lossy(state.tostring(value))
      'd' | 'i' => format_integer(state, value, value_index + 1, 10, false)
      'u' => format_integer(state, value, value_index + 1, 10, true)
      'x' => format_integer(state, value, value_index + 1, 16, true)
      'X' => format_integer(state, value, value_index + 1, 16, true).to_upper()
      'o' => format_integer(state, value, value_index + 1, 8, true)
      'f' | 'e' | 'E' | 'g' | 'G' => {
        let formatted = @vm.format_double(
          @vm.check_number(state, value_index + 1),
          conversion,
          precision,
          alternate,
        )
        formatted
      }
      'a' | 'A' =>
        format_hex_float(
          @vm.check_number(state, value_index + 1),
          precision,
          alternate,
          conversion == 'A',
        )
      'c' => {
        let integer = @vm.check_int(state, value_index + 1)
        if integer < 0L || integer > 255L {
          @vm.arg_error(state, value_index + 1, "value out of range")
        }
        ""
      }
      'q' => {
        if width > 0 ||
          precision >= 0 ||
          left_justify ||
          plus_sign ||
          space_sign ||
          alternate ||
          zero_pad {
          raise @vm.LuaError(
            @vm.Value::str("specifier '%q' cannot have modifiers"),
            "",
          )
        }
        format_quoted(state, value, value_index + 1)
      }
      '%' => "%"
      _ =>
        raise @vm.LuaError(
          @vm.Value::str("invalid conversion '%\{conversion}' to 'format'"),
          "",
        )
    }
    let text = if precision >= 0 && conversion == 's' {
      let bytes = state.tostring(value)
      @utf8.decode_lossy(bytes[:bytes.length().min(precision)])
    } else if precision >= 0 &&
      (
        conversion == 'd' ||
        conversion == 'i' ||
        conversion == 'u' ||
        conversion == 'o' ||
        conversion == 'x' ||
        conversion == 'X'
      ) {
      integer_precision(rendered, precision)
    } else {
      rendered
    }
    let signed_conversion = conversion == 'd' ||
      conversion == 'i' ||
      conversion == 'f' ||
      conversion == 'e' ||
      conversion == 'E' ||
      conversion == 'g' ||
      conversion == 'G' ||
      conversion == 'a' ||
      conversion == 'A'
    let sign_prefix = if signed_conversion &&
      text.length() > 0 &&
      text[0] != '-' {
      if plus_sign {
        "+"
      } else if space_sign {
        " "
      } else {
        ""
      }
    } else {
      ""
    }
    let alternate_prefix = if alternate && conversion == 'x' {
      "0x"
    } else if alternate && conversion == 'X' {
      "0X"
    } else if alternate && conversion == 'o' && !text.has_prefix("0") {
      "0"
    } else {
      ""
    }
    let rendered_text = sign_prefix + alternate_prefix + text
    let padding = (width - rendered_text.length()).max(0)
    let numeric_conversion = signed_conversion ||
      conversion == 'c' ||
      conversion == 'u' ||
      conversion == 'o' ||
      conversion == 'x' ||
      conversion == 'X'
    let text_sign_length = if text.has_prefix("-") { 1 } else { 0 }
    let hex_prefix_length = if conversion == 'a' || conversion == 'A' {
      2
    } else {
      0
    }
    let zero_prefix_length = text_sign_length +
      sign_prefix.length() +
      alternate_prefix.length() +
      hex_prefix_length
    if left_justify {
      if conversion == 'c' {
        output.write_byte(
          @vm.check_int(state, value_index + 1).to_int().to_byte(),
        )
      } else {
        output.write_bytesview(@utf8.encode(rendered_text))
      }
      for _ in 0..<padding {
        output.write_bytesview(b" ")
      }
    } else if zero_pad && precision < 0 && numeric_conversion && padding > 0 {
      output.write_bytesview(
        @utf8.encode(rendered_text[:zero_prefix_length].to_owned()),
      )
      for _ in 0..<padding {
        output.write_bytesview(b"0")
      }
      output.write_bytesview(
        @utf8.encode(rendered_text[zero_prefix_length:].to_owned()),
      )
    } else {
      for _ in 0..<padding {
        output.write_bytesview(
          if zero_pad && precision < 0 && numeric_conversion {
            b"0"
          } else {
            b" "
          },
        )
      }
      if conversion == 'c' {
        output.write_byte(
          @vm.check_int(state, value_index + 1).to_int().to_byte(),
        )
      } else {
        output.write_bytesview(@utf8.encode(rendered_text))
      }
    }
  }
  [@vm.Value::bytes(output.to_bytes())]
}

///|
fn format_integer(
  state : @vm.State,
  value : @vm.Value,
  argument : Int32,
  radix : Int32,
  unsigned : Bool,
) -> String raise @vm.LuaError {
  let integer = match state.tonumber(value) {
    @vm.Value::Integer(number) => number
    @vm.Value::Float(number) if number >= -9223372036854775808.0 &&
      number < 9223372036854775808.0 &&
      number.trunc() == number => number.to_int64()
    @vm.Value::Float(_) => {
      @vm.arg_error(state, argument, "number has no integer representation")
      0L
    }
    _ => {
      @vm.arg_error(state, argument, "number expected")
      0L
    }
  }
  let number = if unsigned {
    integer.reinterpret_as_uint64().to_string(radix~)
  } else {
    integer.to_string(radix~)
  }
  if radix == 10 {
    number
  } else {
    number
  }
}

///|
fn valid_format_flags(
  conversion : Char,
  _left : Bool,
  plus : Bool,
  space : Bool,
  alternate : Bool,
  zero : Bool,
  precision : Int32,
) -> Bool {
  match conversion {
    'c' => !plus && !space && !alternate && !zero && precision < 0
    'd' | 'i' => !alternate
    'u' => !plus && !space && !alternate
    'o' | 'x' | 'X' => !plus && !space
    'e' | 'E' | 'f' | 'g' | 'G' | 'a' | 'A' => true
    's' => !plus && !space && !alternate && !zero
    'q' => true
    _ => false
  }
}

///|
fn supported_format_conversion(conversion : Char) -> Bool {
  match conversion {
    'c'
    | 'd'
    | 'i'
    | 'u'
    | 'o'
    | 'x'
    | 'X'
    | 'e'
    | 'E'
    | 'f'
    | 'g'
    | 'G'
    | 'a'
    | 'A'
    | 'q'
    | 's' => true
    _ => false
  }
}

///|
fn integer_precision(number : String, precision : Int32) -> String {
  let negative = number.has_prefix("-")
  let digits = if negative { number[1:].to_owned() } else { number }
  if precision == 0 && digits == "0" {
    return if negative { "-" } else { "" }
  }
  let padding = "0".repeat((precision - digits.length()).max(0))
  (if negative { "-" } else { "" }) + padding + digits
}

///|
fn format_quoted(
  state : @vm.State,
  value : @vm.Value,
  argument : Int32,
) -> String raise @vm.LuaError {
  match value {
    @vm.Value::String(bytes) => quote_bytes(bytes)
    @vm.Value::Integer(number) if number == -9223372036854775808L =>
      "0x8000000000000000"
    @vm.Value::Integer(number) => number.to_string()
    @vm.Value::Float(number) if number.is_inf() && number < 0.0 => "-1e9999"
    @vm.Value::Float(number) if number.is_inf() => "1e9999"
    @vm.Value::Float(number) if number.is_nan() => "(0/0)"
    @vm.Value::Float(number) => format_hex_float(number, -1, false, false)
    @vm.Value::Nil | @vm.Value::Boolean(_) =>
      @utf8.decode_lossy(state.tostring(value))
    _ => {
      @vm.arg_error(state, argument, "value has no literal form")
      ""
    }
  }
}

///|
fn quote_bytes(bytes : Bytes) -> String {
  let output = @buffer.Buffer()
  output.write_byte('"'.to_int().to_byte())
  for index, byte in bytes {
    let number = byte.to_int()
    if byte == '"'.to_int().to_byte() || byte == '\\'.to_int().to_byte() {
      output.write_byte('\\'.to_int().to_byte())
      output.write_byte(byte)
    } else if number == 10 {
      output.write_byte('\\'.to_int().to_byte())
      output.write_byte(byte)
    } else if number < 32 || number == 127 {
      let next_is_digit = index + 1 < bytes.length() &&
        bytes[index + 1] >= '0'.to_int().to_byte() &&
        bytes[index + 1] <= '9'.to_int().to_byte()
      let digits = number.to_string()
      output.write_byte('\\'.to_int().to_byte())
      if next_is_digit && number < 100 {
        output.write_byte('0'.to_int().to_byte())
        if number < 10 {
          output.write_byte('0'.to_int().to_byte())
        }
      }
      output.write_bytesview(@utf8.encode(digits))
    } else {
      output.write_byte(byte)
    }
  }
  output.write_byte('"'.to_int().to_byte())
  @utf8.decode_lossy(output.to_bytes())
}

///|
fn format_hex_float(
  value : Double,
  precision : Int32,
  alternate : Bool,
  upper : Bool,
) -> String {
  let bits = value.reinterpret_as_uint64()
  let sign = if bits >> 63 == 0UL { "" } else { "-" }
  if value.is_nan() {
    return sign + (if upper { "NAN" } else { "nan" })
  }
  if value.is_inf() {
    return sign + (if upper { "INF" } else { "inf" })
  }
  let raw_exponent = ((bits >> 52) & 2047UL).to_int()
  let fraction = bits & 0x000fffffffffffffUL
  if raw_exponent == 0 && fraction == 0UL {
    let result = sign +
      "0x0" +
      (if alternate || precision > 0 { "." } else { "" }) +
      "0".repeat(precision.max(0)) +
      "p+0"
    return if upper { result.to_upper() } else { result }
  }
  let mut leading = if raw_exponent == 0 { 0 } else { 1 }
  let exponent = if raw_exponent == 0 { -1022 } else { raw_exponent - 1023 }
  let full_fraction = hex_fraction(fraction)
  let fraction_text = if precision < 0 {
    trim_hex_zeros(full_fraction)
  } else if precision < 13 {
    let discarded = 52 - precision * 4
    let retained = fraction >> discarded
    let discarded_mask = (1UL << discarded) - 1UL
    let remainder = fraction & discarded_mask
    let halfway = 1UL << (discarded - 1)
    let leading_bit = if leading == 1 { 1UL } else { 0UL }
    let retained_significand = (leading_bit << (precision * 4)) | retained
    let round_up = remainder > halfway ||
      (remainder == halfway && (retained_significand & 1UL) == 1UL)
    let rounded = retained + (if round_up { 1UL } else { 0UL })
    let carry = 1UL << (precision * 4)
    if rounded == carry {
      leading = leading + 1
      "0".repeat(precision)
    } else {
      left_pad_hex(rounded.to_string(radix=16), precision) + "0".repeat(0)
    }
  } else {
    full_fraction + "0".repeat(precision - 13)
  }
  let fraction_text = if precision >= 0 && precision < 13 {
    fraction_text[:precision].to_owned()
  } else {
    fraction_text
  }
  let point = if fraction_text == "" && !alternate { "" } else { "." }
  let exponent_sign = if exponent < 0 { "-" } else { "+" }
  let exponent_text = exponent.abs().to_string()
  let result = sign +
    "0x" +
    leading.to_string() +
    point +
    fraction_text +
    "p" +
    exponent_sign +
    exponent_text
  if upper {
    result.to_upper()
  } else {
    result
  }
}

///|
fn hex_fraction(fraction : UInt64) -> String {
  let digits = "0123456789abcdef"
  let output = @buffer.Buffer()
  for nibble in 0..<13 {
    let shift = 48 - nibble * 4
    let digit = ((fraction >> shift) & 15UL).to_int()
    output.write_byte(digits[digit].to_int().to_byte())
  }
  @utf8.decode_lossy(output.to_bytes())
}

///|
fn trim_hex_zeros(digits : String) -> String {
  let mut end = digits.length()
  while end > 0 && digits[end - 1] == '0' {
    end = end - 1
  }
  digits[:end].to_owned()
}

///|
fn left_pad_hex(digits : String, length : Int32) -> String {
  "0".repeat(length - digits.length()) + digits
}

///|
fn open_package_library(state : @vm.State) -> Unit {
  let loaded = @vm.Table::new()
  let preload = @vm.Table::new()
  let searchers = @vm.Table::new()
  let library = @vm.Table::new()
  library.set_str("loaded", @vm.Value::Table(loaded))
  library.set_str("preload", @vm.Value::Table(preload))
  library.set_str("searchers", @vm.Value::Table(searchers))
  library.set_str("path", @vm.Value::str("./?.lua;./?/init.lua"))
  library.set_str("cpath", @vm.Value::str(""))
  library.set_str("config", @vm.Value::str("/\n;\n?\n!\n-\n"))
  library.set_str(
    "searchpath",
    @vm.Value::native_reusable("package.searchpath", package_searchpath),
  )
  safe_table_set(
    searchers,
    @vm.Value::int(1L),
    @vm.Value::native_reusable("preload searcher", package_preload_searcher),
  )
  safe_table_set(
    searchers,
    @vm.Value::int(2L),
    @vm.Value::native("Lua searcher", package_lua_searcher),
  )
  safe_table_set(
    loaded,
    @vm.Value::str("_G"),
    @vm.Value::Table(state.globals()),
  )
  state.set_global("package", @vm.Value::Table(library))
  state.set_global(
    "require",
    @vm.Value::native_reusable("require", package_require),
  )
  state.set_global("loadfile", @vm.Value::native("loadfile", package_loadfile))
  state.set_global("dofile", @vm.Value::native("dofile", package_dofile))
  for name in ["string", "table", "math", "os", "io"] {
    safe_table_set(loaded, @vm.Value::str(name), state.get_global(name))
  }
  safe_table_set(loaded, @vm.Value::str("package"), @vm.Value::Table(library))
}

///|
fn safe_table_set(
  table : @vm.Table,
  key : @vm.Value,
  value : @vm.Value,
) -> Unit {
  ignore(table.set(key, value) catch { _ => () })
}

///|
fn package_searchpath(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let name = @utf8.decode_lossy(@vm.check_string(state, 1))
  let path = @utf8.decode_lossy(@vm.check_string(state, 2))
  let separator = @utf8.decode_lossy(@vm.opt_string(state, 3, b"."))
  let replacement = @utf8.decode_lossy(@vm.opt_string(state, 4, b"/"))
  let module_path = if separator == "." {
    name.replace(old=".", new="/")
  } else {
    name.replace(old=separator, new=replacement)
  }
  let errors = @buffer.Buffer()
  for template_view in path.split(";") {
    let template = template_view.to_owned()
    let candidate = template.replace(old="?", new=module_path)
    if state.read_file(candidate) is Some(_) {
      return [@vm.Value::str(candidate)]
    }
    errors.write_bytesview(@utf8.encode("\n\tno file '{candidate}'"))
  }
  [@vm.Value::nil(), @vm.Value::bytes(errors.to_bytes())]
}

///|
fn package_preload_searcher(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let name = @vm.check_any(state, 1)
  let package_table = state.get_global("package").as_table().unwrap()
  let preload = package_table.get_str("preload").as_table().unwrap()
  let loader = preload.get(name)
  if loader is @vm.Value::Nil {
    let module_name = @utf8.decode_lossy(name.as_bytes().unwrap_or(b""))
    [@vm.Value::str("\n\tno field package.preload['" + module_name + "']")]
  } else {
    [loader]
  }
}

///|
fn package_lua_searcher(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let name = @utf8.decode_lossy(@vm.check_string(state, 1))
  let package_table = state.get_global("package").as_table().unwrap()
  let search = package_table.get_str("searchpath")
  let path = package_table.get_str("path").as_string().unwrap_or("")
  let found = state.call(search, [@vm.Value::str(name), @vm.Value::str(path)])
  match found.get(0).unwrap_or(@vm.Value::nil()) {
    @vm.Value::String(filename) =>
      match state.read_file(@utf8.decode_lossy(filename)) {
        Some(source) =>
          [
            state.load(source, "@\{@utf8.decode_lossy(filename)}"),
            @vm.Value::bytes(filename),
          ]
        None => [@vm.Value::str("\n\tno file '{@utf8.decode_lossy(filename)}'")]
      }
    _ =>
      [
        @vm.Value::str(
          found.get(1).unwrap_or(@vm.Value::str("")).as_string().unwrap_or(""),
        ),
      ]
  }
}

///|
fn package_require(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let name = @vm.check_any(state, 1)
  let package_table = state.get_global("package").as_table().unwrap()
  let loaded = package_table.get_str("loaded").as_table().unwrap()
  let cached = loaded.get(name)
  if !(cached is @vm.Value::Nil || cached is @vm.Value::Boolean(false)) {
    return [cached]
  }
  let searchers = package_table.get_str("searchers").as_table().unwrap()
  let mut errors = ""
  let mut index = 1L
  let mut chosen = @vm.Value::nil()
  let mut loader_data = @vm.Value::nil()
  while index <= searchers.len() {
    let searcher = searchers.get(@vm.Value::int(index))
    let results = state.call(searcher, [name])
    let first = results.get(0).unwrap_or(@vm.Value::nil())
    if first is @vm.Value::Function(_) {
      chosen = first
      loader_data = results.get(1).unwrap_or(@vm.Value::nil())
      break
    }
    errors = errors +
      first
      .as_bytes()
      .map(fn(bytes) { @utf8.decode_lossy(bytes) })
      .unwrap_or("")
    index = index + 1L
  }
  if chosen is @vm.Value::Nil {
    let module_name = @utf8.decode_lossy(name.as_bytes().unwrap_or(b""))
    raise @vm.LuaError(
      @vm.Value::str("module '" + module_name + "' not found:" + errors),
      "",
    )
  }
  safe_table_set(loaded, name, @vm.Value::bool(true))
  let result = state.call(chosen, [name, loader_data])
  let result_value = result.get(0).unwrap_or(@vm.Value::nil())
  let cached_value = loaded.get(name)
  let value = match (cached_value, result_value) {
    (@vm.Value::Boolean(true), @vm.Value::Nil) => @vm.Value::bool(true)
    (@vm.Value::Boolean(true), returned) => returned
    (@vm.Value::Nil | @vm.Value::Boolean(false), @vm.Value::Nil) =>
      @vm.Value::bool(true)
    (@vm.Value::Nil | @vm.Value::Boolean(false), returned) => returned
    (cached, _) => cached
  }
  safe_table_set(loaded, name, value)
  [value, loader_data]
}

///|
fn package_loadfile(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let args = _args
  let filename = @utf8.decode_lossy(@vm.check_string(state, 1))
  let environment = args.get(2).unwrap_or(@vm.Value::nil())
  if !(environment is @vm.Value::Nil || environment is @vm.Value::Table(_)) {
    @vm.arg_error(state, 3, "table expected")
  }
  match state.read_file(filename) {
    Some(source) => {
      let environment = environment.as_table()
      match environment {
        Some(table) => [state.load(source, "@" + filename, env=table)]
        _ => [state.load(source, "@" + filename)]
      }
    }
    None => [@vm.Value::nil(), @vm.Value::str("cannot open " + filename)]
  }
}

///|
fn package_dofile(
  state : @vm.State,
  _args : Array[@vm.Value],
) -> Array[@vm.Value] raise @vm.LuaError {
  let filename = @utf8.decode_lossy(@vm.check_string(state, 1))
  match state.read_file(filename) {
    Some(source) => state.do_string(source, "@" + filename)
    None => raise @vm.LuaError(@vm.Value::str("cannot open " + filename), "")
  }
}

///|
fn lua_truthy(value : @vm.Value) -> Bool {
  match value {
    @vm.Value::Nil | @vm.Value::Boolean(false) => false
    _ => true
  }
}
