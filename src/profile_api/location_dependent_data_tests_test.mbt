// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/location_dependent_data_tests.cpp

///|
test "unit_tests/extractor/location_dependent_data_tests.cpp::location_dependent_data_tests/polygon_tests" {
  let data = @profile_api.LocationDependentData::from_geojson(
    (
      #|{"type":"FeatureCollection","features":[
      #|{"type":"Feature","properties":{"answer":42},"geometry":{"type":"Polygon","coordinates":[[[3,0],[1,1],[0,3],[-1,1],[-3,0],[-1,-1],[0,-3],[1,-1],[3,0]],[[1,0],[0,1],[-1,0],[0,-1],[1,0]]]}},
      #|{"type":"Feature","properties":{"answer":true},"geometry":{"type":"Polygon","coordinates":[[[0,10],[3,5],[1,5],[10,0],[-1,5],[-3,5],[0,10]]]}}
      #|]}
    ),
  )
  assert_false(data.empty())
  assert_true(
    data
    .get_property_indexes(@profile_api.PointT::{ x: 0.0, y: 0.0, })
    .is_empty(),
  )
  for
    point in [
      @profile_api.PointT::{ x: 1.0, y: 1.0, },
      @profile_api.PointT::{ x: 0.0, y: 1.0, },
      @profile_api.PointT::{ x: 0.5, y: -0.5, },
      @profile_api.PointT::{ x: 0.0, y: -3.0, },
      @profile_api.PointT::{ x: -0.75, y: 0.75, },
      @profile_api.PointT::{ x: 2.0, y: 0.0, },
    ] {
    assert_eq(data.get_property_indexes(point), [0])
  }
  assert_eq(
    data.get_property_indexes(@profile_api.PointT::{ x: 1.0, y: 7.0, }),
    [1],
  )
  assert_eq(
    data.get_property_indexes(@profile_api.PointT::{ x: -2.0, y: 6.0, }),
    [1],
  )
  assert_eq(data.find_by_key([], "answer"), @profile_api.PropertyT::Empty)
  assert_eq(data.find_by_key([0], "foo"), @profile_api.PropertyT::Empty)
  assert_eq(
    data.find_by_key([0], "answer"),
    @profile_api.PropertyT::Number(42.0),
  )
  assert_eq(data.find_by_key([1], "answer"), @profile_api.PropertyT::Bool(true))
}

///|
test "unsupported geometry does not shift polygon property indexes" {
  let data = @profile_api.LocationDependentData::from_geojson(
    (
      #|{"type":"FeatureCollection","features":[
      #|{"type":"Feature","properties":{"answer":"line"},"geometry":{"type":"LineString","coordinates":[[0,0],[1,1]]}},
      #|{"type":"Feature","properties":{"answer":"polygon"},"geometry":{"type":"Polygon","coordinates":[[[0,0],[2,0],[2,2],[0,2],[0,0]]]}}
      #|]}
    ),
  )
  assert_eq(
    data.get_property_indexes(@profile_api.PointT::{ x: 1.0, y: 1.0, }),
    [0],
  )
  assert_eq(
    data.find_by_key([0], "answer"),
    @profile_api.PropertyT::String("polygon"),
  )
}

///|
test "unit_tests/extractor/location_dependent_data_tests.cpp::location_dependent_data_tests/multy_polygon_tests" {
  let data = @profile_api.LocationDependentData::from_geojson(
    (
      #|{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"answer":42},"geometry":{"type":"MultiPolygon","coordinates":[[[[1,0],[0,1],[-1,0],[0,-1],[1,0]]],[[[6,0],[5,1],[4,0],[5,-1],[6,0]]],[[[-4,0],[-5,1],[-6,0],[-5,-1],[-4,0]]]]}}]}
    ),
  )
  assert_true(
    data
    .get_property_indexes(@profile_api.PointT::{ x: 0.0, y: 2.0, })
    .is_empty(),
  )
  assert_true(
    data
    .get_property_indexes(@profile_api.PointT::{ x: 0.0, y: -3.0, })
    .is_empty(),
  )
  assert_false(
    data
    .get_property_indexes(@profile_api.PointT::{ x: 0.0, y: 0.0, })
    .is_empty(),
  )
  assert_false(
    data
    .get_property_indexes(@profile_api.PointT::{ x: 5.0, y: 0.0, })
    .is_empty(),
  )
  assert_false(
    data
    .get_property_indexes(@profile_api.PointT::{ x: -5.0, y: 0.0, })
    .is_empty(),
  )
}

