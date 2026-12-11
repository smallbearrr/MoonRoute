// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/turn_path_compressor.hpp, src/extractor/turn_path_compressor.cpp

///|
test "successive contractions update indexed turn paths in place" {
  let node_restriction = @model.TurnRestriction::new(
    NodePath({ from: 2, via: 3, to: 2, }),
    is_only=true,
  )
  let way_restriction = @model.TurnRestriction::new(
    WayPath({ from: 6, via: [4, 3, 2, 1, 0, 5], to: 7, }),
  )
  let maneuvers : Array[@model.UnresolvedManeuverOverride] = [
    {
      turn_path: WayPath({ from: 2, via: [3, 4, 5, 3], to: 2, }),
      instruction_node: 4,
      override_type: @model.Turn,
      direction: @model.Left,
    },
  ]
  let maneuver = maneuvers[0]
  let compressor = @ebg.TurnPathCompressor::TurnPathCompressor(
    [node_restriction, way_restriction],
    maneuvers,
  )

  compressor.compress(1, 2, 3)
  assert_true(
    node_restriction.turn_path == NodePath({ from: 1, via: 3, to: 1, }),
  )
  assert_eq(way_restriction.turn_path.as_via_way_path().via, [4, 3, 1, 0, 5])
  assert_true(
    maneuver.turn_path == WayPath({ from: 1, via: [3, 4, 5, 3], to: 1, }),
  )
  assert_true(physical_equal(maneuver, maneuvers[0]))

  compressor.compress(3, 1, 0)
  assert_true(
    node_restriction.turn_path == NodePath({ from: 0, via: 3, to: 0, }),
  )
  assert_true(node_restriction.is_only)
  assert_true(
    way_restriction.turn_path == WayPath({ from: 6, via: [4, 3, 0, 5], to: 7, }),
  )
  assert_true(
    maneuver.turn_path == WayPath({ from: 0, via: [3, 4, 5, 3], to: 0, }),
  )
  assert_eq(maneuvers[0].instruction_node, 4)
  assert_eq(maneuvers[0].override_type, @model.Turn)
  assert_eq(maneuvers[0].direction, @model.Left)
}
