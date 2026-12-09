// MoonRoute infrastructure, no OSRM source.

///|
fn corpus_hex_value(byte : UInt16) -> Int32 {
  let value = byte.to_int()
  if value >= 48 && value <= 57 {
    value - 48
  } else if value >= 97 && value <= 102 {
    value - 87
  } else {
    value - 55
  }
}

///|
fn corpus_decode_hex(text : String) -> Bytes {
  let bytes : Array[Byte] = []
  for index in 0..<(text.length() / 2) {
    let high = corpus_hex_value(text[index * 2])
    let low = corpus_hex_value(text[index * 2 + 1])
    bytes.push((high * 16 + low).to_byte())
  }
  Bytes::from_array(bytes)
}

///|
test "embedded sources parse with expected syntax results" {
  for (name, source, expected, hex_encoded) in syntax_corpus() {
    let error = try {
      if hex_encoded {
        ignore(@syntax.parse(corpus_decode_hex(source), "=input"))
      } else {
        ignore(@syntax.parse_text(source, "=input"))
      }
      "ok"
    } catch {
      @syntax.SyntaxError(message) => message
    }
    assert_eq(error + "\n", expected, msg=name)
  }
}
