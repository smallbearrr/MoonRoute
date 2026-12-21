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

///|
test "cached lookahead counts refills and preserves logical position" {
  let bytes = Bytes::makei(257, i => ((i * 73 + 19) & 255).to_byte())
  let reader = BitReader::new(bytes[:])
  let mut refills = 0
  let mut position = 0
  while position < bytes.length() * 8 {
    let before = reader.next
    let count = (bytes.length() * 8 - position).min(9)
    let mut expected = 0
    for bit in 0..<count {
      let offset = position + bit
      expected = expected |
        (((bytes[offset / 8].to_int() >> (offset % 8)) & 1) << bit)
    }
    assert_eq(reader.peek_bits(9), expected)
    if reader.next != before {
      refills += 1
      assert_eq(reader.next - before, (bytes.length() - before).min(2))
    }
    let loaded = reader.next
    assert_eq(reader.consumed_bytes(), (position + 7) / 8)
    assert_eq(reader.read_bits(count), expected)
    assert_eq(reader.next, loaded)
    position += count
  }
  assert_eq(refills, 129)
  assert_eq(reader.next, bytes.length())
  assert_eq(reader.buffered, 0)
  assert_eq(reader.peek_bits(9), 0)
}

///|
test "align discards only pending padding and keeps prefetched bytes" {
  let reader = BitReader::new(b"\xff\xab\xcd\xef"[:])
  assert_eq(reader.read_bits(1), 1)
  assert_eq(reader.peek_bits(16), 0xd5ff)
  assert_eq(reader.buffered, 31)
  assert_eq(reader.consumed_bytes(), 1)
  reader.align()
  assert_eq(reader.read_bits(16), 0xcdab)
  assert_eq(reader.consumed_bytes(), 3)
  try reader.read_bits(9) catch {
    InflateError(message) => assert_eq(message, "unexpected end of input")
  } noraise {
    _ => fail("read beyond the last byte")
  }
  assert_eq(reader.read_bits(8), 0xef)
}

///|
test "short Huffman lookahead accepts complete codes and rejects partial ones" {
  let reader = BitReader::new(b"\x00"[:])
  reader.read_bits(1) |> ignore
  assert_eq(
    decode_symbol(reader, fixed_literal_tree, "invalid literal/length code"),
    256,
  )
  let partial = BitReader::new(b"\x00"[:])
  partial.read_bits(2) |> ignore
  try
    decode_symbol(partial, fixed_literal_tree, "invalid literal/length code")
  catch {
    InflateError(message) => assert_eq(message, "unexpected end of input")
  } noraise {
    _ => fail("accepted an incomplete end code")
  }
  assert_eq(partial.buffered, 0)
}
