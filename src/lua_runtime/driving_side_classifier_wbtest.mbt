// MoonRoute infrastructure, no OSRM source.

///|
test "driving side classifies single-sided extents around London and Paris" {
  let index : &@extractor_main.Index = DrivingSideClassifier::from_geojson(
    driving_side_geojson,
  )
  assert_true(
    index.classify_bbox(51.505, -0.130, 51.510, -0.125).classification is Yes,
  )
  assert_true(
    index.classify_bbox(48.854, 2.350, 48.859, 2.355).classification is No,
  )
}

///|
test "driving side checks for boundaries inside an extent as well as at its corners" {
  let index : &@extractor_main.Index = DrivingSideClassifier::from_geojson(
    driving_side_geojson,
  )
  assert_true(
    index.classify_bbox(22.497, 114.020, 22.507, 114.030).classification
    is Partially,
  )
  // The British Isles lie inside the extent. All four corners are outside.
  assert_true(
    index.classify_bbox(48.0, -21.0, 63.0, 3.0).classification is Partially,
  )
}
