// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/nearest_parameter_grammar.hpp

///|
pub fn number_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.NearestParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"number=") else { return false }
  guard parse_unsigned(input, position, 0xffffffffU) is Some(number) else {
    raise @base.exception("expected unsigned result count")
  }
  params.number_of_results = number
  true
}

///|
pub fn nearest_root_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.NearestParameters,
) -> Bool raise @base.Exception {
  parse_parameter_query(input, position, params.base, () => {
    number_rule(input, position, params) ||
    base_options(input, position, params.base)
  })
}
