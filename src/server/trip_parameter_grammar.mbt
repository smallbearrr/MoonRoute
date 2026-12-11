// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/trip_parameter_grammar.hpp

///|
pub fn source_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.SourceType? {
  if take_literal(input, position, b"any") {
    Some(Any)
  } else if take_literal(input, position, b"first") {
    Some(First)
  } else {
    None
  }
}

///|
pub fn destination_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.DestinationType? {
  if take_literal(input, position, b"any") {
    Some(Any)
  } else if take_literal(input, position, b"last") {
    Some(Last)
  } else {
    None
  }
}

///|
pub fn roundtrip_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TripParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"roundtrip=") else { return false }
  params.roundtrip = parse_bool(input, position)
  true
}

///|
pub fn source_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TripParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"source=") else { return false }
  guard source_type(input, position) is Some(source) else {
    raise @base.exception("expected source type")
  }
  params.source = source
  true
}

///|
pub fn destination_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TripParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"destination=") else { return false }
  guard destination_type(input, position) is Some(destination) else {
    raise @base.exception("expected destination type")
  }
  params.destination = destination
  true
}

///|
pub fn trip_root_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TripParameters,
) -> Bool raise @base.Exception {
  parse_parameter_query(input, position, params.route.base, () => {
    roundtrip_rule(input, position, params) ||
    source_rule(input, position, params) ||
    destination_rule(input, position, params) ||
    route_options(input, position, params.route)
  })
}
