// MoonRoute infrastructure, no OSRM source.

///|
struct TestPoint {
  longitude : Double
  latitude : Double
}

///|
pub impl @geometry.Point2 for TestPoint with fn x(self) {
  self.longitude
}

///|
pub impl @geometry.Point2 for TestPoint with fn y(self) {
  self.latitude
}

///|
pub impl @geometry.Point2 for TestPoint with fn with_xy(_self, x, y) {
  TestPoint::{ longitude: x, latitude: y, }
}

///|
fn test_absolute(value : Double) -> Double {
  if value < 0.0 {
    -value
  } else {
    value
  }
}

///|
test "distances and projected coordinates" {
  let origin = @geometry.Point::{ x: 0.0, y: 0.0, }
  assert_eq(
    @geometry.distance(@geometry.Cartesian, origin, @geometry.Point::{
      x: 3.0,
      y: 4.0,
    }),
    5.0,
  )
  assert_eq(
    @geometry.comparable_distance(@geometry.Cartesian, origin, @geometry.Point::{
      x: 3.0,
      y: 4.0,
    }),
    25.0,
  )
  assert_true(
    test_absolute(
      @geometry.distance(@geometry.SphericalDegree, origin, @geometry.Point::{
        x: 1.0,
        y: 0.0,
      }) -
      0.01745329251994,
    ) <
    0.00000000000001,
  )
  assert_true(
    test_absolute(
      @geometry.distance(
        @geometry.SphericalDegree,
        @geometry.Point::{ x: 0.0, y: 90.0, },
        @geometry.Point::{ x: 0.0, y: -90.0, },
      ) -
      3.141592653589793,
    ) <
    0.00000000000001,
  )
  assert_eq(@geometry.distance(@geometry.SphericalDegree, origin, origin), 0.0)
  assert_true(
    @geometry.distance(
      @geometry.SphericalDegree,
      @geometry.Point::{ x: 179.0, y: 0.0, },
      @geometry.Point::{ x: -179.0, y: 0.0, },
    ) <
    0.04,
  )
  assert_true(
    test_absolute(
      @geometry.comparable_distance(@geometry.SphericalDegree, origin, @geometry.Point::{
        x: 1.0,
        y: 0.0,
      }) -
      0.0000761524218044,
    ) <
    0.00000000000001,
  )
  assert_true(
    @geometry.comparable_distance(@geometry.SphericalDegree, origin, @geometry.Point::{
      x: 2.0,
      y: 0.0,
    }) >
    @geometry.comparable_distance(@geometry.SphericalDegree, origin, @geometry.Point::{
      x: 1.0,
      y: 0.0,
    }),
  )
  assert_eq(@geometry.mercator_forward(0.0, 0.0), origin)
  assert_true(
    test_absolute(@geometry.mercator_forward(180.0, 0.0).x - 20037508.342789244) <
    0.0000001,
  )
  assert_true(
    test_absolute(@geometry.mercator_forward(0.0, 85.0).y - 19971868.880408563) <
    0.0000001,
  )
  assert_true(
    test_absolute(
      @geometry.mercator_forward(-12.0, -20.0).x +
      @geometry.mercator_forward(12.0, 20.0).x,
    ) <
    0.00000001,
  )
  assert_true(
    test_absolute(
      @geometry.mercator_forward(-12.0, -20.0).y +
      @geometry.mercator_forward(12.0, 20.0).y,
    ) <
    0.00000001,
  )
}

