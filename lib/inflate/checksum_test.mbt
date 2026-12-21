// MoonRoute infrastructure, no OSRM source.

///|
test "checksum known values" {
  assert_eq(@inflate.crc32(0U, b"123456789"[:]), 0xCBF43926U)
  assert_eq(@inflate.adler32(1U, b"Wikipedia"[:]), 0x11E60398U)
}

///|
test "crc combine matches concatenated data" {
  let first = b"prefix "
  let second = b"suffix"
  assert_eq(
    @inflate.crc32_combine(
      @inflate.crc32(0U, first[:]),
      @inflate.crc32(0U, second[:]),
      second.length().to_int64(),
    ),
    @inflate.crc32(0U, (first + second)[:]),
  )
  assert_eq(@inflate.crc32_combine(0x12345678U, 0x87654321U, 0L), 0x12345678U)
  assert_eq(@inflate.crc32_combine(0U, 0U, 1L << 40), 0U)
  assert_eq(
    @inflate.crc32_combine(0x12345678U, 0x87654321U, 1L << 40),
    0x2AF096DFU,
  )
}

///|
test "Adler batches match per-byte reductions for arbitrary seeds and splits" {
  for
    input in [
      Bytes::make(11105, b'\xff'),
      Bytes::makei(11105, i => ((i * 37 + i / 11) & 255).to_byte()),
    ] {
    for seed in [0U, 1U, 0xA1B2C3D4U, 0xFFFFFFFFU, 0xFFF1FFF1U] {
      let mut a = seed & 65535
      let mut b = seed >> 16
      for byte in input {
        a = (a + byte.to_uint()) % 65521
        b = (b + a) % 65521
      }
      let expected = (b << 16) | a
      assert_eq(@inflate.adler32(seed, b""), seed)
      assert_eq(@inflate.adler32(seed, input[:]), expected)
      for cut in [0, 1, 5551, 5552, 5553, 11104, 11105] {
        let first = @inflate.adler32(seed, input[:cut])
        assert_eq(@inflate.adler32(first, input[cut:]), expected)
      }
    }
  }
}
