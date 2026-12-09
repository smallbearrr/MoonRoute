// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/json_render.cpp, include/util/json_renderer.hpp

///|
fn number_renderer_for_test() -> (Double) -> String {
  let output = StringBuilder()
  let renderer = @json.Renderer::new(output)
  fn(value) {
    output.reset()
    renderer.render(@json.Value::Number(@json.Number::{ value, }))
    output.to_string()
  }
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/integer" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(42.0), "42")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/number_truncating" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(42.9995999594999399299), "42.99959996")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_edge_cases" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(-0.0), "0")
  assert_eq(render_number(1.8446744073709552e+19), "1.844674407e+19")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_floats_unchanged" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(3.14159), "3.14159")
  assert_eq(render_number(42.5), "42.5")
  assert_eq(render_number(0.0000000000017114087924596788), "1.711408792e-12")
  assert_eq(render_number(-42.0), "-42")
  assert_eq(render_number(42.9995999594999399299), "42.99959996")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_integer_in_array" {
  let output = StringBuilder()
  let array = JsonArray::{
    values: [
      Value::Number(Number::{ value: 11117421192.0, }),
      Value::Number(Number::{ value: 10003966158.0, }),
      Value::Number(Number::{ value: 3.14, }),
    ],
  }
  Renderer::new(output).render(Value::Array(array))
  assert_eq(output.to_string(), "[11117421192,10003966158,3.14]")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_json_issue_6531" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(0.0000000000017114087924596788), "1.711408792e-12")
  assert_eq(render_number(42.0), "42")
  assert_eq(render_number(42.1), "42.1")
  assert_eq(render_number(42.12), "42.12")
  assert_eq(render_number(42.123), "42.123")
  assert_eq(render_number(42.1234), "42.1234")
  assert_eq(render_number(42.12345), "42.12345")
  assert_eq(render_number(42.123456), "42.123456")
  assert_eq(render_number(42.1234567), "42.1234567")
  assert_eq(render_number(42.12345678), "42.12345678")
  assert_eq(render_number(42.123456789), "42.12345679")
  assert_eq(render_number(0.12345678912345), "0.1234567891")
  assert_eq(render_number(0.123456789), "0.123456789")
  assert_eq(render_number(0.12345678916), "0.1234567892")
  assert_eq(render_number(123456789123456789.0), "1.234567891e+17")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_large_osm_ids" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(11117421192.0), "11117421192")
  assert_eq(render_number(10003966158.0), "10003966158")
  assert_eq(render_number(12345678901.0), "12345678901")
  assert_eq(render_number(100396615812.0), "100396615812")
  assert_eq(render_number(9007199254740992.0), "9007199254740992")
  assert_eq(render_number(0.0), "0")
  assert_eq(render_number(42.0), "42")
  assert_eq(render_number(1.0), "1")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_nan_in_array" {
  let output = StringBuilder()
  let array = JsonArray::{
    values: [
      Value::Number(Number::{ value: 42.0, }),
      Value::Number(Number::{ value: 0.0 / 0.0, }),
      Value::Number(Number::{ value: 3.14, }),
    ],
  }
  Renderer::new(output).render(Value::Array(array))
  assert_eq(output.to_string(), "[42,null,3.14]")
}

///|
test "unit_tests/util/json_render.cpp::json_renderer/test_nan_infinity_produce_null" {
  let render_number = number_renderer_for_test()
  assert_eq(render_number(0.0 / 0.0), "null")
  assert_eq(render_number(@double.infinity), "null")
  assert_eq(render_number(-@double.infinity), "null")
}

///|
test "render emits all object members regardless of their order" {
  let object = @json.Object::{ values: {}, }
  object.values["b"] = @json.Value::Number(@json.Number::{ value: 2.0, })
  object.values["a"] = @json.Value::Number(@json.Number::{ value: 1.0, })
  let output = StringBuilder()
  @json.render(output, object)
  let actual = output.to_string()
  assert_true(actual == "{\"b\":2,\"a\":1}" || actual == "{\"a\":1,\"b\":2}")
}
