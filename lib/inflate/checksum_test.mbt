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
