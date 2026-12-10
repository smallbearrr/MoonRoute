// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/area_geodesic.cpp

///|
let metre : Double = 1.0 / 111319.49

///|
fn at(x : Double, y : Double) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(x * metre),
    @geo.FloatLatitude(y * metre),
  )
}

///|
type CoordinateRings = Array[ArrayView[@geo.Coordinate]]

///|
struct Plaza {
  block : Array[@geo.Coordinate]
  rings : CoordinateRings
}

///|
fn plaza(side~ : Double = 1000.0, obstacle~ : Double = 0.0) -> Plaza {
  let outer = [at(0, 0), at(side, 0), at(side, side), at(0, side)]
  let block = if obstacle > 0.0 {
    let lo = (side - obstacle) / 2
    let hi = lo + obstacle
    [at(lo, lo), at(hi, lo), at(hi, hi), at(lo, hi)]
  } else {
    []
  }
  let rings = if block.is_empty() { [outer[:]] } else { [outer[:], block[:]] }
  { block, rings, }
}

///|
let next_area_key : Ref[UInt64] = Ref(1UL)

///|
fn fresh_key() -> UInt64 {
  let key = next_area_key.val
  next_area_key.val += 1UL
  key
}

///|
fn require_geodesic(
  found : @engine_area.Geodesic?,
) -> @engine_area.Geodesic raise {
  guard found is Some(geodesic) else { fail("Expected a geodesic") }
  geodesic
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_straight_across_an_empty_plaza" {
  let plaza = plaza()
  let from = at(100, 100)
  let to = at(900, 900)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), plaza.rings, from, to),
  )
  assert_true(found.bends.is_empty())
  assert_true(
    close_percent(found.length, @geo.great_circle_distance(from, to), 0.5),
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_bends_round_an_obstacle" {
  let plaza = plaza(side=1000.0, obstacle=400.0)
  let from = at(100, 500)
  let to = at(900, 500)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), plaza.rings, from, to),
  )
  assert_false(found.bends.is_empty())
  let straight = @geo.great_circle_distance(from, to)
  assert_true(found.length > straight)
  assert_true(found.length < straight * 1.3)
  for bend in found.bends {
    assert_true(
      plaza.block.any(corner => @geo.great_circle_distance(corner, bend) < 0.5),
    )
  }
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_takes_the_shorter_way_round" {
  let plaza = plaza(side=1000.0, obstacle=400.0)
  let from = at(100, 200)
  let to = at(900, 200)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), plaza.rings, from, to),
  )
  assert_true(found.bends.is_empty())
  assert_true(
    close_percent(found.length, @geo.great_circle_distance(from, to), 0.5),
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_from_a_point_to_itself_is_nothing" {
  let plaza = plaza()
  let here = at(400, 400)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), plaza.rings, here, here),
  )
  assert_true(found.length.abs() <= 1.0e-6)
  assert_true(found.bends.is_empty())
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_between_neighbouring_points" {
  let plaza = plaza()
  let from = at(500, 500)
  let to = at(500.5, 500)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), plaza.rings, from, to),
  )
  assert_true(found.bends.is_empty())
  assert_true(found.length < 1.0)
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_declines_points_that_are_not_inside" {
  let plaza = plaza(side=1000.0, obstacle=400.0)
  let inside = at(100, 100)
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      plaza.rings,
      at(-50, 500),
      inside,
    )
    is None,
  )
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      plaza.rings,
      inside,
      at(1500, 500),
    )
    is None,
  )
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      plaza.rings,
      inside,
      at(500, 500),
    )
    is None,
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_declines_a_degenerate_area" {
  let two = [at(0, 0), at(100, 0)]
  let sliver = [two[:]]
  assert_true(
    @engine_area.geodesic_between(1, fresh_key(), sliver, at(10, 0), at(20, 0))
    is None,
  )

  let none : CoordinateRings = []
  assert_true(
    @engine_area.geodesic_between(1, fresh_key(), none, at(10, 0), at(20, 0))
    is None,
  )

  let empty : Array[@geo.Coordinate] = []
  let empty_ring = [empty[:]]
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      empty_ring,
      at(10, 0),
      at(20, 0),
    )
    is None,
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_declines_an_area_that_is_too_big" {
  let count = @engine_area.GEODESIC_MAX_VERTICES + 1
  let ring = Array::makei(count, i => {
    let angle = 2.0 * @math.PI * i.to_double() / count.to_double()
    at(500.0 + 400.0 * @math.cos(angle), 500.0 + 400.0 * @math.sin(angle))
  })
  let rings = [ring[:]]
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      rings,
      at(500, 500),
      at(520, 520),
    )
    is None,
  )

  ignore(ring.pop())
  let smaller = [ring[:]]
  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      smaller,
      at(500, 500),
      at(520, 520),
    )
    is Some(_),
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_threads_a_one_metre_gap" {
  let outer = [at(0, 0), at(1000, 0), at(1000, 1000), at(0, 1000)]
  let wall = [at(1, 480), at(999, 480), at(999, 520), at(1, 520)]
  let rings = [outer[:], wall[:]]
  let from = at(100, 200)
  let to = at(100, 800)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), rings, from, to),
  )
  let turns_at = corner => {
    found.bends.any(bend => @geo.great_circle_distance(bend, corner) < 1.0)
  }
  assert_true(turns_at(at(1, 480)))
  assert_true(turns_at(at(1, 520)))
  let straight = @geo.great_circle_distance(from, to)
  assert_true(found.length > straight)
  assert_true(found.length < 1.1 * straight)
  assert_true(found.bends.length() >= 1)
  for bend in found.bends {
    let is_corner = (ring : Array[@geo.Coordinate]) => {
      ring.any(corner => @geo.great_circle_distance(corner, bend) < 1.0)
    }
    assert_true(is_corner(wall) || is_corner(outer))
  }
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_bends_at_a_concave_corner_of_the_boundary" {
  let outer = [
    at(0, 0),
    at(400, 0),
    at(400, 600),
    at(1000, 600),
    at(1000, 1000),
    at(0, 1000),
  ]
  let rings = [outer[:]]
  let from = at(200, 100)
  let to = at(900, 800)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), rings, from, to),
  )
  assert_eq(found.bends.length(), 1)
  assert_true(@geo.great_circle_distance(found.bends[0], at(400, 600)) < 0.5)
  assert_true(found.length > @geo.great_circle_distance(from, to))
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_survives_duplicate_and_collinear_vertices" {
  let outer = [
    at(0, 0),
    at(500, 0),
    at(1000, 0),
    at(1000, 1000),
    at(1000, 1000),
    at(0, 1000),
  ]
  let rings = [outer[:]]
  let from = at(100, 100)
  let to = at(900, 900)
  let found = require_geodesic(
    @engine_area.geodesic_between(1, fresh_key(), rings, from, to),
  )
  assert_true(found.bends.is_empty())
  assert_true(
    close_percent(found.length, @geo.great_circle_distance(from, to), 0.5),
  )
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_handles_points_on_the_boundary" {
  let plaza = plaza()
  let inside = at(500, 500)
  for edge_case in [at(0, 0), at(500, 0), at(1000, 1000)] {
    if @engine_area.geodesic_between(
        1,
        fresh_key(),
        plaza.rings,
        edge_case,
        inside,
      )
      is Some(found) {
      assert_true(found.length >= 0.0)
    }
  }
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_caches_the_graph_per_area_and_dataset" {
  @engine_area.forget_cached_geodesics()
  assert_eq(@engine_area.cached_geodesic_count(), 0)

  let plaza = plaza(side=1000.0, obstacle=400.0)
  let key = fresh_key()
  assert_true(
    @engine_area.geodesic_between(
      7,
      key,
      plaza.rings,
      at(100, 100),
      at(200, 200),
    )
    is Some(_),
  )
  assert_eq(@engine_area.cached_geodesic_count(), 1)

  assert_true(
    @engine_area.geodesic_between(
      7,
      key,
      plaza.rings,
      at(100, 900),
      at(900, 100),
    )
    is Some(_),
  )
  assert_eq(@engine_area.cached_geodesic_count(), 1)

  assert_true(
    @engine_area.geodesic_between(
      7,
      fresh_key(),
      plaza.rings,
      at(100, 100),
      at(200, 200),
    )
    is Some(_),
  )
  assert_eq(@engine_area.cached_geodesic_count(), 2)
  assert_true(
    @engine_area.geodesic_between(
      8,
      key,
      plaza.rings,
      at(100, 100),
      at(200, 200),
    )
    is Some(_),
  )
  assert_eq(@engine_area.cached_geodesic_count(), 3)

  @engine_area.forget_cached_geodesics()
  assert_eq(@engine_area.cached_geodesic_count(), 0)
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_does_not_build_a_graph_for_a_point_it_does_not_hold" {
  @engine_area.forget_cached_geodesics()
  let corners = [at(0, 0), at(1000, 0), at(0, 1000)]
  let rings = [corners[:]]

  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      rings,
      at(600, 600),
      at(700, 700),
    )
    is None,
  )
  assert_eq(@engine_area.cached_geodesic_count(), 0)

  assert_true(
    @engine_area.geodesic_between(
      1,
      fresh_key(),
      rings,
      at(100, 100),
      at(200, 200),
    )
    is Some(_),
  )
  assert_eq(@engine_area.cached_geodesic_count(), 1)
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_cache_is_bounded_and_eviction_is_invisible" {
  @engine_area.forget_cached_geodesics()
  let plaza = plaza(side=1000.0, obstacle=400.0)
  let from = at(100, 500)
  let to = at(900, 500)

  let first = require_geodesic(
    @engine_area.geodesic_between(1, 1000, plaza.rings, from, to),
  )
  for i in 0..<(@engine_area.GEODESIC_CACHE_SIZE * 2) {
    assert_true(
      @engine_area.geodesic_between(
        1,
        2000UL + i.to_uint64(),
        plaza.rings,
        from,
        to,
      )
      is Some(_),
    )
  }
  assert_eq(
    @engine_area.cached_geodesic_count(),
    @engine_area.GEODESIC_CACHE_SIZE,
  )

  let again = require_geodesic(
    @engine_area.geodesic_between(1, 1000, plaza.rings, from, to),
  )
  assert_true(close_percent(again.length, first.length, 1.0e-6))
  assert_eq(again.bends.length(), first.bends.length())

  @engine_area.forget_cached_geodesics()
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_is_symmetric" {
  let plaza = plaza(side=1000.0, obstacle=400.0)
  let key = fresh_key()
  let from = at(100, 450)
  let to = at(900, 550)

  let there = require_geodesic(
    @engine_area.geodesic_between(1, key, plaza.rings, from, to),
  )
  let back = require_geodesic(
    @engine_area.geodesic_between(1, key, plaza.rings, to, from),
  )
  assert_true(close_percent(there.length, back.length, 1.0e-6))
  assert_eq(there.bends.length(), back.bends.length())
  for i, bend in there.bends {
    let mirrored = back.bends[back.bends.length() - 1 - i]
    assert_true(@geo.great_circle_distance(bend, mirrored) < 0.5)
  }
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_length_matches_the_path_it_reports" {
  for obstacle in [0.0, 200.0, 400.0, 700.0] {
    let plaza = plaza(side=1000.0, obstacle~)
    let key = fresh_key()
    for
      (from, to) in [
        (at(100, 100), at(900, 900)),
        (at(100, 500), at(900, 500)),
        (at(150, 850), at(850, 150)),
      ] {
      guard @engine_area.geodesic_between(1, key, plaza.rings, from, to)
        is Some(found) else {
        continue
      }
      let mut walked = 0.0
      let mut previous = from
      for bend in found.bends {
        walked += @geo.great_circle_distance(previous, bend)
        previous = bend
      }
      walked += @geo.great_circle_distance(previous, to)
      assert_true(close_percent(walked, found.length, 0.01))
    }
  }
}

///|
test "unit_tests/engine/area_geodesic.cpp::area_geodesic_test/geodesic_does_not_confuse_two_areas_filed_under_one_key" {
  @engine_area.forget_cached_geodesics()

  let open_plaza = plaza(side=1000.0)
  let blocked = plaza(side=1000.0, obstacle=600.0)
  let from = at(100, 500)
  let to = at(900, 500)

  let straight = require_geodesic(
    @engine_area.geodesic_between(1, 42, open_plaza.rings, from, to),
  )
  assert_true(straight.bends.is_empty())

  let around = require_geodesic(
    @engine_area.geodesic_between(1, 42, blocked.rings, from, to),
  )
  assert_false(
    around.bends.is_empty(),
    msg="the second area was answered from the first area's graph",
  )
  assert_true(around.length > straight.length)

  let again = require_geodesic(
    @engine_area.geodesic_between(1, 42, open_plaza.rings, from, to),
  )
  assert_true(again.bends.is_empty())
  assert_true(close_percent(again.length, straight.length, 1.0e-6))

  @engine_area.forget_cached_geodesics()
}
