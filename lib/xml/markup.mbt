// MoonRoute infrastructure, no OSRM source.

///|
fn name_start(char : Char) -> Bool {
  let value = char.to_int()
  char == ':' ||
  char == '_' ||
  (char >= 'A' && char <= 'Z') ||
  (char >= 'a' && char <= 'z') ||
  (value >= 0xC0 && value <= 0xD6) ||
  (value >= 0xD8 && value <= 0xF6) ||
  (value >= 0xF8 && value <= 0x2FF) ||
  (value >= 0x370 && value <= 0x37D) ||
  (value >= 0x37F && value <= 0x1FFF) ||
  (value >= 0x200C && value <= 0x200D) ||
  (value >= 0x2070 && value <= 0x218F) ||
  (value >= 0x2C00 && value <= 0x2FEF) ||
  (value >= 0x3001 && value <= 0xD7FF) ||
  (value >= 0xF900 && value <= 0xFDCF) ||
  (value >= 0xFDF0 && value <= 0xFFFD) ||
  (value >= 0x10000 && value <= 0xEFFFF)
}

///|
fn name_character(char : Char) -> Bool {
  let value = char.to_int()
  name_start(char) ||
  char == '-' ||
  char == '.' ||
  (char >= '0' && char <= '9') ||
  value == 0xB7 ||
  (value >= 0x300 && value <= 0x36F) ||
  (value >= 0x203F && value <= 0x2040)
}

///|
priv struct MarkupCursor {
  chars : ArrayView[Char]
  mut index : Int32
  mut position : Position
}

///|
fn MarkupCursor::at(
  chars : ArrayView[Char],
  origin : Position,
  prefix_length : Int32,
) -> MarkupCursor {
  {
    chars,
    index: 0,
    position: { line: origin.line, column: origin.column + prefix_length, },
  }
}

///|
fn MarkupCursor::peek(self : MarkupCursor) -> Char {
  self.chars.get(self.index).unwrap_or('\u{0}')
}

///|
fn MarkupCursor::advance(self : MarkupCursor) -> Unit {
  let { line, column, } = self.position
  self.position = if self.peek() == '\n' {
    { line: line + 1, column: 1, }
  } else {
    { line, column: column + 1, }
  }
  self.index += 1
}

///|
fn MarkupCursor::take(self : MarkupCursor, char : Char) -> Bool {
  if self.peek() == char {
    self.advance()
    true
  } else {
    false
  }
}

///|
fn MarkupCursor::space(self : MarkupCursor) -> Bool {
  let first = self.index
  while xml_space(self.peek()) {
    self.advance()
  }
  self.index > first
}

///|
fn MarkupCursor::name(self : MarkupCursor) -> String raise XmlError {
  if !name_start(self.peek()) {
    raise self.position.error("invalid XML name")
  }
  let first = self.index
  self.advance()
  while name_character(self.peek()) {
    self.advance()
  }
  String::from_array(self.chars[first:self.index])
}

///|
fn MarkupCursor::quotation(self : MarkupCursor) -> Char raise XmlError {
  let quote = self.peek()
  if quote != '\'' && quote != '"' {
    raise self.position.error("expected a quoted value")
  }
  self.advance()
  quote
}

///|
fn MarkupCursor::literal(self : MarkupCursor) -> String raise XmlError {
  let quote = self.quotation()
  let first = self.index
  while self.peek() != quote && self.peek() != '\u{0}' {
    self.advance()
  }
  let value = String::from_array(self.chars[first:self.index])
  if !self.take(quote) {
    raise self.position.error("unterminated quoted value")
  }
  value
}

///|
fn Parser::parse_tag(self : Parser) -> Unit raise {
  let cursor = MarkupCursor::at(self.token[:], self.token_start, 1)
  if cursor.take('/') {
    let name_position = cursor.position
    let name = cursor.name()
    ignore(cursor.space())
    if cursor.peek() != '\u{0}' {
      raise cursor.position.error("invalid end tag")
    }
    if self.stack.last() != Some(name) {
      raise name_position.error("mismatched tag")
    }
    (self.handler.end_element)(name)
    ignore(self.stack.pop())
    return
  }

  let name = cursor.name()
  let attributes : Array[Attribute] = []
  let seen : Map[String, Unit] = Map([])
  while cursor.space() && cursor.peek() != '\u{0}' && cursor.peek() != '/' {
    let position = cursor.position
    let attribute_name = cursor.name()
    if seen.contains(attribute_name) {
      raise position.error("duplicate attribute")
    }
    seen[attribute_name] = ()
    ignore(cursor.space())
    if !cursor.take('=') {
      raise cursor.position.error("expected equals after attribute name")
    }
    ignore(cursor.space())
    let value = cursor.attribute_value()
    attributes.push({ name: attribute_name, value, })
  }
  let self_closing = cursor.take('/')
  if cursor.peek() != '\u{0}' {
    raise cursor.position.error("invalid start tag")
  }
  self.root_seen = true
  (self.handler.start_element)(name, attributes)
  if self_closing {
    (self.handler.end_element)(name)
  } else {
    self.stack.push(name)
  }
}

