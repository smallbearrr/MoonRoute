// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/tile_parameter_grammar.hpp

///|
pub struct TileRuleDef {
  literal : String
}

///|
pub let tile_rule_def : TileRuleDef = {
  literal: "tile(<uint>,<uint>,<uint>).mvt",
}

///|
pub fn tile_rule(input : String) -> @engine_api.TileParameters? {
  parse_parameters(input)
}

///|
fn tile_prefix(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.TileParameters? {
  guard take_literal(input, position, b"tile(") else { return None }
  guard parse_unsigned(input, position, 0xffffffffU) is Some(x) else {
    return None
  }
  guard take_byte(input, position, b',') else { return None }
  guard parse_unsigned(input, position, 0xffffffffU) is Some(y) else {
    return None
  }
  guard take_byte(input, position, b',') else { return None }
  guard parse_unsigned(input, position, 0xffffffffU) is Some(z) else {
    return None
  }
  guard take_literal(input, position, b").mvt") else { return None }
  Some({ x, y, z, })
}
