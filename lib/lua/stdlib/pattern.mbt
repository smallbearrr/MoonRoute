// Ported from Lua 5.4.7 (MIT): lua/src/lstrlib.c, lua/src/lctype.c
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
priv struct PatternHit {
  start : Int32
  end : Int32
  captures : Array[(Int32, Int32, Bool)]
}

///|
fn pattern_zero_byte() -> Byte {
  let zero : Int32 = 0
  zero.to_byte()
}

///|
fn pattern_search_full(
  state : @vm.State,
  source : Bytes,
  pattern : Bytes,
  start : Int32,
) -> PatternHit? raise @vm.LuaError {
  let anchored = pattern.length() > 0 && pattern[0] == '^'.to_int().to_byte()
  let body = if anchored { pattern[1:].to_owned() } else { pattern }
  let last = if anchored { start } else { source.length() }
  let linear = pattern_is_linear(state, body)
  for candidate = start; candidate <= last; candidate = candidate + 1 {
    if linear {
      match pattern_linear_match(state, source, body, candidate) {
        Some(end) => return Some({ start: candidate, end, captures: [], })
        None => continue
      }
    }
    match pattern_match_full(state, source, body, 0, candidate, [], 0) {
      Some((end, captures)) => return Some({ start: candidate, end, captures, })
      None => ()
    }
  }
  None
}

///|
fn pattern_is_linear(
  state : @vm.State,
  pattern : Bytes,
) -> Bool raise @vm.LuaError {
  let mut at = 0
  while at < pattern.length() {
    if pattern[at] == '['.to_int().to_byte() {
      at = pattern_set_end(state, pattern, at)
      continue
    }
    if pattern[at] == '%'.to_int().to_byte() {
      if at + 1 >= pattern.length() {
        ignore(pattern_atom_end_checked(state, pattern, at))
      }
      let escaped = pattern[at + 1]
      if escaped == 'b'.to_int().to_byte() ||
        escaped == 'f'.to_int().to_byte() ||
        (escaped >= '0'.to_int().to_byte() && escaped <= '9'.to_int().to_byte()) {
        return false
      }
      at = at + 2
      continue
    }
    if pattern[at] == '*'.to_int().to_byte() ||
      pattern[at] == '+'.to_int().to_byte() ||
      pattern[at] == '-'.to_int().to_byte() ||
      pattern[at] == '?'.to_int().to_byte() ||
      pattern[at] == '('.to_int().to_byte() ||
      pattern[at] == ')'.to_int().to_byte() {
      return false
    }
    at = at + 1
  }
  true
}

///|
fn pattern_linear_match(
  state : @vm.State,
  source : Bytes,
  pattern : Bytes,
  start : Int32,
) -> Int32? raise @vm.LuaError {
  let mut p = 0
  let mut s = start
  while p < pattern.length() {
    if pattern[p] == '$'.to_int().to_byte() && p + 1 == pattern.length() {
      return if s == source.length() { Some(s) } else { None }
    }
    let end = pattern_atom_end_checked(state, pattern, p)
    if s >= source.length() || !pattern_single_match(source[s], pattern, p, end) {
      return None
    }
    p = end
    s = s + 1
  }
  Some(s)
}

