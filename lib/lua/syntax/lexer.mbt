// Ported from Lua 5.4.7 (MIT): lua/src/llex.c, lua/src/lctype.c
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
priv enum TokenValue {
  Plain
  Numeral(Number)
  Quoted(Bytes)
}

///|
priv struct Token {
  kind : String
  text : String
  line : Int32
  end_line : Int32
  value : TokenValue
}

///|
priv struct Lexer {
  source : Bytes
  display : String
  strings : Map[Bytes, Bytes]
  mut index : Int32
  mut line : Int32
}

///|
fn Lexer::intern_string(self : Lexer, value : Bytes) -> Bytes {
  match self.strings.get(value) {
    Some(interned) => interned
    None => {
      self.strings.set(value, value)
      value
    }
  }
}

///|
fn syntax_error(
  display : String,
  line : Int32,
  message : String,
) -> SyntaxError {
  SyntaxError("\{display}:\{line}: \{message}")
}

///|
fn token_near(token : Token) -> String {
  if token.kind == "eof" {
    "<eof>"
  } else {
    "'\{token.text}'"
  }
}

///|
fn Lexer::peek(self : Lexer, offset~ : Int32 = 0) -> Int32 {
  match self.source.get(self.index + offset) {
    Some(byte) => byte.to_int()
    None => -1
  }
}

///|
fn Lexer::newline(self : Lexer) -> Unit {
  let first = self.peek()
  self.index += 1
  let second = self.peek()
  if is_newline(second) && second != first {
    self.index += 1
  }
  self.line += 1
}

///|
fn is_newline(byte : Int32) -> Bool {
  byte == 10 || byte == 13
}

///|
fn is_lua_space(byte : Int32) -> Bool {
  byte == 32 || (byte >= 9 && byte <= 13)
}

///|
fn is_digit(byte : Int32) -> Bool {
  byte >= 48 && byte <= 57
}

///|
fn is_letter(byte : Int32) -> Bool {
  (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) || byte == 95
}

///|
fn hex_value(byte : Int32) -> Int32 {
  if is_digit(byte) {
    byte - 48
  } else {
    let lower = byte | 32
    if lower >= 97 && lower <= 102 {
      lower - 87
    } else {
      -1
    }
  }
}

///|
fn diagnostic_text(bytes : BytesView) -> String {
  let mut end = 0
  while end < bytes.length() && bytes[end] != b'\x00' {
    end += 1
  }
  @utf8.decode_lossy(bytes[:end])
}

///|
fn Lexer::token(
  self : Lexer,
  kind : String,
  start : Int32,
  line : Int32,
  value~ : TokenValue = Plain,
) -> Token {
  {
    kind,
    text: diagnostic_text(self.source[start:self.index]),
    line,
    end_line: self.line,
    value,
  }
}

///|
fn Lexer::error(self : Lexer, message : String, near : String) -> SyntaxError {
  syntax_error(self.display, self.line, "\{message} near \{near}")
}

///|
fn Lexer::skip_line(self : Lexer) -> Unit {
  while self.peek() >= 0 && !is_newline(self.peek()) {
    self.index += 1
  }
}

///|
// Counts the equals signs between the two brackets at the current byte.
fn Lexer::bracket(self : Lexer, bracket : Int32) -> (Int32, Bool) {
  let mut count = 0
  while self.peek(offset=count + 1) == 61 {
    count += 1
  }
  (count, self.peek(offset=count + 1) == bracket)
}

///|
fn Lexer::long_literal(
  self : Lexer,
  level : Int32,
  comment : Bool,
) -> Bytes raise SyntaxError {
  let start_line = self.line
  let contents : Array[Byte] = []
  self.index += level + 2
  if is_newline(self.peek()) {
    self.newline()
  }
  while self.peek() >= 0 {
    let byte = self.peek()
    if is_newline(byte) {
      self.newline()
      if !comment {
        contents.push(b'\n')
      }
    } else if byte == 93 {
      let (count, closed) = self.bracket(93)
      if closed && count == level {
        self.index += level + 2
        return Bytes::from_array(contents)
      }
      if !comment {
        for _ in 0..<=count {
          contents.push(self.source[self.index])
          self.index += 1
        }
      } else {
        self.index += count + 1
      }
    } else {
      if !comment {
        contents.push(byte.to_byte())
      }
      self.index += 1
    }
  }
  let kind = if comment { "comment" } else { "string" }
  raise self.error(
    "unfinished long \{kind} (starting at line \{start_line})",
    "<eof>",
  )
}

