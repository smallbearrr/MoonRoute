// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_helper_functions.hpp, unit_tests/util/duration_parsing.cpp

///|
test "unit_tests/util/duration_parsing.cpp::durations_are_valid/all_necessary_test" {
  for value in ["0", "00:01", "00:01:01", "61", "24:01", "00:01:60", "PT15M"] {
    assert_true(@profile_api.durationIsValid(value))
  }
  for
    value in [
      "", "PT15", "PT15A", "PT1H25:01", "PT12501", "PT0125:01", "PT016001", "PT240000",
      "PT24:00:00",
    ] {
    assert_false(@profile_api.durationIsValid(value))
  }
}

///|
test "unit_tests/util/duration_parsing.cpp::durations_are_valid/common_durations_get_translated" {
  let samples : Array[(String, UInt32)] = [
    ("00", 0U),
    ("10", 600U),
    ("00:01", 60U),
    ("00:01:01", 61U),
    ("01:01", 3660U),
    ("PT1M1S", 61U),
    ("PT1H1S", 3601U),
    ("PT15M", 900U),
    ("PT15S", 15U),
    ("PT15H", 54000U),
    ("PT1H15M", 4500U),
    ("PT1H15M1S", 4501U),
    ("PT2H25M6S", 8706U),
    ("P1DT2H15M1S", 94501U),
    ("P4D", 345600U),
    ("PT4H", 14400U),
    ("PT71M", 4260U),
    ("PT022506", 8706U),
    ("PT02:25:06", 8706U),
    ("P3W", 1814400U),
  ]
  for (value, expected) in samples {
    assert_eq(@profile_api.parseDuration(value), expected)
  }
}

///|
test "unit_tests/util/duration_parsing.cpp::durations_are_valid/iso_8601_durations_case_insensitive" {
  let samples : Array[(String, UInt32)] = [
    ("PT15m", 900U),
    ("PT1h15m", 4500U),
    ("PT1h15m42s", 4542U),
    ("P2dT1h15m42s", 177342U),
  ]
  for (value, expected) in samples {
    assert_eq(@profile_api.parseDuration(value), expected)
  }
}

///|
test "duration format boundaries" {
  let invalid = [
    "", "123", "100:1", "1:100", "1:1:100", "pt1s", "P1wT1s", "P1DT00:00:00", "PT123456S",
    "PT4294967296S", "P4294967296D", "P4294967296W",
  ]
  for value in invalid {
    assert_false(@profile_api.durationIsValid(value))
    assert_eq(@profile_api.parseDuration(value), 4294967295U)
  }

  let valid = [
    ("P", 0U),
    ("PT", 0U),
    ("P1w", 604800U),
    ("1:99:99", 9639U),
    ("PT126056S", 126056U),
    ("PT4294967295S", 4294967295U),
    ("PT3221225472M", 0U),
  ]
  for (value, seconds) in valid {
    assert_true(@profile_api.durationIsValid(value))
    assert_eq(@profile_api.parseDuration(value), seconds)
  }
}

///|
test "canonicalize list delimiters and whitespace" {
  assert_eq(
    @profile_api.canonicalizeStringList("🚲::\t  通行::🚗", "::"),
    "🚲:: 通行:: 🚗",
  )
  assert_eq(@profile_api.canonicalizeStringList("a\t \nb", ""), "a\tb")
}

///|
test "match nullable boolean tags" {
  assert_true(@profile_api.is_true_value(Some("yes\u{0000}ignored")))
  assert_true(@profile_api.is_false_value(Some("no\u{0000}ignored")))
  assert_false(@profile_api.is_true_value(Some("YES")))
  assert_false(@profile_api.is_false_value(Some("no ")))
  assert_false(@profile_api.is_true_value(None))
  assert_false(@profile_api.is_false_value(None))
}