///|
test "boxes and polygon containment" {
  let bounds = @geometry.Box::new(@geometry.Point::{ x: 0.0, y: 0.0, }, @geometry.Point::{
    x: 10.0,
    y: 10.0,
  })
  assert_true(
    @geometry.within_box(@geometry.Point::{ x: 5.0, y: 5.0, }, bounds),
  )
  assert_false(
    @geometry.within_box(@geometry.Point::{ x: 0.0, y: 5.0, }, bounds),
  )
  assert_false(
    @geometry.within_box(@geometry.Point::{ x: 0.0, y: 0.0, }, bounds),
  )
  assert_false(
    @geometry.within_box(@geometry.Point::{ x: -1.0, y: 5.0, }, bounds),
  )
  assert_true(bounds.covers(@geometry.Point::{ x: 0.0, y: 10.0, }))
  let square = @geometry.Polygon::{
    outer: [
      @geometry.Point::{ x: 0.0, y: 0.0, },
      @geometry.Point::{ x: 10.0, y: 0.0, },
      @geometry.Point::{ x: 10.0, y: 10.0, },
      @geometry.Point::{ x: 0.0, y: 10.0, },
    ],
    inners: [],
  }
  assert_true(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 5.0, y: 5.0, },
      square,
    ),
  )
  assert_false(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 0.0, y: 5.0, },
      square,
    ),
  )
  assert_false(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 0.0, y: 0.0, },
      square,
    ),
  )
  let reversed = @geometry.Polygon::{
    outer: [
      @geometry.Point::{ x: 0.0, y: 10.0, },
      @geometry.Point::{ x: 10.0, y: 10.0, },
      @geometry.Point::{ x: 10.0, y: 0.0, },
      @geometry.Point::{ x: 0.0, y: 0.0, },
    ],
    inners: [],
  }
  assert_true(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 5.0, y: 5.0, },
      reversed,
    ),
  )
  let holed = @geometry.Polygon::{
    outer: square.outer,
    inners: [
      [
        @geometry.Point::{ x: 3.0, y: 3.0, },
        @geometry.Point::{ x: 7.0, y: 3.0, },
        @geometry.Point::{ x: 7.0, y: 7.0, },
        @geometry.Point::{ x: 3.0, y: 7.0, },
      ],
    ],
  }
  assert_false(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 5.0, y: 5.0, },
      holed,
    ),
  )
  assert_false(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 3.0, y: 5.0, },
      holed,
    ),
  )
  assert_true(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 2.0, y: 5.0, },
      holed,
    ),
  )
  let concave = @geometry.Polygon::{
    outer: [
      @geometry.Point::{ x: 0.0, y: 0.0, },
      @geometry.Point::{ x: 6.0, y: 0.0, },
      @geometry.Point::{ x: 6.0, y: 2.0, },
      @geometry.Point::{ x: 2.0, y: 2.0, },
      @geometry.Point::{ x: 2.0, y: 6.0, },
      @geometry.Point::{ x: 0.0, y: 6.0, },
    ],
    inners: [],
  }
  assert_true(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 1.0, y: 5.0, },
      concave,
    ),
  )
  assert_false(
    @geometry.within_polygon(
      @geometry.Cartesian,
      @geometry.Point::{ x: 4.0, y: 4.0, },
      concave,
    ),
  )
  let geographic = @geometry.Polygon::{
    outer: [
      @geometry.Point::{ x: -4.0, y: 10.0, },
      @geometry.Point::{ x: 4.0, y: 10.0, },
      @geometry.Point::{ x: 4.0, y: 18.0, },
      @geometry.Point::{ x: -4.0, y: 18.0, },
    ],
    inners: [],
  }
  let sample = @geometry.Point::{ x: 1.0, y: 13.0, }
  assert_eq(
    @geometry.within_polygon(@geometry.Cartesian, sample, geographic),
    @geometry.within_polygon(@geometry.SphericalDegree, sample, geographic),
  )
  let across_date = @geometry.Polygon::{
    outer: [
      @geometry.Point::{ x: 178.0, y: -2.0, },
      @geometry.Point::{ x: -178.0, y: -2.0, },
      @geometry.Point::{ x: -178.0, y: 2.0, },
      @geometry.Point::{ x: 178.0, y: 2.0, },
    ],
    inners: [],
  }
  // The lower arc bends south of the latitude shared by its endpoints.
  // At longitude 179 its latitude is atan(tan(-2°) * cos(1°) / cos(2°)).
  for line in dateline_points.trim().split("\n") {
    guard line.split(" ").collect() is [longitude, latitude, expected] else {
      fail("expected longitude, latitude and classification")
    }
    let point = @geometry.Point::{
      x: @string.parse_double(longitude),
      y: @string.parse_double(latitude),
    }
    assert_eq(
      @geometry.within_polygon(@geometry.SphericalDegree, point, across_date),
      expected == "inside",
    )
  }
  let custom = TestPoint::{ longitude: 1.0, latitude: 2.0, }
  assert_true(
    @geometry.equals(custom, TestPoint::{ longitude: 1.0, latitude: 2.0, }),
  )
  assert_true(
    @geometry.equals(custom, TestPoint::{
      longitude: 1.0 + 2.220446049250313e-16,
      latitude: 2.0,
    }),
  )
  assert_false(
    @geometry.equals(custom, TestPoint::{ longitude: 1.01, latitude: 2.0, }),
  )
  assert_eq(
    @geometry.envelope([custom, TestPoint::{ longitude: -2.0, latitude: 5.0, }]),
    @geometry.Box::new(@geometry.Point::{ x: -2.0, y: 2.0, }, @geometry.Point::{
      x: 1.0,
      y: 5.0,
    }),
  )
}