///|
fn pattern_match_full(
  state : @vm.State,
  source : Bytes,
  pattern : Bytes,
  pattern_at : Int32,
  source_at : Int32,
  captures : Array[(Int32, Int32, Bool)],
  depth : Int32,
) -> (Int32, Array[(Int32, Int32, Bool)])? raise @vm.LuaError {
  if depth >= 200 {
    raise @vm.LuaError(@vm.Value::str("pattern too complex"), "")
  }
  if pattern_at == pattern.length() {
    for capture in captures {
      if capture.1 < 0 {
        raise @vm.LuaError(@vm.Value::str("unfinished capture"), "")
      }
    }
    return Some((source_at, captures))
  }
  let current = pattern[pattern_at]
  if current == '('.to_int().to_byte() {
    if captures.length() >= 32 {
      raise @vm.LuaError(@vm.Value::str("too many captures"), "")
    }
    if pattern_at + 1 < pattern.length() &&
      pattern[pattern_at + 1] == ')'.to_int().to_byte() {
      let opened = captures.copy()
      opened.push((source_at, source_at, true))
      return pattern_match_full(
        state,
        source,
        pattern,
        pattern_at + 2,
        source_at,
        opened,
        depth + 1,
      )
    }
    let opened = captures.copy()
    opened.push((source_at, -1, false))
    return pattern_match_full(
      state,
      source,
      pattern,
      pattern_at + 1,
      source_at,
      opened,
      depth + 1,
    )
  }
  if current == ')'.to_int().to_byte() {
    let closed = captures.copy()
    let mut index = closed.length() - 1
    while index >= 0 && closed[index].1 >= 0 {
      index = index - 1
    }
    if index < 0 {
      raise @vm.LuaError(@vm.Value::str("invalid pattern capture"), "")
    }
    closed[index] = (closed[index].0, source_at, false)
    return pattern_match_full(
      state,
      source,
      pattern,
      pattern_at + 1,
      source_at,
      closed,
      depth + 1,
    )
  }
  if current == '$'.to_int().to_byte() && pattern_at + 1 == pattern.length() {
    return if source_at == source.length() {
      Some((source_at, captures))
    } else {
      None
    }
  }
  if current == '%'.to_int().to_byte() && pattern_at + 1 < pattern.length() {
    let escaped = pattern[pattern_at + 1]
    if escaped == 'b'.to_int().to_byte() {
      if pattern_at + 3 >= pattern.length() {
        raise @vm.LuaError(
          @vm.Value::str("malformed pattern (missing arguments to '%b')"),
          "",
        )
      }
      let opening = pattern[pattern_at + 2]
      let closing = pattern[pattern_at + 3]
      if source_at >= source.length() || source[source_at] != opening {
        return None
      }
      let mut nesting = 1
      let mut at = source_at + 1
      while at < source.length() {
        if source[at] == closing {
          nesting = nesting - 1
          if nesting == 0 {
            return pattern_match_full(
              state,
              source,
              pattern,
              pattern_at + 4,
              at + 1,
              captures,
              depth + 1,
            )
          }
        } else if source[at] == opening {
          nesting = nesting + 1
        }
        at = at + 1
      }
      return None
    }
    if escaped == 'f'.to_int().to_byte() {
      let set_start = pattern_at + 2
      if set_start >= pattern.length() ||
        pattern[set_start] != '['.to_int().to_byte() {
        raise @vm.LuaError(
          @vm.Value::str("missing '[' after '%f' in pattern"),
          "",
        )
      }
      let set_end = pattern_set_end(state, pattern, set_start)
      let previous = if source_at == 0 {
        pattern_zero_byte()
      } else {
        source[source_at - 1]
      }
      let next = if source_at == source.length() {
        pattern_zero_byte()
      } else {
        source[source_at]
      }
      if !pattern_set_matches(previous, pattern, set_start, set_end - 1) &&
        pattern_set_matches(next, pattern, set_start, set_end - 1) {
        return pattern_match_full(
          state,
          source,
          pattern,
          set_end,
          source_at,
          captures,
          depth + 1,
        )
      }
      return None
    }
    if escaped >= '0'.to_int().to_byte() && escaped <= '9'.to_int().to_byte() {
      let index = escaped.to_int() - '1'.to_int()
      if index < 0 || index >= captures.length() || captures[index].1 < 0 {
        raise @vm.LuaError(
          @vm.Value::str("invalid capture index %\{index + 1}"),
          "",
        )
      }
      let capture = captures[index]
      let width = capture.1 - capture.0
      if source_at + width > source.length() ||
        source[capture.0:capture.1] != source[source_at:source_at + width] {
        return None
      }
      return pattern_match_full(
        state,
        source,
        pattern,
        pattern_at + 2,
        source_at + width,
        captures,
        depth + 1,
      )
    }
  }
  let atom_end = pattern_atom_end_checked(state, pattern, pattern_at)
  let quantifier = if atom_end < pattern.length() &&
    pattern_quantifier_byte(pattern[atom_end]) {
    pattern[atom_end]
  } else {
    pattern_zero_byte()
  }
  let next_pattern = atom_end +
    (if quantifier == pattern_zero_byte() { 0 } else { 1 })
  let mut maximum = 0
  while source_at + maximum < source.length() &&
        pattern_single_match(
          source[source_at + maximum],
          pattern,
          pattern_at,
          atom_end,
        ) {
    maximum = maximum + 1
  }
  if quantifier == '?'.to_int().to_byte() && maximum > 1 {
    maximum = 1
  }
  if quantifier == pattern_zero_byte() {
    if maximum == 0 {
      return None
    }
    return pattern_match_full(
      state,
      source,
      pattern,
      next_pattern,
      source_at + 1,
      captures,
      depth + 1,
    )
  }
  let minimum = if quantifier == '+'.to_int().to_byte() { 1 } else { 0 }
  if quantifier == '-'.to_int().to_byte() {
    for amount = minimum; amount <= maximum; amount = amount + 1 {
      match
        pattern_match_full(
          state,
          source,
          pattern,
          next_pattern,
          source_at + amount,
          captures.copy(),
          depth + 1,
        ) {
        Some(hit) => return Some(hit)
        None => ()
      }
    }
    return None
  }
  let mut amount = maximum
  while amount >= minimum {
    match
      pattern_match_full(
        state,
        source,
        pattern,
        next_pattern,
        source_at + amount,
        captures.copy(),
        depth + 1,
      ) {
      Some(hit) => return Some(hit)
      None => amount = amount - 1
    }
  }
  None
}

