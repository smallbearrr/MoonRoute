// MoonRoute infrastructure, no OSRM source.

///|
test "Huffman decoding handles fifteen bit codes" {
  let lengths = Array::make(16, 15)
  for length in 1..<=14 {
    lengths[length - 1] = length
  }
  let tree = make_huffman(lengths)
  let reader = BitReader::new(b"\xff\xff\x7f"[:])
  assert_eq(decode_symbol(reader, tree, "invalid literal/length code"), 15)
  assert_eq(reader.consumed_bytes(), 2)
}

///|
test "fixed and stored Huffman blocks decode one byte" {
  assert_eq(inflate(b"\x73\x04\x00"[:]), b"A")
  assert_eq(inflate(b"\x01\x01\x00\xfe\xffA"[:]), b"A")
}

///|
test "dynamic Huffman block decodes repeated data" {
  let compressed = b"\xed\xc4\x39\x01\x00\x00\x08\x04\xa0\xac\xe7\xd3\xbf\x82\x29\xdc\x60\x20\xd5\xb3\x91\x24\x49\x92\x24\x49\x92\xf4\xd9\x01"
  assert_eq((compressed[0].to_int() >> 1) & 3, 2)
  let expected = Bytes::makei(5000, index => b"abcde"[index % 5])
  assert_eq(inflate(compressed[:]), expected)
}

///|
test "truncated fixed block reports input error while reading first literal" {
  let error = try {
    inflate(b"\x73"[:]) |> ignore
    "no error"
  } catch {
    InflateError::InflateError(message) => message
  }
  assert_eq(error, "unexpected end of input")
}
