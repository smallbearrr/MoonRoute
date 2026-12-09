// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/server/url_parser.cpp

///|
fn invalid_url_result(url : String, prefix_only : Bool) -> (Bool, Int32) {
  let (result, position) = if prefix_only {
    parseURLPrefixWithPosition(url)
  } else {
    parseURLWithPosition(url)
  }
  (result is None, position)
}

///|
fn assert_parsed_url(
  result : ParsedURL?,
  service : String,
  version : UInt32,
  profile : String,
  query : String,
  prefix_length : Int32,
) -> Bool {
  match result {
    Some(parsed) =>
      parsed.service == service &&
      parsed.version == version &&
      parsed.profile == profile &&
      parsed.query == query &&
      parsed.prefix_length == prefix_length
    None => false
  }
}

///|
test "unit_tests/server/url_parser.cpp::api_url_parser/invalid_urls" {
  assert_eq(invalid_url_result("/route/", false), (true, 7))
  assert_eq(invalid_url_result("/route/bla", false), (true, 7))
  assert_eq(invalid_url_result("/route/1/1,2;3;4", false), (true, 7))
  assert_eq(
    invalid_url_result("/route/v1/pro[]file/1,2;3,4", false),
    (true, 13),
  )
  assert_eq(invalid_url_result("/route/v1/profile", false), (true, 17))
  assert_eq(invalid_url_result("/route/v1/profile/", false), (true, 18))
}

///|
test "unit_tests/server/url_parser.cpp::api_url_parser/valid_urls" {
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/0,1;2,3;4,5?options=value&foo=bar"),
      "route",
      1,
      "profile",
      "0,1;2,3;4,5?options=value&foo=bar",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/0,1;2,3;4,5"),
      "route",
      1,
      "profile",
      "0,1;2,3;4,5",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/0,1"),
      "route",
      1,
      "profile",
      "0,1",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/polyline(_ibE?_seK_seK_seK_seK)?"),
      "route",
      1,
      "profile",
      "polyline(_ibE?_seK_seK_seK_seK)?",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/polyline6(_ibE?_seK_seK_seK_seK)?"),
      "route",
      1,
      "profile",
      "polyline6(_ibE?_seK_seK_seK_seK)?",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL("/route/v1/profile/tile(1,2,3).mvt"),
      "route",
      1,
      "profile",
      "tile(1,2,3).mvt",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL(
        "/match/v1/car/polyline(%7DjmwFz~ubMyCa@%60@yDJqE)?%e4%bd%a0%e5%a5%bd&%0A%20%22%25%7e",
      ),
      "match",
      1,
      "car",
      "polyline(}jmwFz~ubMyCa@`@yDJqE)?你好&\n \"%~",
      14,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURL(
        "/route/v1/foo-bar_baz.profile/0,1;2,3;4,5?options=value&foo=bar",
      ),
      "route",
      1,
      "foo-bar_baz.profile",
      "0,1;2,3;4,5?options=value&foo=bar",
      30,
    ),
  )
}

///|
test "unit_tests/server/url_parser.cpp::api_url_parser/valid_url_prefixes" {
  assert_true(
    assert_parsed_url(
      parseURLPrefix("/route/v1/profile"),
      "route",
      1,
      "profile",
      "",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURLPrefix("/route/v1/profile/"),
      "route",
      1,
      "profile",
      "",
      18,
    ),
  )
  assert_true(
    assert_parsed_url(
      parseURLPrefix("/table/v12/foo-bar_baz.profile"),
      "table",
      12,
      "foo-bar_baz.profile",
      "",
      31,
    ),
  )
}

///|
test "unit_tests/server/url_parser.cpp::api_url_parser/invalid_url_prefixes" {
  assert_eq(invalid_url_result("/route/", true), (true, 7))
  assert_eq(invalid_url_result("/route/bla", true), (true, 7))
  assert_eq(invalid_url_result("/route/v1", true), (true, 9))
  assert_eq(invalid_url_result("/route/v1/profile/0,1;2,3", true), (true, 18))
}
