// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area_simplify.cpp

///|
fn simplify_at(id : Int64, x : Double, y : Double) -> @osmium.NodeRef {
  let metre = 1.0 / 111319.49079327358
  @osmium.NodeRef::new(
    ref=id,
    location=@osmium.Location::new(lon=x * metre, lat=y * metre),
  )
}

///|
fn simplify_square(outer : Array[@osmium.NodeRef]) -> OsmiumPolygon {
  { outer, inners: [], }
}

///|
fn simplified_ids(poly : OsmiumPolygon) -> Array[Int64] {
  poly.outer.map(node => node.ref)
}

///|
fn simplify_close_percent(
  actual : Double,
  expected : Double,
  percent : Double,
) -> Bool {
  let difference = (actual - expected).abs()
  let fraction = percent / 100.0
  difference <= fraction * actual.abs() &&
  difference <= fraction * expected.abs()
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/effective_area_of_a_right_triangle" {
  let area = effective_area(
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 100.0, 0.0),
    simplify_at(3L, 100.0, 200.0),
  )
  assert_true(simplify_close_percent(area, 10000.0, 0.5))
  assert_true(
    effective_area(
      simplify_at(1L, 0.0, 0.0),
      simplify_at(2L, 50.0, 0.0),
      simplify_at(3L, 100.0, 0.0),
    ).abs() <
    1.0e-6,
  )
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/drops_a_collinear_vertex" {
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 50.0, 0.0),
    simplify_at(3L, 100.0, 0.0),
    simplify_at(4L, 100.0, 100.0),
    simplify_at(5L, 0.0, 100.0),
  ])
  let simplified = simplify(poly, 1.0, @sorted_set.SortedSet([]))
  assert_eq(simplified.outer.length(), 4)
  assert_eq(simplified_ids(simplified), [1L, 3L, 4L, 5L])
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/keeps_every_corner_of_a_square" {
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 100.0, 0.0),
    simplify_at(3L, 100.0, 100.0),
    simplify_at(4L, 0.0, 100.0),
  ])
  assert_eq(simplify(poly, 1.0, @sorted_set.SortedSet([])).outer.length(), 4)
  assert_eq(simplify(poly, 1.0e9, @sorted_set.SortedSet([])).outer.length(), 3)
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/does_nothing_when_switched_off" {
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 50.0, 0.0),
    simplify_at(3L, 100.0, 0.0),
    simplify_at(4L, 100.0, 100.0),
    simplify_at(5L, 0.0, 100.0),
  ])
  assert_eq(simplify(poly, 0.0, @sorted_set.SortedSet([])).outer.length(), 5)
  assert_eq(simplify(poly, -1.0, @sorted_set.SortedSet([])).outer.length(), 5)
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/never_drops_a_pinned_vertex" {
  let entrance = simplify_at(2L, 50.0, 0.0)
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    entrance,
    simplify_at(3L, 100.0, 0.0),
    simplify_at(4L, 100.0, 100.0),
    simplify_at(5L, 0.0, 100.0),
  ])
  let simplified = simplify(poly, 1.0, @sorted_set.SortedSet([entrance]))
  assert_eq(simplified.outer.length(), 5)
  assert_eq(simplified_ids(simplified), [1L, 2L, 3L, 4L, 5L])
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/keeps_a_vertex_that_carries_shape" {
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 50.0, 20.0),
    simplify_at(3L, 100.0, 0.0),
    simplify_at(4L, 100.0, 100.0),
    simplify_at(5L, 0.0, 100.0),
  ])
  assert_eq(simplify(poly, 100.0, @sorted_set.SortedSet([])).outer.length(), 5)
  assert_eq(simplify(poly, 2000.0, @sorted_set.SortedSet([])).outer.length(), 4)
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/simplifies_obstacle_rings" {
  let poly = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 1000.0, 0.0),
    simplify_at(3L, 1000.0, 1000.0),
    simplify_at(4L, 0.0, 1000.0),
  ])
  poly.inners.push([
    simplify_at(10L, 400.0, 400.0),
    simplify_at(11L, 500.0, 400.0),
    simplify_at(12L, 600.0, 400.0),
    simplify_at(13L, 600.0, 600.0),
    simplify_at(14L, 400.0, 600.0),
  ])
  let simplified = simplify(poly, 1.0, @sorted_set.SortedSet([]))
  assert_eq(simplified.inners.length(), 1)
  assert_eq(simplified.inners[0].length(), 4)
  assert_eq(simplified.outer.length(), 4)
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/is_deterministic_over_tied_vertices" {
  let poly = simplify_square([])
  for i in 0..<24 {
    let angle = 2.0 * @math.PI * i.to_double() / 24.0
    poly.outer.push(
      simplify_at(
        (100 + i).to_int64(),
        500.0 + 100.0 * @math.cos(angle),
        500.0 + 100.0 * @math.sin(angle),
      ),
    )
  }
  let once = simplify(poly, 200.0, @sorted_set.SortedSet([]))
  let twice = simplify(poly, 200.0, @sorted_set.SortedSet([]))
  assert_eq(simplified_ids(once), simplified_ids(twice))
  assert_true(once.outer.length() < 24)
}

