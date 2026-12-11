// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/parameters_parser.hpp, src/server/api/parameters_parser.cpp

///|
/// A service parameter type with a URL query grammar.
pub trait Parameter {
  fn parse_parameter_prefix(BytesView, Ref[Int32]) -> Self? raise @base.Exception
}

///|
/// Parses an entire query string as the requested service parameter type.
pub fn[T : Parameter] parse_parameters(query : String) -> T? {
  parse_parameters_at(@utf8.encode(query)[:], Ref(0))
}

///|
/// Parses from the byte cursor to the end of the supplied view. The cursor
/// advances to the end on success, or to the point where parsing stopped.
/// Service-level validation is separate from parsing.
pub fn[T : Parameter] parse_parameters_at(
  input : BytesView,
  position : Ref[Int32],
) -> T? {
  guard position.val >= 0 && position.val <= input.length() else { return None }
  let parameters = T::parse_parameter_prefix(input, position) catch {
    @base.Exception(_) => return None
  }
  if position.val == input.length() {
    parameters
  } else {
    None
  }
}

///|
fn[T] parse_with_rule(
  input : BytesView,
  position : Ref[Int32],
  parameters : T,
  rule : (BytesView, Ref[Int32], T) -> Bool raise @base.Exception,
) -> T? raise @base.Exception {
  if rule(input, position, parameters) {
    Some(parameters)
  } else {
    None
  }
}

///|
pub impl Parameter for @engine_api.RouteParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  parse_with_rule(
    input,
    position,
    @engine_api.RouteParameters::new(),
    route_root_rule,
  )
}

///|
pub impl Parameter for @engine_api.TableParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  parse_with_rule(
    input,
    position,
    @engine_api.TableParameters::new(),
    table_root_rule,
  )
}

///|
pub impl Parameter for @engine_api.NearestParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  parse_with_rule(
    input,
    position,
    @engine_api.NearestParameters::new(),
    nearest_root_rule,
  )
}

///|
pub impl Parameter for @engine_api.TripParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  parse_with_rule(
    input,
    position,
    @engine_api.TripParameters::new(),
    trip_root_rule,
  )
}

///|
pub impl Parameter for @engine_api.MatchParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  parse_with_rule(
    input,
    position,
    @engine_api.MatchParameters::new(),
    match_root_rule,
  )
}

///|
pub impl Parameter for @engine_api.TileParameters with fn parse_parameter_prefix(
  input,
  position,
) {
  tile_prefix(input, position)
}