///|
fn Lexer::require_escape(
  self : Lexer,
  valid : Bool,
  message : String,
  buffer : Array[Byte],
) -> Unit raise SyntaxError {
  if !valid {
    if self.peek() >= 0 {
      buffer.push(self.source[self.index])
    }
    raise self.error(
      message,
      "'\{diagnostic_text(Bytes::from_array(buffer)[:])}'",
    )
  }
}

///|
fn Lexer::escape(self : Lexer, buffer : Array[Byte]) -> Unit raise SyntaxError {
  let start = buffer.length()
  buffer.push(b'\\')
  self.index += 1
  let code = self.peek()
  let simple = match code {
    97 => 7
    98 => 8
    102 => 12
    110 => 10
    114 => 13
    116 => 9
    118 => 11
    92 | 34 | 39 => code
    _ => -1
  }
  if simple >= 0 {
    buffer[start] = simple.to_byte()
    self.index += 1
  } else if is_newline(code) {
    buffer[start] = b'\n'
    self.newline()
  } else if code == 122 {
    buffer.truncate(start)
    self.index += 1
    while is_lua_space(self.peek()) {
      if is_newline(self.peek()) {
        self.newline()
      } else {
        self.index += 1
      }
    }
  } else if code == 120 {
    let mut value = 0
    for _ in 0..<2 {
      buffer.push(self.source[self.index])
      self.index += 1
      let digit = hex_value(self.peek())
      self.require_escape(digit >= 0, "hexadecimal digit expected", buffer)
      value = value * 16 + digit
    }
    self.index += 1
    buffer.truncate(start)
    buffer.push(value.to_byte())
  } else if code == 117 {
    buffer.push(b'u')
    self.index += 1
    self.require_escape(self.peek() == 123, "missing '{'", buffer)
    buffer.push(b'{')
    self.index += 1
    self.require_escape(
      hex_value(self.peek()) >= 0,
      "hexadecimal digit expected",
      buffer,
    )
    let mut value = 0
    while hex_value(self.peek()) >= 0 {
      self.require_escape(value <= 0x07ffffff, "UTF-8 value too large", buffer)
      value = value * 16 + hex_value(self.peek())
      buffer.push(self.source[self.index])
      self.index += 1
    }
    self.require_escape(self.peek() == 125, "missing '}'", buffer)
    self.index += 1
    buffer.truncate(start)
    append_extended_utf8(buffer, value)
  } else if code >= 0 {
    self.require_escape(is_digit(code), "invalid escape sequence", buffer)
    let mut value = 0
    for _ in 0..<3 {
      if !is_digit(self.peek()) {
        break
      }
      value = value * 10 + self.peek() - 48
      buffer.push(self.source[self.index])
      self.index += 1
    }
    self.require_escape(value <= 255, "decimal escape too large", buffer)
    buffer.truncate(start)
    buffer.push(value.to_byte())
  }
}

///|
fn append_extended_utf8(bytes : Array[Byte], value : Int32) -> Unit {
  if value < 128 {
    bytes.push(value.to_byte())
    return
  }
  let mut count = 2
  let mut capacity = 0x7ff
  while count < 6 && value > capacity {
    count += 1
    capacity = (capacity << 5) | 31
  }
  let lead = (0xff << (8 - count)) & 0xff
  bytes.push((lead | (value >> ((count - 1) * 6))).to_byte())
  for index in 1..<count {
    bytes.push((0x80 | ((value >> ((count - 1 - index) * 6)) & 63)).to_byte())
  }
}

///|
fn Lexer::quoted(self : Lexer, quote : Int32) -> Token raise SyntaxError {
  let line = self.line
  let buffer : Array[Byte] = [quote.to_byte()]
  self.index += 1
  while self.peek() != quote {
    let byte = self.peek()
    if byte < 0 {
      raise self.error("unfinished string", "<eof>")
    } else if is_newline(byte) {
      raise self.error(
        "unfinished string",
        "'\{diagnostic_text(Bytes::from_array(buffer)[:])}'",
      )
    } else if byte == 92 {
      self.escape(buffer)
    } else {
      buffer.push(byte.to_byte())
      self.index += 1
    }
  }
  self.index += 1
  let bytes = Bytes::from_array(buffer)
  buffer.push(quote.to_byte())
  {
    kind: "string",
    text: diagnostic_text(Bytes::from_array(buffer)[:]),
    line,
    end_line: self.line,
    value: Quoted(self.intern_string(bytes[1:].to_owned())),
  }
}