///|
test "unit_tests/extractor/location_dependent_data_tests.cpp::location_dependent_data_tests/polygon_merging_tests" {
  let data = @profile_api.LocationDependentData::from_geojson(
    (
      #|{"type":"FeatureCollection","features":[
      #|{"type":"Feature","properties":{"answer":"a"},"geometry":{"type":"Polygon","coordinates":[[[3,3],[-3,3],[-3,-3],[3,-3],[3,3]]]}},
      #|{"type":"Feature","properties":{"answer":"b"},"geometry":{"type":"Polygon","coordinates":[[[7,3],[1,3],[1,-3],[7,-3],[7,3]]]}},
      #|{"type":"Feature","properties":{"answer":"c"},"geometry":{"type":"Polygon","coordinates":[[[8,3],[2,3],[2,-3],[8,-3],[8,3]]]}}
      #|]}
    ),
  )
  let cases = [
    (@profile_api.PointT::{ x: -3.0, y: 3.0, }, [0]),
    (@profile_api.PointT::{ x: -3.0, y: 1.0, }, [0]),
    (@profile_api.PointT::{ x: -3.0, y: -3.0, }, [0]),
    (@profile_api.PointT::{ x: 0.0, y: 3.0, }, [0]),
    (@profile_api.PointT::{ x: 1.0, y: 0.0, }, [0, 1]),
    (@profile_api.PointT::{ x: 2.0, y: -3.0, }, [0, 1, 2]),
    (@profile_api.PointT::{ x: 3.0, y: 0.0, }, [0, 1, 2]),
    (@profile_api.PointT::{ x: 4.0, y: 3.0, }, [1, 2]),
    (@profile_api.PointT::{ x: 6.0, y: 1.0, }, [1, 2]),
    (@profile_api.PointT::{ x: 7.0, y: 0.0, }, [1, 2]),
    (@profile_api.PointT::{ x: 8.0, y: 3.0, }, [2]),
    (@profile_api.PointT::{ x: 8.0, y: -1.0, }, [2]),
    (@profile_api.PointT::{ x: 8.0, y: -3.0, }, [2]),
  ]
  for (point, expected) in cases {
    assert_eq(data.get_property_indexes(point), expected)
  }
  for
    (indexes, expected) in [
      ([0], "a"),
      ([1], "b"),
      ([2], "c"),
      ([0, 1, 2], "a"),
      ([1, 2], "b"),
      ([2, 1, 0], "c"),
    ] {
    assert_eq(
      data.find_by_key(indexes, "answer"),
      @profile_api.PropertyT::String(expected),
    )
  }
}

///|
test "unit_tests/extractor/location_dependent_data_tests.cpp::location_dependent_data_tests/staircase_polygon" {
  let data = @profile_api.LocationDependentData::from_geojson(
    (
      #|{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"answer":"a"},"geometry":{"type":"Polygon","coordinates":[[[0,0],[3,0],[3,3],[2,3],[2,2],[1,2],[1,1],[0,1],[0,0]]]}}]}
    ),
  )
  for
    point in [
      @profile_api.PointT::{ x: 0.0, y: 0.0, },
      @profile_api.PointT::{ x: 0.0, y: 1.0, },
      @profile_api.PointT::{ x: 1.0, y: 1.0, },
      @profile_api.PointT::{ x: 1.0, y: 2.0, },
      @profile_api.PointT::{ x: 2.0, y: 2.0, },
      @profile_api.PointT::{ x: 2.0, y: 3.0, },
      @profile_api.PointT::{ x: 3.0, y: 3.0, },
      @profile_api.PointT::{ x: 3.0, y: 0.0, },
      @profile_api.PointT::{ x: 1.0, y: 0.0, },
      @profile_api.PointT::{ x: 1.0, y: -0.5, },
      @profile_api.PointT::{ x: 1.0, y: 0.5, },
      @profile_api.PointT::{ x: 1.0, y: 1.5, },
      @profile_api.PointT::{ x: 1.0, y: 2.5, },
      @profile_api.PointT::{ x: 0.5, y: 2.0, },
      @profile_api.PointT::{ x: 1.5, y: 2.0, },
      @profile_api.PointT::{ x: 2.0, y: 2.0, },
      @profile_api.PointT::{ x: 2.5, y: 2.0, },
      @profile_api.PointT::{ x: 3.0, y: 2.0, },
      @profile_api.PointT::{ x: 3.5, y: 2.0, },
    ] {
    let point_x = point.x
    let point_y = point.y
    let expected = (point_x == 1.0 && (point_y == -0.5 || point_y == 2.5)) ||
      (point_x == 0.5 && point_y == 2.0) ||
      (point_x == 3.5 && point_y == 2.0)
    assert_eq(!data.get_property_indexes(point).is_empty(), !expected)
  }
}