///|
test "spherical concave rings and holes in either orientation" {
  let outer : @geometry.Ring[@geometry.Point] = [
    { x: 0.0, y: 0.0, },
    { x: 6.0, y: 0.0, },
    { x: 6.0, y: 3.0, },
    { x: 3.0, y: 3.0, },
    { x: 3.0, y: 7.0, },
    { x: 0.0, y: 7.0, },
  ]
  let hole : @geometry.Ring[@geometry.Point] = [
    { x: 1.0, y: 1.0, },
    { x: 2.0, y: 1.0, },
    { x: 2.0, y: 2.0, },
    { x: 1.0, y: 2.0, },
  ]
  let polygons : Array[@geometry.Polygon[@geometry.Point]] = [
    { outer, inners: [hole], },
    {
      outer: [outer[5], outer[4], outer[3], outer[2], outer[1], outer[0]],
      inners: [[hole[3], hole[2], hole[1], hole[0]]],
    },
  ]
  let queries : Array[(@geometry.Point, Bool)] = [
    ({ x: 1.0, y: 5.0, }, true),
    ({ x: 4.0, y: 4.0, }, false),
    ({ x: 1.5, y: 1.5, }, false),
    ({ x: 1.0, y: 1.5, }, false),
    ({ x: 1.0, y: 1.0, }, false),
    ({ x: 0.5, y: 1.5, }, true),
    ({ x: 2.0, y: 0.0, }, false),
    ({ x: 0.0, y: 0.0, }, false),
    ({ x: 0.0, y: -1.0, }, false),
    ({ x: 3.0, y: -1.0, }, false),
  ]
  for polygon in polygons {
    for query in queries {
      let (point, expected) = query
      assert_eq(
        @geometry.within_polygon(@geometry.SphericalDegree, point, polygon),
        expected,
      )
      assert_eq(
        @geometry.within_polygon(@geometry.Cartesian, point, polygon),
        expected,
      )
    }
  }
}

///|
test "box merge encloses both boxes" {
  let first = @geometry.Box::new({ x: 1.0, y: -4.0, }, { x: 3.0, y: 5.0, })
  let second = @geometry.Box::new({ x: -2.0, y: -1.0, }, { x: 2.0, y: 8.0, })
  assert_eq(
    first.extend_box(second),
    @geometry.Box::new({ x: -2.0, y: -4.0, }, { x: 3.0, y: 8.0, }),
  )
}

