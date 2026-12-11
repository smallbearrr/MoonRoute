// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/base64.cpp

///|
test "unit_tests/engine/base64.cpp::base64/rfc4648_test_vectors" {
  assert_eq(@engine_types.encode_base64(b"f".to_array()), "Zg==")
  assert_eq(@engine_types.encode_base64(b"fo".to_array()), "Zm8=")
  assert_eq(@engine_types.encode_base64(b"foo".to_array()), "Zm9v")
  assert_eq(@engine_types.encode_base64(b"foob".to_array()), "Zm9vYg==")
  assert_eq(@engine_types.encode_base64(b"fooba".to_array()), "Zm9vYmE=")
  assert_eq(@engine_types.encode_base64(b"foobar".to_array()), "Zm9vYmFy")
}

///|
test "unit_tests/engine/base64.cpp::base64/rfc4648_test_vectors_roundtrip" {
  for original in [b"f", b"fo", b"foo", b"foob", b"fooba", b"foobar"] {
    let bytes = original.to_array()
    let encoded = @engine_types.encode_base64(bytes)
    assert_eq(@engine_types.decode_base64(encoded), bytes)
  }
}

///|
test "unit_tests/engine/base64.cpp::base64/hint_encoding_decoding_roundtrip" {
  let seg_hint = @engine_datafacade.SegmentHint::new(data_checksum=0U)
  let encoded = seg_hint.to_base64()
  assert_false(encoded.contains("+"))
  assert_false(encoded.contains("/"))
  assert_eq(@engine_datafacade.SegmentHint::from_base64(encoded), seg_hint)
}

///|
test "unit_tests/engine/base64.cpp::base64/hint_encoding_decoding_roundtrip_bytewise" {
  let seg_hint = @engine_datafacade.SegmentHint::new(data_checksum=0U)
  let decoded = @engine_datafacade.SegmentHint::from_base64(
    seg_hint.to_base64(),
  )
  assert_eq(decoded.deprecated_data, seg_hint.deprecated_data)
  assert_eq(decoded.data_checksum, seg_hint.data_checksum)
  let encoded_bytes = @engine_types.decode_base64(seg_hint.to_base64())
  assert_eq(@engine_types.decode_base64(decoded.to_base64()), encoded_bytes)
  assert_eq(encoded_bytes, Array::make(84, 0))
}

///|
test "unit_tests/engine/base64.cpp::base64/long_string_encoding" {
  let original = Array::make(1000, b'A')
  let encoded = @engine_types.encode_base64(original)
  assert_eq(@engine_types.decode_base64(encoded), original)
}

///|
test "unit_tests/engine/base64.cpp::base64/invalid_base64_decoding" {
  try @engine_types.decode_base64("Invalid!") catch {
    @base.Exception(_) => ()
  } noraise {
    _ => fail("expected an invalid base64 character error")
  }
}

///|
test "unit_tests/engine/base64.cpp::base64/hint_serialization_size" {
  let hint = @engine_datafacade.SegmentHint::new(data_checksum=0U)
  assert_eq(hint.to_base64().length(), 112)
}

///|
test "unit_tests/engine/base64.cpp::base64/extended_roundtrip_tests" {
  let samples = [
    b"Hello, World!",
    b"1234567890",
    b"!@#$%^&*()_+",
    Bytes::make(1000, b'A'),
    b"\xc2\xa1Hola, mundo!",
    // UTF-8 for こんにちは、世界！
    b"\xe3\x81\x93\xe3\x82\x93\xe3\x81\xab\xe3\x81\xa1\xe3\x81\xaf\xe3\x80\x81\xe4\xb8\x96\xe7\x95\x8c\xef\xbc\x81",
    b"\x00\x01\x02\x03",
    b"a",
    b"ab",
    b"abc",
    Bytes::make(190, b'x'),
  ]
  let allowed = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="
  for sample in samples {
    let bytes = sample.to_array()
    let encoded = @engine_types.encode_base64(bytes)
    assert_eq(@engine_types.decode_base64(encoded), bytes)
    for character in encoded {
      assert_true(allowed.contains(character.to_string()))
    }
    if bytes.length() % 3 != 0 {
      assert_true(encoded.has_suffix("="))
    }
  }
}

///|
test "unit_tests/engine/base64.cpp::base64/roundtrip_with_url_safe_chars" {
  let original = b"Hello+World/Nothing?Is:Impossible".to_array()
  let encoded = @engine_types.encode_base64(original)
  let url_safe = encoded
    .replace_all(old="+", new="-")
    .replace_all(old="/", new="_")
  assert_eq(@engine_types.decode_base64(url_safe), original)
}

///|
test "unit_tests/engine/base64.cpp::base64/roundtrip_stress_test" {
  let bytes : Array[Byte] = []
  for i in 0..<1000 {
    bytes.push(i.to_byte())
  }
  let encoded = @engine_types.encode_base64(bytes)
  assert_eq(@engine_types.decode_base64(encoded), bytes)
}

///|
test "hint encodes multiple segments in wire order" {
  let pattern = b"\xfb\xff\xbe"
  let deprecated_data = Bytes::makei(80, i => pattern[i % 3])
  let first = @engine_datafacade.SegmentHint::new(
    deprecated_data~,
    data_checksum=0x563412beU,
  )
  let second = @engine_datafacade.SegmentHint::new()
  let expected_first = String::repeat("-_--", 27) + "EjRW"
  let expected_second = String::make(112, 'A')
  assert_eq(first.to_base64(), expected_first)
  assert_eq(Show::to_string(first), expected_first)
  assert_eq(@engine_datafacade.SegmentHint::from_base64(expected_first), first)
  let standard = expected_first
    .replace_all(old="-", new="+")
    .replace_all(old="_", new="/")
  assert_eq(@engine_datafacade.SegmentHint::from_base64(standard), first)
  let hint : @engine_datafacade.Hint = { segment_hints: [first, second], }
  let expected = expected_first + expected_second
  assert_eq(hint.to_base64(), expected)
  assert_eq(@engine_datafacade.Hint::from_base64(expected), hint)
  assert_eq(@engine_datafacade.Hint::from_base64("").to_base64(), "")
}

///|
test "hint decoding rejects incomplete segments" {
  let size = @engine_datafacade.ENCODED_SEGMENT_HINT_SIZE
  let incomplete = String::make(size - 1, 'A')
  try @engine_datafacade.SegmentHint::from_base64(incomplete) catch {
    @base.Exception(message) => assert_eq(message, "invalid segment hint size")
  } noraise {
    _ => fail("expected a segment size error")
  }
  let complete = String::make(size, 'A')
  try @engine_datafacade.Hint::from_base64(complete + incomplete) catch {
    @base.Exception(message) => assert_eq(message, "invalid hint size")
  } noraise {
    _ => fail("expected a hint size error")
  }
}
