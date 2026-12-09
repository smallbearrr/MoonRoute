// MoonRoute infrastructure, no OSRM source.

///|
pub(all) struct Attribute {
  name : String
  value : String
}

///|
pub(all) struct Handler {
  start_element : (String, Array[Attribute]) -> Unit raise
  end_element : (String) -> Unit raise
  character_data : (String) -> Unit raise
}

///|
pub suberror XmlError {
  XmlError(String, line~ : Int32, column~ : Int32)
}

///|
pub fn XmlError::to_string(error : XmlError) -> String {
  match error {
    XmlError(message, line~, column~) =>
      "\{message} at line \{line} column \{column}"
  }
}

///|
priv struct Position {
  line : Int32
  column : Int32
}

///|
fn Position::error(self : Position, message : String) -> XmlError {
  XmlError(message, line=self.line, column=self.column)
}

///|
priv enum Scan {
  Text
  Reference
  Open
  DeclarationPrefix
  Tag(Char?)
  Instruction(Bool)
  Comment(Int32)
  Cdata(Int32)
  DoctypeHeader(Char?)
  DoctypeSubset
  DoctypeQuote(Char)
  DoctypeMarkup(Int32)
  DoctypeComment(Int32)
  DoctypeInstruction(Bool)
  DoctypeEnd
}

///|
pub struct Parser {
  priv handler : Handler
  priv stack : Array[String]
  priv mut root_seen : Bool
  priv mut doctype_seen : Bool
  priv mut failure : Error?
  priv mut finish_failure : XmlError?
  priv mut ended : Bool
  priv mut position : Position
  priv mut previous_cr : Bool
  priv mut first_character : Bool
  priv mut ascii_only : Bool
  priv mut utf8_remaining : Int32
  priv mut utf8_value : Int32
  priv mut utf8_min_byte : Int32
  priv mut utf8_max_byte : Int32
  priv mut mode : Scan
  priv mut token_start : Position
  priv mut token : Array[Char]
  priv text : StringBuilder
  priv mut text_length : Int32
  priv mut text_brackets : Int32
}

///|
pub fn Parser::new(handler : Handler) -> Parser {
  let origin = { line: 1, column: 1, }
  {
    handler,
    stack: [],
    root_seen: false,
    doctype_seen: false,
    failure: None,
    finish_failure: None,
    ended: false,
    position: origin,
    previous_cr: false,
    first_character: true,
    ascii_only: false,
    utf8_remaining: 0,
    utf8_value: 0,
    utf8_min_byte: 0x80,
    utf8_max_byte: 0xBF,
    mode: Text,
    token_start: origin,
    token: [],
    text: StringBuilder(),
    text_length: 0,
    text_brackets: 0,
  }
}

///|
pub fn Parser::line(self : Parser) -> Int32 {
  self.position.line
}

///|
pub fn Parser::column(self : Parser) -> Int32 {
  self.position.column
}

///|
pub fn Parser::feed(self : Parser, chunk : BytesView) -> Unit raise {
  if self.failure is Some(error) {
    raise error
  }
  if self.ended {
    let error = self.position.error("input already finished")
    self.failure = Some(error)
    raise error
  }
  try {
    for index in 0..<chunk.length() {
      self.read_byte(chunk[index].to_int())
    }
  } catch {
    error => {
      self.failure = Some(error)
      if error is XmlError(_, line~, column~) {
        self.position = { line, column, }
      }
      raise error
    }
  }
}

///|
pub fn Parser::finish(self : Parser) -> Unit raise XmlError {
  if self.failure is Some(XmlError(_, line~, column~) as error) {
    ignore((line, column))
    raise error
  }
  if self.finish_failure is Some(error) {
    raise error
  }
  let error = if self.failure is Some(_) {
    Some(self.position.error("a handler stopped parsing"))
  } else if self.utf8_remaining != 0 {
    Some(self.position.error("invalid UTF-8"))
  } else if self.mode is Reference {
    Some(self.token_start.error("invalid entity reference"))
  } else if !(self.mode is Text) {
    Some(self.token_start.error("unterminated markup"))
  } else if !self.root_seen {
    Some(self.position.error("document is empty"))
  } else if !self.stack.is_empty() {
    Some(self.position.error("unclosed root element"))
  } else {
    None
  }
  if error is Some(error) {
    self.finish_failure = Some(error)
    if self.failure is None {
      self.failure = Some(error)
    }
    raise error
  }
  self.ended = true
}

///|
pub fn parse_all(input : BytesView, handler : Handler) -> Unit raise {
  let parser = Parser::new(handler)
  parser.feed(input)
  parser.finish()
}
