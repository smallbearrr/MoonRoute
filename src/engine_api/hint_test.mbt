// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/hint.hpp, src/engine/hint.cpp, include/engine/api/base_api.hpp

///|
test "segment hints retain the legacy wire layout and checksum" {
  let hint = try! @engine_datafacade.SegmentHint::new(data_checksum=0x12345678U)
  let encoded = hint.to_base64()
  assert_true(
    encoded != String::make(@engine_datafacade.ENCODED_SEGMENT_HINT_SIZE, 'A'),
  )
  assert_eq(encoded.length(), @engine_datafacade.ENCODED_SEGMENT_HINT_SIZE)

  let decoded = @engine_datafacade.SegmentHint::from_base64(encoded)
  assert_eq(decoded, hint)
  assert_eq(decoded.deprecated_data, Bytes::make(80, 0))
  assert_eq(decoded.data_checksum, 0x12345678U)
  let wire_bytes = @engine_types.decode_base64(encoded)
  assert_eq(wire_bytes.length(), 84)
  for index in 0..<80 {
    assert_eq(wire_bytes[index], 0)
  }
  assert_eq(wire_bytes[80], 0x78)
  assert_eq(wire_bytes[81], 0x56)
  assert_eq(wire_bytes[82], 0x34)
  assert_eq(wire_bytes[83], 0x12)
}

///|
test "zero checksum hints retain the all-zero compatibility encoding" {
  let hint = try! @engine_datafacade.SegmentHint::new(data_checksum=0U)
  let encoded = hint.to_base64()
  assert_eq(
    encoded,
    String::make(@engine_datafacade.ENCODED_SEGMENT_HINT_SIZE, 'A'),
  )
  assert_eq(@engine_datafacade.SegmentHint::from_base64(encoded), hint)
}

///|
test "hint decoding preserves a checksum that does not match current data" {
  let previous_data = try! @engine_datafacade.SegmentHint::new(
    data_checksum=0x12345678U,
  )
  let current_data_checksum = 0x87654321U
  let decoded = @engine_datafacade.SegmentHint::from_base64(
    previous_data.to_base64(),
  )
  assert_eq(decoded.data_checksum, previous_data.data_checksum)
  assert_true(decoded.data_checksum != current_data_checksum)
}
