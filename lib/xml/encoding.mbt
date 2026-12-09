// MoonRoute infrastructure, no OSRM source.

///|
fn xml_character(value : Int32) -> Bool {
  value == 9 ||
  value == 10 ||
  value == 13 ||
  (value >= 0x20 && value <= 0xD7FF) ||
  (value >= 0xE000 && value <= 0xFFFD) ||
  (value >= 0x10000 && value <= 0x10FFFF)
}

///|
fn Parser::read_byte(self : Parser, byte : Int32) -> Unit raise {
  if self.utf8_remaining != 0 {
    if byte < self.utf8_min_byte || byte > self.utf8_max_byte {
      raise self.position.error("invalid UTF-8")
    }
    self.utf8_value = (self.utf8_value << 6) | (byte & 0x3F)
    self.utf8_remaining -= 1
    self.utf8_min_byte = 0x80
    self.utf8_max_byte = 0xBF
    if self.utf8_remaining == 0 {
      self.accept_character(self.utf8_value)
    }
  } else if byte < 0x80 {
    self.accept_character(byte)
  } else if self.ascii_only {
    raise self.position.error("invalid US-ASCII byte")
  } else if byte >= 0xC2 && byte <= 0xDF {
    self.utf8_value = byte & 0x1F
    self.utf8_remaining = 1
  } else if byte >= 0xE0 && byte <= 0xEF {
    self.utf8_value = byte & 0x0F
    self.utf8_remaining = 2
    if byte == 0xE0 {
      self.utf8_min_byte = 0xA0
    } else if byte == 0xED {
      self.utf8_max_byte = 0x9F
    }
  } else if byte >= 0xF0 && byte <= 0xF4 {
    self.utf8_value = byte & 7
    self.utf8_remaining = 3
    if byte == 0xF0 {
      self.utf8_min_byte = 0x90
    } else if byte == 0xF4 {
      self.utf8_max_byte = 0x8F
    }
  } else {
    raise self.position.error("invalid UTF-8")
  }
}

///|
fn Parser::accept_character(self : Parser, value : Int32) -> Unit raise {
  if self.first_character {
    self.first_character = false
    if value == 0xFEFF {
      return
    }
  }
  if !xml_character(value) {
    raise self.position.error("illegal XML character")
  }
  let char = value.unsafe_to_char()
  let after_cr = self.previous_cr
  // CDATA retains its literal content. Line counting still treats CRLF as one break.
  if self.mode is Cdata(_) {
    self.scan_character(char)
  } else if char == '\r' {
    self.scan_character('\n')
  } else if !(after_cr && char == '\n') {
    self.scan_character(char)
  }
  self.previous_cr = char == '\r'
  let { line, column, } = self.position
  self.position = match char {
    '\r' => { line: line + 1, column: 1, }
    '\n' if after_cr => self.position
    '\n' => { line: line + 1, column: 1, }
    _ => { line, column: column + 1, }
  }
}