///|
test "unit_tests/extractor/area_simplify.cpp::area_simplify_test/keeps_the_polygon_as_drawn_when_thinning_makes_it_cross_itself" {
  let with_slit_into_the_dent = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 100.0, -3.0),
    simplify_at(3L, 200.0, 0.0),
    simplify_at(4L, 200.0, 100.0),
    simplify_at(5L, 105.0, 100.0),
    simplify_at(6L, 105.0, -1.0),
    simplify_at(7L, 95.0, -1.0),
    simplify_at(8L, 95.0, 100.0),
    simplify_at(9L, 0.0, 100.0),
  ])
  assert_eq(
    simplify(with_slit_into_the_dent, 400.0, @sorted_set.SortedSet([])).outer.length(),
    9,
  )
  let with_slit_above = simplify_square([
    simplify_at(1L, 0.0, 0.0),
    simplify_at(2L, 100.0, -3.0),
    simplify_at(3L, 200.0, 0.0),
    simplify_at(4L, 200.0, 100.0),
    simplify_at(5L, 105.0, 100.0),
    simplify_at(6L, 105.0, 1.0),
    simplify_at(7L, 95.0, 1.0),
    simplify_at(8L, 95.0, 100.0),
    simplify_at(9L, 0.0, 100.0),
  ])
  assert_eq(
    simplify(with_slit_above, 400.0, @sorted_set.SortedSet([])).outer.length(),
    8,
  )
}

///|
test "simplification returns independent values for disabled and active thresholds" {
  for threshold in [0.0, -1.0, 1.0] {
    let poly = simplify_square([
      simplify_at(1L, 0.0, 0.0),
      simplify_at(2L, 100.0, 0.0),
      simplify_at(3L, 100.0, 100.0),
      simplify_at(4L, 0.0, 100.0),
    ])
    poly.inners.push([
      simplify_at(5L, 20.0, 20.0),
      simplify_at(6L, 30.0, 20.0),
      simplify_at(7L, 20.0, 30.0),
    ])
    let result = simplify(poly, threshold, @sorted_set.SortedSet([]))
    let original_x = poly.outer[0].location.x
    let original_y = poly.inners[0][0].location.y
    result.outer[0].ref = 99L
    result.outer[0].location.set_lon(2.0)
    result.inners[0][0].location.set_lat(2.0)
    assert_eq(poly.outer[0].ref, 1L)
    assert_eq(poly.outer[0].location.x, original_x)
    assert_eq(poly.inners[0][0].location.y, original_y)
    result.outer.clear()
    assert_eq(poly.outer.length(), 4)
  }
}
