// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/area_visibility.cpp

///|
struct Fixture {
  outer : @engine_area.Ring
  obstacle : @engine_area.Ring
  rings : Array[@engine_area.Ring]
}

///|
fn point(x : Double, y : Double) -> @engine_area.Point {
  { x, y, }
}

///|
fn fixture(with_obstacle : Bool) -> Fixture {
  let outer : Array[@engine_area.Point] = [
    point(0, 0),
    point(10, 0),
    point(10, 10),
    point(0, 10),
  ]
  let obstacle : Array[@engine_area.Point] = [
    point(3, 3),
    point(7, 3),
    point(7, 7),
    point(3, 7),
  ]
  let rings = [outer[:]]
  if with_obstacle {
    rings.push(obstacle[:])
  }
  { outer: outer[:], obstacle: obstacle[:], rings, }
}

///|
fn sees(fixture : Fixture, from : @engine_area.Point, vertex : Int32) -> Bool {
  @engine_area.visible_vertices(from, fixture.rings).contains(vertex)
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_inside_and_outside" {
  let f = fixture(true)
  assert_true(@engine_area.inside_area(point(1, 1), f.rings))
  assert_true(@engine_area.inside_area(point(9, 9), f.rings))
  assert_false(@engine_area.inside_area(point(-1, 5), f.rings))
  assert_false(@engine_area.inside_area(point(11, 5), f.rings))
  assert_false(@engine_area.inside_area(point(5, 5), f.rings))
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_open_square_sees_every_corner" {
  let f = fixture(false)
  let visible = @engine_area.visible_vertices(point(5, 5), f.rings)
  assert_eq(visible, [0, 1, 2, 3])
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_obstacle_hides_what_is_behind_it" {
  let f = fixture(true)
  let from = point(1, 1)
  assert_true(sees(f, from, 0))
  assert_true(sees(f, from, 1))
  assert_true(sees(f, from, 3))
  assert_false(sees(f, from, 2))
  assert_true(sees(f, from, 4))
  assert_true(sees(f, from, 5))
  assert_true(sees(f, from, 7))
  assert_false(sees(f, from, 6))
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_reports_obstacle_corners" {
  let f = fixture(true)
  let visible = @engine_area.visible_vertices(point(1, 5), f.rings)
  assert_true(visible.any(i => i >= 4))
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_target_vertex_is_not_hidden_by_its_own_edges" {
  let f = fixture(true)
  assert_true(sees(f, point(2.5, 2.5), 4))
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_a_wall_is_visible_along_its_length" {
  let f = fixture(true)
  assert_true(sees(f, f.outer[0], 1))
  assert_true(sees(f, f.outer[0], 3))
  assert_true(sees(f, f.outer[2], 1))
  assert_true(sees(f, f.outer[2], 3))
  assert_true(sees(f, f.obstacle[0], 5))
  assert_true(sees(f, f.obstacle[0], 7))
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_a_diagonal_from_a_corner_is_not_blocked" {
  let f = fixture(false)
  assert_true(sees(f, f.outer[0], 2))
  assert_true(sees(f, f.outer[1], 3))
}

///|
fn side(
  a : @engine_area.Point,
  b : @engine_area.Point,
  c : @engine_area.Point,
) -> Int32 {
  let cross = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
  if cross > 0.0 {
    1
  } else if cross < 0.0 {
    -1
  } else {
    0
  }
}

///|
fn properly_crosses_any_ring(
  from : @engine_area.Point,
  to : @engine_area.Point,
  rings : ArrayView[@engine_area.Ring],
) -> Bool {
  for ring in rings {
    for i, a in ring {
      let b = ring[(i + 1) % ring.length()]
      if side(from, to, a) * side(from, to, b) < 0 &&
        side(a, b, from) * side(a, b, to) < 0 {
        return true
      }
    }
  }
  false
}

///|
fn sample_on_ring(
  at : @engine_area.Point,
  rings : ArrayView[@engine_area.Ring],
) -> Bool {
  for ring in rings {
    for i, a in ring {
      let b = ring[(i + 1) % ring.length()]
      let dx = b.x - a.x
      let dy = b.y - a.y
      let len = dx * dx + dy * dy
      let u = if len > 0.0 {
        (((at.x - a.x) * dx + (at.y - a.y) * dy) / len).clamp(min=0.0, max=1.0)
      } else {
        0.0
      }
      let ex = at.x - (a.x + u * dx)
      let ey = at.y - (a.y + u * dy)
      if ex * ex + ey * ey < 1.0e-18 {
        return true
      }
    }
  }
  false
}

///|
test "unit_tests/engine/area_visibility.cpp::area_visibility_test/area_visibility_reports_every_line_that_stays_inside" {
  let shapes = [
    [[point(0, 0), point(10, 0), point(10, 10), point(0, 10)]],
    [
      [point(0, 0), point(10, 0), point(10, 10), point(0, 10)],
      [point(3, 3), point(7, 3), point(7, 7), point(3, 7)],
    ],
    [
      [
        point(0, 0),
        point(10, 0),
        point(10, 4),
        point(4, 4),
        point(4, 10),
        point(0, 10),
      ],
    ],
    [
      [point(0, 0), point(12, 0), point(12, 12), point(0, 12)],
      [point(2, 2), point(5, 2), point(5, 5), point(2, 5)],
      [point(7, 7), point(10, 7), point(10, 10), point(7, 10)],
    ],
  ]
  let mut checked = 0
  for shape in shapes {
    let rings = shape.map(ring => ring[:])
    let vertices = []
    for ring in shape {
      for vertex in ring {
        vertices.push(vertex)
      }
    }

    for v, from in vertices {
      let reported = @engine_area.visible_vertices(from, rings)
      for w, to in vertices {
        if w == v || properly_crosses_any_ring(from, to, rings) {
          continue
        }

        // Sample the segment interior to detect paths outside the area, such as
        // a diagonal across the notch of the L. A wall counts as inside.
        let mut leaves = false
        for k in 1..<16 {
          let t = k.to_double() / 16.0
          let at = point(
            from.x + (to.x - from.x) * t,
            from.y + (to.y - from.y) * t,
          )
          let on_a_ring = sample_on_ring(at, rings)
          if !@engine_area.inside_area(at, rings) && !on_a_ring {
            leaves = true
            break
          }
        }
        if leaves {
          continue
        }

        checked += 1
        assert_true(
          reported.contains(w),
          msg="vertex \{v} should see vertex \{w}",
        )
      }
    }
  }
  assert_true(checked > 100)
}
