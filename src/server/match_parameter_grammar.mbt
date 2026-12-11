// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/match_parameter_grammar.hpp

///|
pub fn gaps_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.GapsType? {
  if take_literal(input, position, b"split") {
    Some(Split)
  } else if take_literal(input, position, b"ignore") {
    Some(Ignore)
  } else {
    None
  }
}

///|
pub fn timestamps_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.MatchParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"timestamps=") else { return false }
  let timestamps = []
  guard parse_separated(input, position, b';', timestamps, () => {
    parse_unsigned(input, position, 0xffffffffU)
  }) else {
    raise @base.exception("expected timestamp")
  }
  params.timestamps = timestamps
  true
}

///|
pub fn gaps_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.MatchParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"gaps=") else { return false }
  guard gaps_type(input, position) is Some(gaps) else {
    raise @base.exception("expected gaps type")
  }
  params.gaps = gaps
  true
}

///|
pub fn tidy_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.MatchParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"tidy=") else { return false }
  params.tidy = parse_bool(input, position)
  true
}

///|
pub fn match_root_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.MatchParameters,
) -> Bool raise @base.Exception {
  parse_parameter_query(input, position, params.route.base, () => {
    timestamps_rule(input, position, params) ||
    route_options(input, position, params.route) ||
    gaps_rule(input, position, params) ||
    tidy_rule(input, position, params)
  })
}
