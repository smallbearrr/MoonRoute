// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/area_clearance.cpp

///|
const CLEARANCE_TOLERANCE : Double = 1.0e-9

///|
fn clearance_rings(with_block~ : Bool = true) -> Array[@engine_area.Ring] {
  let outer : Array[@engine_area.Point] = [
    { x: 0, y: 0, },
    { x: 10, y: 0, },
    { x: 10, y: 10, },
    { x: 0, y: 10, },
  ]
  let block : Array[@engine_area.Point] = [
    { x: 4, y: 4, },
    { x: 6, y: 4, },
    { x: 6, y: 6, },
    { x: 4, y: 6, },
  ]
  if with_block {
    [outer[:], block[:]]
  } else {
    [outer[:]]
  }
}

///|
fn close_percent(actual : Double, expected : Double, percent : Double) -> Bool {
  let delta = (actual - expected).abs()
  let fraction = percent / 100.0
  delta <= fraction * actual.abs() && delta <= fraction * expected.abs()
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/distance_to_a_wall" {
  let rings = clearance_rings(with_block=false)
  let near_left = @engine_area.clearance({ x: 1, y: 5, }, rings)
  assert_true(close_percent(near_left.distance, 1.0, CLEARANCE_TOLERANCE))
  assert_true(close_percent(near_left.nearest.x, 0.0, CLEARANCE_TOLERANCE))
  assert_true(close_percent(near_left.nearest.y, 5.0, CLEARANCE_TOLERANCE))
  assert_true(close_percent(near_left.gradient.x, 1.0, CLEARANCE_TOLERANCE))
  assert_true(near_left.gradient.y.abs() <= 1.0e-12)
  let centre = @engine_area.clearance({ x: 5, y: 5, }, rings)
  assert_true(close_percent(centre.distance, 5.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/distance_to_a_corner" {
  let rings = clearance_rings(with_block=false)
  let at = @engine_area.clearance({ x: -1, y: -1, }, rings)
  assert_true(close_percent(at.distance, 2.0.sqrt(), CLEARANCE_TOLERANCE))
  assert_true(at.nearest.x.abs() <= 1.0e-12)
  assert_true(at.nearest.y.abs() <= 1.0e-12)
  let inside = @engine_area.clearance({ x: 1, y: 1, }, rings)
  assert_true(close_percent(inside.distance, 1.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/the_block_counts_as_much_as_the_walls" {
  let rings = clearance_rings()
  let tie = @engine_area.clearance({ x: 5, y: 2, }, rings)
  assert_true(close_percent(tie.distance, 2.0, CLEARANCE_TOLERANCE))
  let blocked = @engine_area.clearance({ x: 5, y: 3, }, rings)
  assert_true(close_percent(blocked.distance, 1.0, CLEARANCE_TOLERANCE))
  assert_eq(blocked.ring, 1)
  assert_true(close_percent(blocked.gradient.y, -1.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/a_point_on_the_geometry_has_no_gradient" {
  let rings = clearance_rings()
  let on_wall = @engine_area.clearance({ x: 0, y: 5, }, rings)
  assert_true(on_wall.distance.abs() <= 1.0e-12)
  assert_true(on_wall.gradient.x.abs() <= 1.0e-12)
  assert_true(on_wall.gradient.y.abs() <= 1.0e-12)
  let on_corner = @engine_area.clearance({ x: 4, y: 4, }, rings)
  assert_true(on_corner.distance.abs() <= 1.0e-12)
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/a_point_outside_gets_its_distance_to_the_boundary" {
  let rings = clearance_rings(with_block=false)
  let outside = @engine_area.clearance({ x: -3, y: 5, }, rings)
  assert_true(close_percent(outside.distance, 3.0, CLEARANCE_TOLERANCE))
  assert_true(close_percent(outside.gradient.x, -1.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/inside_the_block_measures_to_the_block" {
  let at = @engine_area.clearance({ x: 5, y: 5, }, clearance_rings())
  assert_true(close_percent(at.distance, 1.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/degenerate_rings_do_not_divide_by_zero" {
  let repeated : Array[@engine_area.Point] = [
    { x: 0, y: 0, },
    { x: 0, y: 0, },
    { x: 10, y: 0, },
    { x: 10, y: 10, },
    { x: 0, y: 10, },
  ]
  let at = @engine_area.clearance({ x: 5, y: 5, }, [repeated[:]])
  assert_true(close_percent(at.distance, 5.0, CLEARANCE_TOLERANCE))
  assert_true(at.gradient.x.is_finite())
  assert_true(at.gradient.y.is_finite())

  let single : Array[@engine_area.Point] = [{ x: 1, y: 1, }]
  let with_single = @engine_area.clearance({ x: 5, y: 5, }, [
    repeated[:],
    single[:],
  ])
  assert_true(close_percent(with_single.distance, 5.0, CLEARANCE_TOLERANCE))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/no_rings_at_all" {
  let nothing = @engine_area.clearance({ x: 5, y: 5, }, [])
  assert_true(nothing.distance.abs() <= 1.0e-12)
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/the_gradient_is_the_direction_clearance_grows_in" {
  let rings = clearance_rings()
  let at : @engine_area.Point = { x: 2.5, y: 5.0, }
  let here = @engine_area.clearance(at, rings)
  let step = 1.0e-6
  let forward : @engine_area.Point = {
    x: at.x + here.gradient.x * step,
    y: at.y + here.gradient.y * step,
  }
  let there = @engine_area.clearance(forward, rings)
  assert_true(close_percent(there.distance - here.distance, step, 1.0e-4))

  let back : @engine_area.Point = {
    x: at.x - here.gradient.x * step,
    y: at.y - here.gradient.y * step,
  }
  let behind = @engine_area.clearance(back, rings)
  assert_true(close_percent(here.distance - behind.distance, step, 1.0e-4))
}

///|
test "unit_tests/engine/area_clearance.cpp::area_clearance_test/projected_units_convert_to_metres" {
  let equator = @engine_area.metres_per_projected_unit(0.0)
  assert_true(close_percent(equator, 111194.9, 0.1))
  assert_true(
    close_percent(
      @engine_area.metres_per_projected_unit(60.0),
      equator / 2,
      0.1,
    ),
  )
  assert_true(
    close_percent(
      @engine_area.metres_per_projected_unit(-45.0),
      @engine_area.metres_per_projected_unit(45.0),
      1.0e-9,
    ),
  )
  assert_true(@engine_area.metres_per_projected_unit(90.0) > 0.0)
}
