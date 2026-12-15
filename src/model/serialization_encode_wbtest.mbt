// MoonRoute infrastructure, no OSRM source.

///|
fn[T : @io.Bytewise] check_encoded_bytes(value : T) -> Unit raise {
  let buffer = @buffer.Buffer()
  @io.Bytewise::encode(value, buffer, Some(T::byte_width()))
  let encoded = buffer.to_bytes()
  assert_eq(encoded, @io.Bytewise::to_bytes(value))
  let decoded : T = @io.Bytewise::from_bytes(encoded[:])
  assert_eq(@io.Bytewise::to_bytes(decoded), encoded)
}

///|
test "private fixed records encode and decode at byte offsets" {
  check_encoded_bytes(FileCoordinate::{ lon: -123, lat: 456, })
  let bounds = @geo.RectangleInt2D::new(
    @geo.FixedLongitude(-11),
    @geo.FixedLongitude(22),
    @geo.FixedLatitude(-33),
    @geo.FixedLatitude(44),
  )
  check_encoded_bytes(
    RamIndexArchiveNode({ minimum_bounding_rectangle: bounds, }),
  )
}
