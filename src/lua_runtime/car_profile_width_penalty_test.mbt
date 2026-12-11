// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/car_profile_width_penalty.cpp

///|
fn forward_rate_for_width(width : String) -> Double raise {
  let buffer = @osmium.Buffer::new()
  ignore(
    buffer.add_way(
      id=1L,
      nodes=[@osmium.NodeRef::new(ref=1L), @osmium.NodeRef::new(ref=2L)],
      tags=[("highway", "primary"), ("width", width)],
    ),
  )
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "src/lua_runtime/testdata/car.lua",
    [],
  )
  let restriction_parser = @profile_api.RestrictionParser::new(
    false,
    false,
    environment.get_restrictions(),
  )
  let maneuver_override_parser = @profile_api.ManeuverOverrideRelationParser::new()
  let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
  environment.process_elements(
    results, restriction_parser, maneuver_override_parser,
  )
  assert_eq(results.resulting_ways.length(), 1)
  results.resulting_ways[0].1.forward_rate
}

///|
/// BOOST_CHECK_CLOSE defaults to FPC_STRONG, so both operands must satisfy the tolerance.
fn check_close_percent(
  actual : Double,
  expected : Double,
  percent : Double,
) -> Unit raise {
  let delta = (actual - expected).abs()
  assert_true(delta <= actual.abs() * (percent / 100.0))
  assert_true(delta <= expected.abs() * (percent / 100.0))
}

///|
test "unit_tests/extractor/car_profile_width_penalty.cpp::car_profile_width_penalty/width_penalty_uses_graduated_steps" {
  let baseline_rate = forward_rate_for_width("10")
  check_close_percent(forward_rate_for_width("5"), baseline_rate * 0.8, 0.0001)
  check_close_percent(
    forward_rate_for_width("5.5"),
    baseline_rate * 0.8,
    0.0001,
  )
  check_close_percent(
    forward_rate_for_width("4.5 m"),
    baseline_rate * 0.75,
    0.0001,
  )
  check_close_percent(
    forward_rate_for_width("3.5"),
    baseline_rate * 0.6,
    0.0001,
  )
  check_close_percent(forward_rate_for_width("3"), baseline_rate * 0.5, 0.0001)
}

///|
test "unit_tests/extractor/car_profile_width_penalty.cpp::car_profile_width_penalty/width_penalty_supports_imperial_width_values" {
  check_close_percent(
    forward_rate_for_width("9'10\""),
    forward_rate_for_width("3"),
    0.0001,
  )
  check_close_percent(
    forward_rate_for_width("18'"),
    forward_rate_for_width("5.5"),
    0.0001,
  )
  check_close_percent(
    forward_rate_for_width("20'"),
    forward_rate_for_width("10"),
    0.0001,
  )
}

///|
test "unit_tests/extractor/car_profile_width_penalty.cpp::car_profile_width_penalty/width_penalty_ignores_malformed_width_values" {
  let baseline_rate = forward_rate_for_width("10")
  check_close_percent(forward_rate_for_width("abc"), baseline_rate, 0.0001)
  check_close_percent(forward_rate_for_width("n/a"), baseline_rate, 0.0001)
  check_close_percent(forward_rate_for_width("unknown"), baseline_rate, 0.0001)
}
