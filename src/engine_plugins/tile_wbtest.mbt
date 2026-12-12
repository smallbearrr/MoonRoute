// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/plugins/tile.cpp

///|
test "tile lines retain the buffer boundary and split when reentering" {
  let points = [
    @geo.Point::new(-200.0, 0.0),
    @geo.Point::new(100.0, 0.0),
    @geo.Point::new(5000.0, 0.0),
    @geo.Point::new(5000.0, 10.0),
    @geo.Point::new(100.0, 10.0),
    @geo.Point::new(100.0, 10.0),
  ]
  assert_eq(clip_tile_lines(points), [
    [(-128, 0), (100, 0), (4224, 0)],
    [(4224, 10), (100, 10)],
  ])
  assert_false(tile_point_visible(@geo.Point::new(4224.0, 0.0)))
  assert_true(
    clip_tile_lines([
      @geo.Point::new(-130.0, -126.0),
      @geo.Point::new(-126.0, -130.0),
    ]).is_empty(),
  )
  assert_eq(
    Bytes::from_array(tile_line_geometry([[(-1, 1), (2, 1)], [(0, 0), (0, 1)]])),
    b"\x09\x01\x02\x0a\x06\x00\x09\x03\x01\x0a\x00\x02",
  )
}

///|
test "tile layer serializes point IDs and reuses typed property values" {
  let layer = TileLayer::new("test", ["signed", "unsigned", "repeat"])
  let tile = []
  layer.write(tile)
  assert_true(tile.is_empty())
  layer.add_feature(Some(128UL), 1UL, tile_point_geometry((-1, 2)), [
    Signed(1),
    Unsigned(1U),
    Signed(1),
  ])
  layer.write(tile)
  let expected = b"\x1a\x41\x78\x02\x0a\x04test\x28\x80\x20" +
    b"\x12\x12\x08\x80\x01\x18\x01\x22\x03\x09\x01\x04\x12\x06\x00\x00\x01\x01\x02\x00" +
    b"\x1a\x06signed\x1a\x08unsigned\x1a\x06repeat\x22\x02\x30\x02\x22\x02\x28\x01"
  assert_eq(Bytes::from_array(tile), expected)
}
