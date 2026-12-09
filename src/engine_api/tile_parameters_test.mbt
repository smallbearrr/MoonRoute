// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/tile_parameters.hpp

///|
test "tile coordinates can be corrected through a reference" {
  let parameters : @engine_api.TileParameters = { x: 4096U, y: 0U, z: 12U, }
  let reference = parameters
  assert_false(parameters.is_valid())

  reference.x = 4095U
  assert_true(parameters.is_valid())
}

///|
test "tile validation uses the current coordinates and zoom" {
  let parameters : @engine_api.TileParameters = { x: 0U, y: 0U, z: 12U, }
  assert_true(parameters.is_valid())

  parameters.x = 1U
  assert_true(parameters.is_valid())

  parameters.y = 4096U
  assert_false(parameters.is_valid())

  parameters.z = 13U
  assert_true(parameters.is_valid())
}
