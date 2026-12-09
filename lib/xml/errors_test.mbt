// MoonRoute infrastructure, no OSRM source.

///|
fn quiet_handler() -> @xml.Handler {
  {
    start_element: (_, _) => (),
    end_element: _ => (),
    character_data: _ => (),
  }
}

///|
fn assert_xml_error(
  bytes : Bytes,
  expected_message : String,
  expected_line : Int32,
  expected_column : Int32,
) -> Unit raise {
  for split_bytes in [false, true] {
    let parser = @xml.Parser::new(quiet_handler())
    let outcome = try {
      if split_bytes {
        for index in 0..<bytes.length() {
          parser.feed(bytes[index:index + 1])
        }
      } else {
        parser.feed(bytes[:])
      }
      parser.finish()
      None
    } catch {
      @xml.XmlError::XmlError(message, line~, column~) =>
        Some((message, line, column))
      error => raise error
    }
    assert_eq(outcome, Some((expected_message, expected_line, expected_column)))
  }
}

///|
test "reports the positions of malformed documents" {
  let cases = [
    ("", "document is empty", 1, 1),
    ("<r>\n", "unclosed root element", 2, 1),
    ("<r>\r\n</x>", "mismatched tag", 2, 3),
    ("<r>\r  & bad</r>", "invalid entity reference", 2, 4),
    ("<r>\n  &missing;</r>", "undefined entity", 2, 3),
    ("<r>\n  &#x110000;</r>", "invalid character reference", 2, 3),
    ("<r>\n  &#0;</r>", "invalid character reference", 2, 3),
    ("<r>\n  &#;</r>", "invalid character reference", 2, 3),
    ("<r>\n  &#99999999999999;</r>", "invalid character reference", 2, 3),
    ("<r\n a='x<y'/>", "less-than in attribute value", 2, 6),
    ("<r a='x'\n a='y'/>", "duplicate attribute", 2, 2),
    ("<r/>\n  <x/>", "multiple root elements", 2, 3),
    ("<r/>\r \tx", "text outside root element", 2, 3),
    ("<r>\n😀\u{1}</r>", "illegal XML character", 2, 2),
    ("<r>\n<!--\u{0}--></r>", "illegal XML character", 2, 5),
    ("<r>\n<![CDATA[missing", "unterminated markup", 2, 1),
    ("<r>\n a]]></r>", "CDATA closing delimiter in text", 2, 5),
    ("<r>\n &amp", "invalid entity reference", 2, 2),
  ]
  for (document, message, line, column) in cases {
    assert_xml_error(@utf8.encode(document), message, line, column)
  }
}

///|
test "reports malformed and incomplete UTF-8 at the first byte" {
  let prefix = b"<r>\r\n"
  for
    malformed in [
      b"\x80", b"\xc0\x80", b"\xe0\x80\x80", b"\xed\xa0\x80", b"\xf4\x90\x80\x80",
      b"\xf0\x9f", b"\xe2x",
    ] {
    assert_xml_error(prefix + malformed, "invalid UTF-8", 2, 1)
  }
}

///|
test "validates declared encodings and their input" {
  assert_xml_error(
    b"<?xml version='1.0' encoding='UTF-16'?><r/>", "unsupported encoding", 1, 21,
  )
  let source = "<?xml version='1.0'\n encoding='Us-AsCiI'?>\n<r>é</r>"
  assert_xml_error(@utf8.encode(source), "invalid US-ASCII byte", 3, 4)
  @xml.parse_all(
    b"<?xml version='1.0' encoding='Us-AsCiI'?><r>&#233;</r>"[:],
    quiet_handler(),
  )
}
