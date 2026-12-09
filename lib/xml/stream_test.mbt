// MoonRoute infrastructure, no OSRM source.

///|
suberror CallbackFailure {
  CallbackFailure
}

///|
test "parses many sibling elements without recursion" {
  let mut starts = 0
  let parser = @xml.Parser::new({
    start_element: (_name, _attributes) => starts += 1,
    end_element: _name => (),
    character_data: _text => (),
  })
  let bytes = b"<r>" + b"<x/>".repeat(10000) + b"</r>"
  parser.feed(bytes[:])
  parser.finish()
  assert_eq(starts, 10001)
}

///|
test "parses deeply nested elements without using the call stack" {
  let mut ends = 0
  let parser = @xml.Parser::new({
    start_element: (_, _) => (),
    end_element: _ => ends += 1,
    character_data: _ => (),
  })
  for _ in 0..<10000 {
    parser.feed(b"<x>"[:])
  }
  for _ in 0..<10000 {
    parser.feed(b"</x>"[:])
  }
  parser.finish()
  assert_eq(ends, 10000)
}

///|
test "passes callback errors through unchanged" {
  let parser = @xml.Parser::new({
    start_element: (_name, _attributes) => raise CallbackFailure,
    end_element: _name => (),
    character_data: _text => (),
  })
  let caught = try {
    parser.feed(@utf8.encode("<r/>")[:])
    false
  } catch {
    CallbackFailure => true
    _ => false
  }
  assert_true(caught)
}

///|
test "repeats the first parser error after failure" {
  let mut starts = 0
  let parser = @xml.Parser::new({
    start_element: (_name, _attributes) => starts += 1,
    end_element: _name => (),
    character_data: _text => (),
  })
  let first = try {
    parser.feed(@utf8.encode("<r></x>")[:])
    ""
  } catch {
    @xml.XmlError::XmlError(message, line~, column~) =>
      "\{message} at \{line}:\{column}"
    _ => "unexpected error"
  }
  let second = try {
    parser.feed(@utf8.encode("<ignored/>")[:])
    ""
  } catch {
    @xml.XmlError::XmlError(message, line~, column~) =>
      "\{message} at \{line}:\{column}"
    _ => "unexpected error"
  }
  assert_eq(first, "mismatched tag at 1:6")
  assert_eq(first, second)
  assert_eq(starts, 1)
  assert_eq(parser.line(), 1)
  assert_eq(parser.column(), 6)
}

///|
test "accepts a leading byte order mark" {
  let events : Array[String] = []
  @xml.parse_all(@utf8.encode("\u{FEFF}<r/>")[:], {
    start_element: (name, _attributes) => events.push("start:" + name),
    end_element: name => events.push("end:" + name),
    character_data: _text => (),
  })
  assert_eq(events.length(), 2)
}
