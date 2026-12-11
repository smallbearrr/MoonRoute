// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/nearest_parameter_grammar.hpp, include/server/api/route_parameters_grammar.hpp, include/server/api/table_parameter_grammar.hpp

///|
fn parse_unsigned64(
  input : BytesView,
  position : Ref[Int32],
  limit : UInt64,
) -> UInt64? {
  let start = position.val
  let mut end = start
  let mut value = 0UL
  while end < input.length() && is_digit(input[end]) {
    let digit = (input[end].to_int() - b'0'.to_int()).to_uint64()
    if value > (limit - digit) / 10UL {
      return None
    }
    value = value * 10UL + digit
    end += 1
  }
  guard end > start else { return None }
  position.val = end
  Some(value)
}

///|
fn parse_unsigned(
  input : BytesView,
  position : Ref[Int32],
  limit : UInt32,
) -> UInt32? {
  parse_unsigned64(input, position, limit.to_uint64()).map(value => {
    value.to_uint()
  })
}

///|
/// Parses an unsigned decimal in the native size range.
pub fn size_t_(input : BytesView, position : Ref[Int32]) -> UInt64? {
  parse_unsigned64(input, position, 0xffffffffffffffffUL)
}

///|
/// Values above the index range still parse and fail coordinate validation.
fn parameter_index(value : UInt64) -> Int32 {
  if value > 2147483647UL {
    2147483647
  } else {
    value.to_int()
  }
}

///|
fn parse_indices(input : BytesView, position : Ref[Int32]) -> Array[Int32]? {
  let indices = []
  if parse_separated(input, position, b';', indices, () => {
      size_t_(input, position).map(parameter_index)
    }) {
    Some(indices)
  } else {
    None
  }
}

///|
fn parse_parameter_query(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.BaseParameters,
  parse_option : () -> Bool raise @base.Exception,
) -> Bool raise @base.Exception {
  guard query_rule(input, position, params) else { return false }
  format_rule(input, position, params)
  if take_byte(input, position, b'?') {
    guard parse_option() else { raise @base.exception("expected query option") }
    while input.get(position.val) is Some(b'&') {
      let separator = position.val
      position.val += 1
      if !parse_option() {
        position.val = separator
        break
      }
    }
  }
  true
}
