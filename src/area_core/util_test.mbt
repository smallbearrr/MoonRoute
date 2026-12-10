// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/util.cpp

///|
test "unit_tests/extractor/area/util.cpp::area_util_test/area_util_test_geometry" {
  let o = @geometry.Point::{ x: 0.0, y: 0.0, }
  let x = @geometry.Point::{ x: 10.0, y: 0.0, }
  let y = @geometry.Point::{ x: 0.0, y: 10.0, }
  let d = @geometry.Point::{ x: 10.0, y: 10.0, }
  let dd = @geometry.Point::{ x: 20.0, y: 20.0, }

  assert_true(left(o, x, d))
  assert_true(left(o, d, y))
  assert_true(left(o, x, y))
  assert_false(left(o, y, d))
  assert_false(left(o, d, x))
  assert_false(left(o, y, x))
  assert_true(collinear(o, d, dd))
  assert_false(left(o, d, d))
  assert_false(left(o, o, o))

  let expected = @geometry.Point::{ x: 5.0, y: 5.0, }
  let intersection = @ref.Ref::new(@geometry.Point::{ x: 0.0, y: 0.0, })
  assert_true(intersect(o, d, x, y, Some(intersection)))
  assert_true(@geometry.equals(intersection.val, expected))
  assert_false(intersect(dd, d, x, y, None))
  assert_true(intersect(dd, d, x, y, Some(intersection), ray_segment=true))
  assert_true(@geometry.equals(intersection.val, expected))
  assert_false(intersect(o, x, x, d, None))
  assert_false(intersect(o, y, y, d, None))
  assert_false(intersect(o, d, d, x, None))
  assert_false(intersect(o, d, d, y, None))

  assert_true(in_closed_cone(y, o, x, y))
  assert_true(in_closed_cone(y, o, x, d))
  assert_true(in_closed_cone(y, o, x, x))
  assert_false(in_closed_cone(x, o, y, d))

  let node_a = @osmium.NodeRef::new(
    ref=1L,
    location=@osmium.Location::new(lon=0.0, lat=0.0),
  )
  let node_b = @osmium.NodeRef::new(
    ref=2L,
    location=@osmium.Location::new(lon=10.0, lat=0.0),
  )
  let node_c = @osmium.NodeRef::new(
    ref=3L,
    location=@osmium.Location::new(lon=10.0, lat=10.0),
  )
  assert_true(
    left(
      NodeRefPoint::new(node_a),
      NodeRefPoint::new(node_b),
      NodeRefPoint::new(node_c),
    ),
  )
  set_node_ref_coordinate(node_c, 0, 11.0)
  assert_eq(node_ref_coordinate(node_c, 0), 11.0)
}

///|
test "unit_tests/extractor/area/util.cpp::area_util_test/area_util_test_collinear_tolerance" {
  let a = @geometry.Point::{ x: 0.0, y: 0.0, }
  let b = @geometry.Point::{ x: 50.0, y: 0.0, }
  let c = @geometry.Point::{ x: 50.0, y: 50.0, }
  assert_false(collinear(a, b, c))

  let a = @geometry.Point::{ x: 0.0, y: 0.0, }
  let b = @geometry.Point::{ x: 50.0, y: 0.000000001, }
  let c = @geometry.Point::{ x: 100.0, y: 0.0, }
  assert_true(collinear(a, b, c))

  let a = @geometry.Point::{ x: 13.4000000, y: 52.5000000, }
  let b = @geometry.Point::{ x: 13.4005000, y: 52.5000000, }
  let c = @geometry.Point::{ x: 13.4005000, y: 52.5003000, }
  assert_false(collinear(a, b, c))

  let a = @geometry.Point::{ x: 13.400, y: 52.500, }
  let b = @geometry.Point::{ x: 13.401, y: 52.501, }
  let c = @geometry.Point::{ x: 13.402, y: 52.502, }
  assert_true(collinear(a, b, c))
}

///|
test "unit_tests/extractor/area/util.cpp::area_util_test/area_util_a_touch_at_an_endpoint_is_not_a_crossing" {
  let from = @geometry.Point::{ x: 1.003304, y: 1.0009790000000001, }
  let to = @geometry.Point::{ x: 1.003304, y: 1.0028539999999999, }
  let edge_left = @geometry.Point::{ x: 1.002507, y: 1.002066, }
  let edge_right = @geometry.Point::{ x: 1.003304, y: 1.002066, }
  assert_false(intersect(from, to, edge_left, edge_right, None))
  assert_false(intersect(edge_left, edge_right, from, to, None))

  let edge_top = @geometry.Point::{ x: 1.003304, y: 1.002854, }
  assert_false(intersect(from, to, edge_right, edge_top, None))

  let a = @geometry.Point::{ x: 0.0, y: 0.0, }
  let b = @geometry.Point::{ x: 0.0, y: 10.0, }
  let c = @geometry.Point::{ x: -5.0, y: 5.0, }
  let e = @geometry.Point::{ x: 0.0, y: 5.0, }
  assert_false(intersect(a, b, c, e, None))
  assert_false(intersect(c, e, a, b, None))

  let g = @geometry.Point::{ x: -5.0, y: 5.0, }
  let h = @geometry.Point::{ x: 5.0, y: 5.0, }
  assert_true(intersect(a, b, g, h, None))
}

///|
test "unit_tests/extractor/area/util.cpp::area_util_test/area_util_touching_is_never_a_crossing_at_lonlat_scale" {
  let origin = 1.0
  let grid = 0.000001
  let mut checked = 0
  let mut wrong = 0

  for column = 1; column <= 40; column = column + 1 {
    for low = 1; low <= 12; low = low + 1 {
      for high = low + 2; high <= low + 14; high = high + 3 {
        let x = origin + column.to_double() * 797.0 * grid
        let y0 = origin + low.to_double() * 1087.0 * grid
        let y1 = origin + high.to_double() * 1087.0 * grid
        let y = origin + ((low + high) / 2).to_double() * 1087.0 * grid
        let top = @geometry.Point::{ x, y: y1, }
        let bottom = @geometry.Point::{ x, y: y0, }
        let left = @geometry.Point::{ x: x - 613.0 * grid, y, }
        let touch = @geometry.Point::{ x, y, }
        checked = checked + 1
        if intersect(bottom, top, left, touch, None) {
          wrong = wrong + 1
        }
        if intersect(left, touch, bottom, top, None) {
          wrong = wrong + 1
        }
      }
    }
  }
  assert_true(checked > 500)
  assert_eq(wrong, 0)
}
