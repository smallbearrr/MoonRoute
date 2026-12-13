// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/raster_source.cpp

///|
test "raster datum constructors" {
  assert_eq(RasterDatum::default().datum, RasterDatum::get_invalid())
  assert_eq(RasterDatum::new(0).datum, 0)
  assert_eq(RasterDatum::new(-42).datum, -42)
  assert_eq(
    RasterDatum::new(RasterDatum::get_invalid()).datum,
    RasterDatum::get_invalid(),
  )
}
