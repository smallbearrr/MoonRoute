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

///|
test "unit_tests/extractor/raster_source.cpp::raster_source/raster_test" {
  let sources = RasterContainer::new()
  let raster_path = "src/profile_api/testdata/raster_data.asc"
  let source_id = sources.load_raster_source(
    raster_path, 1.0, 1.09, 1.0, 1.09, 10, 10,
  )
  assert_eq(source_id, 0)
  let queries : Array[(Double, Double, Int32)] = [
    (1.00, 1.00, 10),
    (1.00, 1.09, 10),
    (1.09, 1.00, 40),
    (1.09, 1.09, 100),
    (1.09, 1.07, 140),
    (-1.1, 1.07, RasterDatum::get_invalid()),
    (-1.1, -3.0, RasterDatum::get_invalid()),
    (1.3, 23.0, RasterDatum::get_invalid()),
    (1.06, 1.06, 100),
    (1.08, 1.05, 160),
    (1.01, 1.05, 20),
    (1.054, 1.023, 40),
    (1.056, 1.028, 80),
    (1.05, 1.028, 60),
  ]
  for (lon, lat, expected) in queries {
    assert_eq(sources.get_raster_data_from_source(0U, lon, lat).datum, expected)
  }
  let interpolations : Array[(Double, Double, Int32)] = [
    (1.00, 1.00, 10),
    (1.00, 1.09, 10),
    (1.09, 1.00, 40),
    (1.09, 1.09, 100),
    (1.09, 1.07, 140),
    (-1.1, 1.07, RasterDatum::get_invalid()),
    (-1.1, -3.0, RasterDatum::get_invalid()),
    (1.3, 23.0, RasterDatum::get_invalid()),
    (1.06, 1.06, 100),
    (1.08, 1.05, 160),
    (1.01, 1.05, 20),
    (1.054, 1.023, 54),
    (1.056, 1.028, 68),
    (1.05, 1.028, 56),
  ]
  for (lon, lat, expected) in interpolations {
    assert_eq(
      sources.get_raster_interpolate_from_source(0U, lon, lat).datum,
      expected,
    )
  }
  assert_eq(
    sources.load_raster_source(raster_path, 1.0, 1.09, 1.0, 1.09, 10, 10),
    0,
  )
  try {
    let _ = sources.get_raster_data_from_source(1U, 1.02, 1.02)
    fail("expected an invalid source error")
  } catch {
    @base.Exception::Exception(_) => ()
    _ => fail("unexpected error type")
  }
  try {
    let _ = sources.load_raster_source(
      "src/profile_api/testdata/missing.asc", 0.0, 1.1, 0.0, 1.1, 7, 7,
    )
    fail("expected a missing file error")
  } catch {
    @base.Exception::Exception(_) => ()
    @base.RuntimeError::RuntimeError(_, _) => ()
    _ => fail("unexpected error type")
  }
}
