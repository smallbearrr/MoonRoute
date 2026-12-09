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
  if !input.has_prefix("tile(") || !input.has_suffix(").mvt") {
    return None
  }
  let coordinates = input[5:input.length() - 5].split(",").to_array()
  if coordinates.length() != 3 {
    return None
  }
  try {
    let x = @string.parse_uint(coordinates[0])
    let y = @string.parse_uint(coordinates[1])
    let z = @string.parse_uint(coordinates[2])
    Some({ x, y, z, })
  } catch {
    _ => None
  }
}