///|
fn MarkupCursor::attribute_value(self : MarkupCursor) -> String raise XmlError {
  let quote = self.quotation()
  let output = StringBuilder()
  while self.peek() != quote {
    let char = self.peek()
    let position = self.position
    if char == '\u{0}' {
      raise position.error("unterminated attribute value")
    }
    self.advance()
    if char == '&' {
      let first = self.index
      while self.peek() != ';' {
        let next = self.peek()
        if next == quote || next == '\u{0}' || next == '&' || xml_space(next) {
          raise self.position.error("invalid entity reference")
        }
        self.advance()
      }
      output.write_char(
        decode_reference(self.chars[first:self.index], position),
      )
      self.advance()
    } else {
      output.write_char(if xml_space(char) { ' ' } else { char })
    }
  }
  self.advance()
  output.to_string()
}

///|
fn decode_reference(
  chars : ArrayView[Char],
  position : Position,
) -> Char raise XmlError {
  if chars is ['#', .. rest] {
    let (radix, digits) = match rest {
      ['x', .. digits] => (16, digits)
      _ => (10, rest)
    }
    let mut value = 0
    if digits.is_empty() {
      raise position.error("invalid character reference")
    }
    for digit in digits {
      let number = if digit >= '0' && digit <= '9' {
        digit.to_int() - '0'.to_int()
      } else if digit >= 'a' && digit <= 'f' {
        digit.to_int() - 'a'.to_int() + 10
      } else if digit >= 'A' && digit <= 'F' {
        digit.to_int() - 'A'.to_int() + 10
      } else {
        radix
      }
      if number >= radix || value > (0x10FFFF - number) / radix {
        raise position.error("invalid character reference")
      }
      value = value * radix + number
    }
    if !xml_character(value) {
      raise position.error("invalid character reference")
    }
    return value.unsafe_to_char()
  }
  if chars.is_empty() || !name_start(chars[0]) {
    raise position.error("invalid entity reference")
  }
  for char in chars {
    if !name_character(char) {
      raise position.error("invalid entity reference")
    }
  }
  match String::from_array(chars) {
    "lt" => '<'
    "gt" => '>'
    "amp" => '&'
    "quot" => '"'
    "apos" => '\''
    _ => raise position.error("undefined entity")
  }
}

///|
fn Parser::parse_instruction(self : Parser) -> Unit raise XmlError {
  let cursor = MarkupCursor::at(self.token[:], self.token_start, 2)
  let target = cursor.name()
  let space = cursor.space()
  if target.to_lower() != "xml" {
    if !space && cursor.peek() != '\u{0}' {
      raise cursor.position.error("invalid processing instruction")
    }
    return
  }
  if target != "xml" ||
    self.token_start.line != 1 ||
    self.token_start.column != 1 {
    raise self.token_start.error("misplaced XML declaration")
  }
  if !space || cursor.name() != "version" {
    raise cursor.position.error("expected XML version")
  }
  let version_position = cursor.position
  let version = cursor.declaration_value()
  if !version.has_prefix("1.") {
    raise version_position.error("invalid XML version")
  }
  let mut encoding_allowed = true
  let mut standalone_allowed = true
  while cursor.space() && cursor.peek() != '\u{0}' {
    let position = cursor.position
    let name = cursor.name()
    let value = cursor.declaration_value()
    if name == "encoding" && encoding_allowed {
      match value.to_lower() {
        "utf-8" => ()
        "us-ascii" => self.ascii_only = true
        _ => raise position.error("unsupported encoding")
      }
      encoding_allowed = false
    } else if name == "standalone" &&
      standalone_allowed &&
      (value == "yes" || value == "no") {
      encoding_allowed = false
      standalone_allowed = false
    } else {
      raise position.error("invalid XML declaration")
    }
  }
  if cursor.peek() != '\u{0}' {
    raise cursor.position.error("invalid XML declaration")
  }
}

///|
fn MarkupCursor::declaration_value(
  self : MarkupCursor,
) -> String raise XmlError {
  ignore(self.space())
  if !self.take('=') {
    raise self.position.error("expected equals in XML declaration")
  }
  ignore(self.space())
  self.literal()
}

///|
fn Parser::parse_doctype_header(self : Parser) -> Unit raise XmlError {
  let cursor = MarkupCursor::at(self.token[:], self.token_start, 9)
  if !cursor.space() {
    raise cursor.position.error("expected doctype name")
  }
  ignore(cursor.name())
  let space = cursor.space()
  if cursor.peek() == '\u{0}' {
    return
  }
  if !space {
    raise cursor.position.error("invalid doctype")
  }
  let kind = cursor.name()
  if (kind != "SYSTEM" && kind != "PUBLIC") || !cursor.space() {
    raise cursor.position.error("invalid doctype identifier")
  }
  ignore(cursor.literal())
  if kind == "PUBLIC" {
    if !cursor.space() {
      raise cursor.position.error("expected system identifier")
    }
    ignore(cursor.literal())
  }
  ignore(cursor.space())
  if cursor.peek() != '\u{0}' {
    raise cursor.position.error("invalid doctype")
  }
}
