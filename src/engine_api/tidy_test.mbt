// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/tidy.cpp

///|
fn tidy_test_parameters(
  coordinates : Array[@geo.Coordinate],
  timestamps~ : Array[UInt32] = [],
) -> MatchParameters {
  let base = BaseParameters::new(coordinates~)
  let route = RouteParameters::new(base~)
  MatchParameters::new(route~, timestamps~)
}

///|
test "unit_tests/engine/tidy.cpp::tidy_test/two_item_trace_already_tidied_test" {
  let params = tidy_test_parameters(
    [
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(13.207993),
        @geo.FloatLatitude(52.446379),
      ),
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(13.231658),
        @geo.FloatLatitude(52.465416),
      ),
    ],
    timestamps=[1477090402U, 1477090663U],
  )
  let result = tidy(params, cfg={
    distance_in_meters: 15.0,
    duration_in_seconds: 5,
  })
  assert_eq(result.can_be_removed.length(), 2)
  assert_eq(result.tidied_to_original.length(), 2)
  assert_eq(result.can_be_removed[0], false)
  assert_eq(result.can_be_removed[1], false)
  assert_eq(result.tidied_to_original[0], 0)
  assert_eq(result.tidied_to_original[1], 1)
}

///|
test "unit_tests/engine/tidy.cpp::tidy_test/two_item_trace_needs_tidiying_test" {
  let params = tidy_test_parameters(
    [
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(13.207993),
        @geo.FloatLatitude(52.446379),
      ),
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(13.231658),
        @geo.FloatLatitude(52.465416),
      ),
    ],
    timestamps=[1477090402U, 1477090663U],
  )
  let result = tidy(params, cfg={
    distance_in_meters: 5000.0,
    duration_in_seconds: 300,
  })
  assert_eq(result.can_be_removed.length(), 2)
  assert_eq(result.tidied_to_original.length(), 2)
  assert_eq(result.can_be_removed[0], false)
  assert_eq(result.can_be_removed[1], false)
  assert_eq(result.tidied_to_original[0], 0)
}

///|
test "unit_tests/engine/tidy.cpp::tidy_test/two_blobs_in_traces_needs_tidiying_test" {
  let coords = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207993),
      @geo.FloatLatitude(52.446379),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207994),
      @geo.FloatLatitude(52.446380),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207995),
      @geo.FloatLatitude(52.446381),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231658),
      @geo.FloatLatitude(52.465416),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231659),
      @geo.FloatLatitude(52.465417),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231660),
      @geo.FloatLatitude(52.465417),
    ),
  ]
  let params = tidy_test_parameters(coords, timestamps=[
    1477090402U, 1477090403U, 1477090404U, 1477090661U, 1477090662U, 1477090663U,
  ])
  let result = tidy(params, cfg={
    distance_in_meters: 15.0,
    duration_in_seconds: 5,
  })
  assert_eq(
    result.can_be_removed.length(),
    params.route.base.coordinates.length(),
  )
  assert_eq(result.tidied_to_original.length(), 3)
  assert_eq(result.tidied_to_original[0], 0)
  assert_eq(result.tidied_to_original[1], 3)
  assert_eq(result.tidied_to_original[2], 5)
  let mut redundant = 0
  for removable in result.can_be_removed {
    if removable {
      redundant += 1
    }
  }
  assert_eq(redundant, params.route.base.coordinates.length() - 3)
  assert_eq(result.can_be_removed[0], false)
  assert_eq(result.can_be_removed[3], false)
  assert_eq(result.can_be_removed[5], false)
}

///|
test "unit_tests/engine/tidy.cpp::tidy_test/two_blobs_in_traces_needs_tidiying_no_timestamps_test" {
  let coords = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207993),
      @geo.FloatLatitude(52.446379),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207994),
      @geo.FloatLatitude(52.446380),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207995),
      @geo.FloatLatitude(52.446381),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231658),
      @geo.FloatLatitude(52.465416),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231659),
      @geo.FloatLatitude(52.465417),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231660),
      @geo.FloatLatitude(52.465417),
    ),
  ]
  let params = tidy_test_parameters(coords)
  let result = tidy(params, cfg={
    distance_in_meters: 15.0,
    duration_in_seconds: 5,
  })
  assert_eq(
    result.can_be_removed.length(),
    params.route.base.coordinates.length(),
  )
  assert_eq(result.tidied_to_original.length(), 3)
  assert_eq(result.tidied_to_original[0], 0)
  assert_eq(result.tidied_to_original[1], 3)
  assert_eq(result.tidied_to_original[2], 5)
  let mut redundant = 0
  for removable in result.can_be_removed {
    if removable {
      redundant += 1
    }
  }
  assert_eq(redundant, params.route.base.coordinates.length() - 3)
  assert_eq(result.can_be_removed[0], false)
  assert_eq(result.can_be_removed[3], false)
  assert_eq(result.can_be_removed[5], false)
}

///|
test "result parameters use default match options" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.207993),
      @geo.FloatLatitude(52.446379),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(13.231658),
      @geo.FloatLatitude(52.465416),
    ),
  ]
  let base = BaseParameters::new(coordinates~)
  let route = RouteParameters::new(base~)
  let keep_params = MatchParameters::new(route~, gaps=Ignore)
  let keep_result = keep_all(keep_params)
  assert_eq(keep_result.parameters.route.base.coordinates.length(), 2)
  assert_true(keep_result.parameters.gaps == Split)
  assert_eq(keep_result.parameters.tidy, false)

  let tidy_params = MatchParameters::new(route~, gaps=Ignore, tidy=true)
  let tidy_result = tidy(tidy_params)
  assert_eq(tidy_result.parameters.route.base.coordinates.length(), 2)
  assert_true(tidy_result.parameters.gaps == Split)
  assert_eq(tidy_result.parameters.tidy, false)
}