///|
fn pattern_quantifier_byte(byte : Byte) -> Bool {
  byte == '*'.to_int().to_byte() ||
  byte == '+'.to_int().to_byte() ||
  byte == '-'.to_int().to_byte() ||
  byte == '?'.to_int().to_byte()
}

///|
fn pattern_atom_end_checked(
  state : @vm.State,
  pattern : Bytes,
  start : Int32,
) -> Int32 raise @vm.LuaError {
  if pattern[start] == '%'.to_int().to_byte() {
    if start + 1 >= pattern.length() {
      raise @vm.LuaError(
        @vm.Value::str("malformed pattern (ends with '%')"),
        "",
      )
    }
    return start + 2
  }
  if pattern[start] == '['.to_int().to_byte() {
    return pattern_set_end(state, pattern, start)
  }
  start + 1
}

///|
fn pattern_set_end(
  _state : @vm.State,
  pattern : Bytes,
  start : Int32,
) -> Int32 raise @vm.LuaError {
  let mut at = start + 1
  if at < pattern.length() && pattern[at] == '^'.to_int().to_byte() {
    at = at + 1
  }
  if at < pattern.length() && pattern[at] == ']'.to_int().to_byte() {
    at = at + 1
  }
  while at < pattern.length() {
    if pattern[at] == ']'.to_int().to_byte() {
      return at + 1
    }
    if pattern[at] == '%'.to_int().to_byte() {
      if at + 1 >= pattern.length() {
        raise @vm.LuaError(
          @vm.Value::str("malformed pattern (ends with '%')"),
          "",
        )
      }
      at = at + 2
    } else {
      at = at + 1
    }
  }
  raise @vm.LuaError(@vm.Value::str("malformed pattern (missing ']')"), "")
}

///|
fn pattern_single_match(
  value : Byte,
  pattern : Bytes,
  start : Int32,
  end : Int32,
) -> Bool {
  if pattern[start] == '.'.to_int().to_byte() {
    return true
  }
  if pattern[start] == '['.to_int().to_byte() {
    return pattern_set_matches(value, pattern, start, end - 1)
  }
  if pattern[start] == '%'.to_int().to_byte() {
    return pattern_class_matches(value, pattern[start + 1])
  }
  value == pattern[start]
}

///|
fn pattern_set_matches(
  value : Byte,
  pattern : Bytes,
  start : Int32,
  end : Int32,
) -> Bool {
  let negative = start + 1 < end && pattern[start + 1] == '^'.to_int().to_byte()
  let mut at = start + (if negative { 2 } else { 1 })
  let mut found = false
  while at < end {
    if pattern[at] == '%'.to_int().to_byte() && at + 1 < end {
      found = found || pattern_class_matches(value, pattern[at + 1])
      at = at + 2
    } else if at + 2 < end && pattern[at + 1] == '-'.to_int().to_byte() {
      found = found || (value >= pattern[at] && value <= pattern[at + 2])
      at = at + 3
    } else {
      found = found || value == pattern[at]
      at = at + 1
    }
  }
  if negative {
    !found
  } else {
    found
  }
}

///|
fn pattern_class_matches(value : Byte, class : Byte) -> Bool {
  let byte = value.to_int()
  let code = class.to_int()
  let lower_code = if code >= 65 && code <= 90 { code + 32 } else { code }
  let recognized = lower_code == 97 ||
    lower_code == 99 ||
    lower_code == 100 ||
    lower_code == 103 ||
    lower_code == 108 ||
    lower_code == 112 ||
    lower_code == 115 ||
    lower_code == 117 ||
    lower_code == 119 ||
    lower_code == 120
  let positive = match lower_code {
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
    _ => value == class
  }
  if recognized && code >= 65 && code <= 90 {
    !positive
  } else {
    positive
  }
}

///|
fn pattern_hit_values(source : Bytes, hit : PatternHit) -> Array[@vm.Value] {
  if hit.captures.length() == 0 {
    return [@vm.Value::bytes(source[hit.start:hit.end].to_owned())]
  }
  let values : Array[@vm.Value] = []
  for (first, last, position) in hit.captures {
    values.push(
      if position {
        @vm.Value::int(first.to_int64() + 1L)
      } else {
        @vm.Value::bytes(source[first:last].to_owned())
      },
    )
  }
  values
}

///|
fn pattern_capture_values(source : Bytes, hit : PatternHit) -> Array[@vm.Value] {
  if hit.captures.length() == 0 {
    return []
  }
  pattern_hit_values(source, hit)
}
