// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/base_parameters_grammar.hpp

///|
test "base grammar accepts complete slash-prefixed hint payloads" {
  let payload = StringBuilder()
  payload.write_char('/')
  for _ in 0..<111 {
    payload.write_char('A')
  }
  let encoded_hint = payload.to_string()
  let input = @utf8.encode("hints=" + encoded_hint)
  let position = Ref(0)
  let params = @engine_api.BaseParameters::new()

  assert_true(@server.hints_rule(input[:], position, params))
  assert_eq(position.val, input.length())
  assert_eq(params.hints.length(), 1)
  assert_eq(params.hints[0].unwrap().segment_hints.length(), 1)
}
