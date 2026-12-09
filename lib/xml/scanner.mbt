// MoonRoute infrastructure, no OSRM source.

///|
fn xml_space(char : Char) -> Bool {
  char == ' ' || char == '\t' || char == '\n' || char == '\r'
}

///|
fn Parser::flush_text(self : Parser) -> Unit raise {
  if self.text_length != 0 {
    let value = self.text.to_string()
    self.text.reset(keep_capacity=true)
    self.text_length = 0
    (self.handler.character_data)(value)
  }
}

///|
fn Parser::append_text(self : Parser, char : Char) -> Unit raise {
  self.text.write_char(char)
  self.text_length += 1
  if self.text_length == 4096 {
    self.flush_text()
  }
}

///|
fn Parser::scan_character(self : Parser, char : Char) -> Unit raise {
  match self.mode {
    Text => self.scan_text(char)
    Reference =>
      if char == ';' {
        self.append_text(decode_reference(self.token[:], self.token_start))
        self.token = []
        self.mode = Text
      } else if char == '<' || char == '&' || xml_space(char) {
        raise self.position.error("invalid entity reference")
      } else {
        self.token.push(char)
      }
    Open =>
      match char {
        '!' => self.mode = DeclarationPrefix
        '?' => self.mode = Instruction(false)
        '/' => {
          self.token.push(char)
          self.mode = Tag(None)
        }
        _ =>
          if name_start(char) {
            if self.root_seen && self.stack.is_empty() {
              raise self.token_start.error("multiple root elements")
            }
            self.token.push(char)
            self.mode = Tag(None)
          } else {
            raise self.position.error("invalid element name")
          }
      }
    DeclarationPrefix => self.scan_declaration_prefix(char)
    Tag(quote) => self.scan_tag(char, quote)
    Instruction(question) =>
      if question && char == '>' {
        self.parse_instruction()
        self.token = []
        self.mode = Text
      } else {
        if question {
          self.token.push('?')
        }
        if char != '?' {
          self.token.push(char)
        }
        self.mode = Instruction(char == '?')
      }
    Comment(dashes) => self.scan_comment(char, dashes, false)
    Cdata(brackets) => self.scan_cdata(char, brackets)
    DoctypeHeader(quote) => self.scan_doctype_header(char, quote)
    DoctypeSubset =>
      match char {
        ']' => self.mode = DoctypeEnd
        '<' => self.mode = DoctypeMarkup(0)
        '\'' | '"' => self.mode = DoctypeQuote(char)
        _ => ()
      }
    DoctypeQuote(quote) => if char == quote { self.mode = DoctypeSubset }
    DoctypeMarkup(prefix) =>
      self.mode = match (prefix, char) {
        (0, '?') => DoctypeInstruction(false)
        (0, '!') => DoctypeMarkup(1)
        (1, '-') => DoctypeMarkup(2)
        (2, '-') => DoctypeComment(0)
        (_, '\'' | '"') => DoctypeQuote(char)
        (_, ']') => DoctypeEnd
        _ => DoctypeSubset
      }
    DoctypeComment(dashes) => self.scan_comment(char, dashes, true)
    DoctypeInstruction(question) =>
      self.mode = if question && char == '>' {
        DoctypeSubset
      } else {
        DoctypeInstruction(char == '?')
      }
    DoctypeEnd =>
      if char == '>' {
        self.mode = Text
      } else if !xml_space(char) {
        raise self.position.error("invalid doctype ending")
      }
  }
}

///|
fn Parser::scan_text(self : Parser, char : Char) -> Unit raise {
  if char == '<' {
    self.flush_text()
    self.text_brackets = 0
    self.token_start = self.position
    self.mode = Open
  } else if self.stack.is_empty() {
    if !xml_space(char) {
      raise self.position.error("text outside root element")
    }
  } else if char == '&' {
    self.text_brackets = 0
    self.token_start = self.position
    self.mode = Reference
  } else {
    if char == '>' && self.text_brackets == 2 {
      raise self.position.error("CDATA closing delimiter in text")
    }
    self.text_brackets = if char == ']' {
      if self.text_brackets < 2 {
        self.text_brackets + 1
      } else {
        2
      }
    } else {
      0
    }
    self.append_text(char)
  }
}

///|
fn Parser::scan_declaration_prefix(
  self : Parser,
  char : Char,
) -> Unit raise XmlError {
  self.token.push(char)
  let prefix = String::from_array(self.token)
  match prefix {
    "--" => {
      self.token = []
      self.mode = Comment(0)
    }
    "[CDATA[" => {
      if self.stack.is_empty() {
        raise self.token_start.error("CDATA outside root element")
      }
      self.token = []
      self.mode = Cdata(0)
    }
    "DOCTYPE" => {
      if self.root_seen || self.doctype_seen {
        raise self.token_start.error("misplaced doctype")
      }
      self.doctype_seen = true
      self.token = []
      self.mode = DoctypeHeader(None)
    }
    _ =>
      if !"--".has_prefix(prefix) &&
        !"[CDATA[".has_prefix(prefix) &&
        !"DOCTYPE".has_prefix(prefix) {
        raise self.position.error("invalid markup declaration")
      }
  }
}

///|
fn Parser::scan_tag(self : Parser, char : Char, quote : Char?) -> Unit raise {
  if char == '<' {
    let message = if quote is Some(_) {
      "less-than in attribute value"
    } else {
      "less-than in tag"
    }
    raise self.position.error(message)
  }
  match quote {
    Some(delimiter) => {
      if char == delimiter {
        self.mode = Tag(None)
      }
      self.token.push(char)
    }
    None =>
      match char {
        '>' => {
          self.parse_tag()
          self.token = []
          self.mode = Text
        }
        '\'' | '"' => {
          self.token.push(char)
          self.mode = Tag(Some(char))
        }
        _ => self.token.push(char)
      }
  }
}

///|
fn Parser::scan_comment(
  self : Parser,
  char : Char,
  dashes : Int32,
  in_doctype : Bool,
) -> Unit raise XmlError {
  if dashes == 2 {
    if char != '>' {
      raise self.position.error("double hyphen in comment")
    }
    self.mode = if in_doctype { DoctypeSubset } else { Text }
  } else {
    let count = if char == '-' { dashes + 1 } else { 0 }
    self.mode = if in_doctype { DoctypeComment(count) } else { Comment(count) }
  }
}

///|
fn Parser::scan_cdata(
  self : Parser,
  char : Char,
  brackets : Int32,
) -> Unit raise {
  if char == ']' {
    if brackets == 2 {
      self.append_text(']')
    } else {
      self.mode = Cdata(brackets + 1)
    }
  } else if char == '>' && brackets == 2 {
    self.flush_text()
    self.mode = Text
  } else {
    for _ in 0..<brackets {
      self.append_text(']')
    }
    self.append_text(char)
    self.mode = Cdata(0)
  }
}

///|
fn Parser::scan_doctype_header(
  self : Parser,
  char : Char,
  quote : Char?,
) -> Unit raise XmlError {
  match quote {
    Some(delimiter) => {
      self.token.push(char)
      if char == delimiter {
        self.mode = DoctypeHeader(None)
      }
    }
    None =>
      match char {
        '[' | '>' => {
          self.parse_doctype_header()
          self.token = []
          self.mode = if char == '[' { DoctypeSubset } else { Text }
        }
        '\'' | '"' => {
          self.token.push(char)
          self.mode = DoctypeHeader(Some(char))
        }
        _ => self.token.push(char)
      }
  }
}
