// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/server/connection.cpp

///|
test "gzip compression has the expected header and round-trips" {
  let header = b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x04\xff"
  let repeated = b"a\x00\xff".repeat(24000)
  let mut random = 0x12345678U
  let noise = Bytes::makei(8192, _ => {
    random = random ^ (random << 13)
    random = random ^ (random >> 17)
    random = random ^ (random << 5)
    random.to_byte()
  })
  for input in [b"", b"hello", repeated, noise] {
    let compressed = @inflate.gzip_compress(input)
    assert_eq(compressed[:10].to_owned(), header)
    assert_eq(@inflate.gzip_decompress(compressed[:]), input)
  }
  assert_true(
    @inflate.gzip_compress(repeated).length() < repeated.length() / 10,
  )
}