///|
test "line clipping preserves ordered fragments" {
  let bounds = @geometry.Box::new(@geometry.Point::{ x: -80.0, y: 0.0, }, @geometry.Point::{
    x: 4176.0,
    y: 100.0,
  })
  let inside = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: 0.0, y: 10.0, },
    @geometry.Point::{ x: 10.0, y: 20.0, },
  ])
  assert_eq(inside.length(), 1)
  assert_eq(inside[0].length(), 2)
  let lone_point = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: 5.0, y: 5.0, },
  ])
  assert_eq(lone_point, [[@geometry.Point::{ x: 5.0, y: 5.0, }]])
  assert_eq(
    @geometry.clip_linestring(bounds, [
      @geometry.Point::{ x: -100.0, y: 10.0, },
      @geometry.Point::{ x: -90.0, y: 10.0, },
    ]).length(),
    0,
  )
  let crossing = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: -100.0, y: 10.0, },
    @geometry.Point::{ x: 100.0, y: 10.0, },
  ])
  assert_eq(crossing[0][0], @geometry.Point::{ x: -80.0, y: 10.0, })
  assert_eq(crossing[0][1], @geometry.Point::{ x: 100.0, y: 10.0, })
  assert_eq(
    @geometry.clip_linestring(bounds, [
      { x: -104.0, y: 30.0, },
      { x: 4200.0, y: 30.0, },
    ]),
    [[{ x: -80.0, y: 30.0, }, { x: 4176.0, y: 30.0, }]],
  )
  let separate = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: 0.0, y: 10.0, },
    @geometry.Point::{ x: 5000.0, y: 10.0, },
    @geometry.Point::{ x: 100.0, y: 10.0, },
  ])
  assert_eq(separate.length(), 2)
  assert_eq(separate[0][1], @geometry.Point::{ x: 4176.0, y: 10.0, })
  assert_eq(separate[1][0], @geometry.Point::{ x: 4176.0, y: 10.0, })
  let edge = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: -80.0, y: 0.0, },
    @geometry.Point::{ x: 4176.0, y: 0.0, },
  ])
  assert_eq(edge.length(), 1)
  let tangent = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: -100.0, y: 20.0, },
    @geometry.Point::{ x: -80.0, y: 0.0, },
  ])
  assert_eq(tangent.length(), 1)
  assert_eq(tangent[0].length(), 1)
  let duplicate = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: 0.0, y: 10.0, },
    @geometry.Point::{ x: 0.0, y: 10.0, },
  ])
  assert_eq(duplicate[0].length(), 2)
  let clipped_start = @geometry.clip_linestring(bounds, [
    @geometry.Point::{ x: -100.0, y: 10.0, },
    @geometry.Point::{ x: 0.0, y: 10.0, },
  ])
  assert_eq(clipped_start[0][0], @geometry.Point::{ x: -80.0, y: 10.0, })
}

///|
test "static tree returns matching values in source order" {
  let empty : @geometry.RTree[Int32] = @geometry.RTree::build([])
  assert_eq(empty.len(), 0)
  assert_eq(
    empty.query_covering_point(@geometry.Point::{ x: 0.0, y: 0.0, }).length(),
    0,
  )
  let one = @geometry.RTree::build([
    (
      @geometry.Box::new(@geometry.Point::{ x: 0.0, y: 0.0, }, @geometry.Point::{
        x: 2.0,
        y: 2.0,
      }),
      7,
    ),
  ])
  assert_eq(one.query_covering_point(@geometry.Point::{ x: 2.0, y: 1.0, }), [7])
  let entries : Array[(@geometry.Box, Int32)] = []
  let mut seed = 7
  for i = 0; i < 180; i = i + 1 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    let x = (seed % 1000).to_double()
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    let y = (seed % 1000).to_double()
    entries.push(
      (
        @geometry.Box::new(@geometry.Point::{ x, y, }, @geometry.Point::{
          x: x + 25.0,
          y: y + 25.0,
        }),
        i,
      ),
    )
  }
  let tree = @geometry.RTree::build(entries)
  for i = 0; i < 60; i = i + 1 {
    let point = @geometry.Point::{
      x: (i * 17).to_double(),
      y: (i * 31).to_double(),
    }
    let expected : Array[Int32] = []
    for index, item in entries {
      if item.0.covers(point) {
        expected.push(index)
      }
    }
    assert_eq(tree.query_covering_point(point), expected)
  }
}
