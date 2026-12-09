// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/conditional_restrictions_parsing.cpp

///|
test "unit_tests/util/conditional_restrictions_parsing.cpp::conditional_restrictions/check_conditional_restrictions_grammar" {
  let samples = [
    "120 @ (06:00-19:00)", "120 @ (06:00-20:00); 100 @ (22:00-06:00)", "120 @ 06:00-20:00; 100 @ 22:00-06:00",
    "destination @ (weight>5.5)", "no_left_turn @ (10:00-18:00 AND length>5)", "no @ (Mo-Fr 06:00-19:00; Sa 12:00-17:00)",
  ]
  for sample in samples {
    assert_true(parse_conditional_restrictions(sample).length() > 0)
  }
}

///|
test "unit_tests/util/conditional_restrictions_parsing.cpp::conditional_restrictions/check_conditional_restrictions_values" {
  let restrictions = parse_conditional_restrictions(
    "120 @ 06:00-20:00; 100 @ (22:00-06:00 AND length>5)",
  )
  assert_eq(restrictions.length(), 2)
  assert_eq(restrictions[0].value, "120")
  assert_eq(restrictions[0].condition, "06:00-20:00")
  assert_eq(restrictions[1].value, "100")
  assert_eq(restrictions[1].condition, "22:00-06:00 AND length>5")
}