///|
fn Lexer::number(self : Lexer, start : Int32) -> Token raise SyntaxError {
  let first = self.peek()
  self.index += 1
  let hexadecimal = first == 48 && (self.peek() | 32) == 120
  let exponent = if hexadecimal { 112 } else { 101 }
  if hexadecimal {
    self.index += 1
  }
  while self.peek() >= 0 {
    let byte = self.peek()
    if (byte | 32) == exponent {
      self.index += 1
      if self.peek() == 43 || self.peek() == 45 {
        self.index += 1
      }
    } else if hex_value(byte) >= 0 || byte == 46 {
      self.index += 1
    } else {
      break
    }
  }
  if is_letter(self.peek()) {
    self.index += 1
  }
  match parse_number(self.source[start:self.index].to_owned()) {
    Some(number) =>
      self.token("number", start, self.line, value=Numeral(number))
    None => {
      let raw = diagnostic_text(self.source[start:self.index])
      raise self.error("malformed number", "'\{raw}'")
    }
  }
}

///|
fn Lexer::next_token(self : Lexer) -> Token raise SyntaxError {
  while true {
    let byte = self.peek()
    if is_newline(byte) {
      self.newline()
    } else if is_lua_space(byte) {
      self.index += 1
    } else if byte == 45 && self.peek(offset=1) == 45 {
      self.index += 2
      if self.peek() == 91 && self.bracket(91) is (level, true) {
        ignore(self.long_literal(level, true))
      } else {
        self.skip_line()
      }
    } else {
      break
    }
  }
  let start = self.index
  let line = self.line
  let byte = self.peek()
  if byte < 0 {
    return { kind: "eof", text: "<eof>", line, end_line: line, value: Plain, }
  }
  if is_letter(byte) {
    self.index += 1
    while is_letter(self.peek()) || is_digit(self.peek()) {
      self.index += 1
    }
    let word = diagnostic_text(self.source[start:self.index])
    return {
      kind: if is_keyword(word) {
        "keyword"
      } else {
        "name"
      },
      text: word,
      line,
      end_line: line,
      value: Plain,
    }
  }
  if is_digit(byte) {
    return self.number(start)
  }
  if byte == 46 && is_digit(self.peek(offset=1)) {
    self.index += 1
    return self.number(start)
  }
  if byte == 34 || byte == 39 {
    return self.quoted(byte)
  }
  if byte == 91 {
    let (level, valid) = self.bracket(91)
    if valid {
      let contents = self.long_literal(level, false)
      return self.token(
        "string",
        start,
        line,
        value=Quoted(self.intern_string(contents)),
      )
    }
    if level > 0 {
      let raw = diagnostic_text(self.source[start:start + level + 1])
      raise self.error("invalid long string delimiter", "'\{raw}'")
    }
  }
  self.index += 1
  let second = self.peek()
  if (second == 61 && (byte == 61 || byte == 60 || byte == 62 || byte == 126)) ||
    (
      byte == second &&
      (byte == 47 || byte == 60 || byte == 62 || byte == 58 || byte == 46)
    ) {
    self.index += 1
    if byte == 46 && self.peek() == 46 {
      self.index += 1
    }
  }
  if byte < 32 || byte > 126 {
    { kind: "symbol", text: "<\\\{byte}>", line, end_line: line, value: Plain, }
  } else {
    self.token("symbol", start, line)
  }
}

///|
test "equal string constants share their byte storage" {
  let lexer = Lexer::{
    source: b"'highway' \"highway\"",
    display: "=interned-strings",
    strings: {},
    index: 0,
    line: 1,
  }
  let first = lexer.next_token()
  let second = lexer.next_token()
  match (first.value, second.value) {
    (Quoted(first_bytes), Quoted(second_bytes)) =>
      assert_true(physical_equal(first_bytes, second_bytes))
    _ => fail("expected string constants")
  }
}

///|
fn is_keyword(word : String) -> Bool {
  match word {
    "and"
    | "break"
    | "do"
    | "else"
    | "elseif"
    | "end"
    | "false"
    | "for"
    | "function"
    | "goto"
    | "if"
    | "in"
    | "local"
    | "nil"
    | "not"
    | "or"
    | "repeat"
    | "return"
    | "then"
    | "true"
    | "until"
    | "while" => true
    _ => false
  }
}
