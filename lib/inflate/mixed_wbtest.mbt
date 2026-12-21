// MoonRoute infrastructure, no OSRM source.

///|
fn mixed_stream(blocks : Int32) -> (Bytes, Bytes) {
  let writer : BitWriter = { output: @buffer.Buffer(), pending: 0, used: 0, }
  let expected = @buffer.Buffer()
  let mut state = 0x12345678U
  for block in 0..<blocks {
    writer.write_bits(if block == blocks - 1 { 3 } else { 2 }, 3)
    let window = Bytes::makei(32768, _ => {
      state = state ^ (state << 13)
      state = state ^ (state >> 17)
      state = state ^ (state << 5)
      state.to_byte()
    })
    for byte in window {
      writer.write_literal(byte.to_int())
    }
    expected.write_bytesview(window)
    writer.write_match(258, 32768)
    expected.write_bytesview(window[:258])
    writer.write_match(258, 1)
    expected.write_bytesview(Bytes::make(258, window[257]))
    for byte in b"abcde" {
      writer.write_literal(byte.to_int())
    }
    expected.write_bytesview(b"abcde")
    for _ in 0..<128 {
      writer.write_match(258, 5)
    }
    expected.write_bytesview(Bytes::makei(128 * 258, i => b"abcde"[i % 5]))
    writer.write_literal(256)
  }
  if writer.used != 0 {
    writer.output.write_byte(writer.pending.to_byte())
  }
  let plain = expected.to_bytes()
  let check = adler32(1, plain[:])
  let trailer = Bytes::makei(4, i => (check >> (24 - i * 8)).to_byte())
  (b"\x78\x01" + writer.output.to_bytes() + trailer, plain)
}

///|
test "mixed zlib blocks preserve literals, the full window and overlapping runs" {
  for blocks in [2, 16] {
    let (stream, expected) = mixed_stream(blocks)
    assert_eq(
      zlib_decompress(stream[:], max_output=expected.length()),
      expected,
    )
    let samples : Array[ZlibSample] = [
      { stream: stream[:], size: expected.length(), },
    ]
    if blocks == 2 {
      compare_readers(
        "mixed 2 blocks",
        samples,
        baseline_accesses=132401,
        cached_accesses=69606,
        refills=34803,
      )
    } else {
      compare_readers(
        "mixed 16 blocks",
        samples,
        baseline_accesses=1059210,
        cached_accesses=556748,
        refills=278374,
      )
    }
    try zlib_decompress(stream[:], max_output=expected.length() - 1) catch {
      InflateError(message) => assert_eq(message, "output limit exceeded")
    } noraise {
      _ => fail("accepted a match beyond the limit")
    }
  }
}
