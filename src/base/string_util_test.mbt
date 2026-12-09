// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/string_util.hpp, unit_tests/util/string_util.cpp

///|
test "unit_tests/util/string_util.cpp::string_util/json_escaping" {
  let input = "\b\\\""
  let output = StringBuilder()
  escape_json_string(input, output)
  assert_true(requires_json_string_escaping(input))
  assert_eq(output.to_string(), "\\b\\\\\\\"")
  let second_output = StringBuilder()
  escape_json_string("Aleja \"Solidarnosci\"", second_output)
  assert_true(requires_json_string_escaping("Aleja \"Solidarnosci\""))
  assert_eq(second_output.to_string(), "Aleja \\\"Solidarnosci\\\"")
  assert_true(!requires_json_string_escaping("Aleja Solidarnosci"))
}

///|
test "uri_decode_preserves_utf8_and_decodes_percent_bytes" {
  assert_eq(uri_decode("café%20雪"), "café 雪")
  assert_eq(uri_decode("caf%C3%A9"), "café")
  assert_eq(uri_decode("%E9%9B%AA"), "雪")
  assert_eq(uri_decode("bad%2Gvalue%"), "bad%2Gvalue%")
  let uri = Ref("%E9%9B%AA")
  assert_eq(uri_decode_in_place(uri), 3)
  assert_eq(uri.val, "雪")
}
