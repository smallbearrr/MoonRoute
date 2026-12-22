// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/coordinate_calculation.hpp, src/util/coordinate_calculation.cpp

///|
pub const EARTH_RADIUS : Double = 6371008.771415

///|
pub const METERS_PER_DEGREE_LAT : Double = 110567.0

///|
pub fn deg_to_rad(degree : Double) -> Double {
  degree * (@math.PI / 180.0)
}

///|
pub fn rad_to_deg(radian : Double) -> Double {
  radian * (180.0 / @math.PI)
}

///|
pub fn meters_per_lng_degree(latitude : FixedLatitude) -> Double {
  @math.cos(deg_to_rad(to_floating_latitude(latitude).0)) *
  METERS_PER_DEGREE_LAT
}

///|
pub fn squared_euclidean_distance(lhs : Coordinate, rhs : Coordinate) -> UInt64 {
  let dx = lhs.lon.0.to_int64() - rhs.lon.0.to_int64()
  let dy = lhs.lat.0.to_int64() - rhs.lat.0.to_int64()
  (dx * dx).to_uint64() + (dy * dy).to_uint64()
}

///|
const CHEAP_RULER_COUNT : Int32 = 1800

///|
let cheap_ruler_step : Int32 = 90 *
  COORDINATE_PRECISION.to_int() /
  CHEAP_RULER_COUNT

///|
let cheap_rulers : FixedArray[CheapRuler] = FixedArray::makei(
  CHEAP_RULER_COUNT,
  bin => {
    CheapRuler::new(
      cheap_ruler_step.to_double() *
      (bin.to_double() + 0.5) /
      COORDINATE_PRECISION,
    )
  },
)

///|
fn cheap_ruler_for_latitudes(
  first : FixedLatitude,
  second : FixedLatitude,
) -> CheapRuler {
  let latitude = (first.0 + second.0) / 2
  // Subtracting one keeps the upper boundary of each bucket in that bucket.
  let bin = (latitude.abs() - 1) / cheap_ruler_step
  cheap_rulers[bin]
}

///|
pub fn great_circle_distance(first : Coordinate, second : Coordinate) -> Double {
  let ruler = cheap_ruler_for_latitudes(first.lat, second.lat)
  ruler.distance_xy(
    to_floating_longitude(first.lon).0,
    to_floating_latitude(first.lat).0,
    to_floating_longitude(second.lon).0,
    to_floating_latitude(second.lat).0,
  )
}

///|
fn point_distance_bits(ruler : CheapRuler, a : Point, b : Point) -> UInt64 {
  ruler.distance(a, b).reinterpret_as_uint64()
}

///|
fn scalar_distance_bits(ruler : CheapRuler, a : Point, b : Point) -> UInt64 {
  ruler.distance_xy(a.x, a.y, b.x, b.y).reinterpret_as_uint64()
}

///|
test "scalar distance preserves point bit patterns for zero and non-finite inputs" {
  let ruler = CheapRuler::new(0.0)
  let same = Point::new(0.0, 0.0)
  assert_eq(point_distance_bits(ruler, same, same), 0UL)
  assert_eq(
    scalar_distance_bits(ruler, same, same),
    point_distance_bits(ruler, same, same),
  )
  let cases : Array[(Double, Double, Double, Double)] = [
    (@double.not_a_number, 0.0, 1.0, 0.0),
    (0.0, @double.not_a_number, 1.0, 0.0),
    (@double.infinity, 0.0, 0.0, 0.0),
    (0.0, 0.0, @double.neg_infinity, 0.0),
  ]
  for (ax, ay, bx, by) in cases {
    let a = Point::new(ax, ay)
    let b = Point::new(bx, by)
    assert_eq(
      scalar_distance_bits(ruler, a, b),
      point_distance_bits(ruler, a, b),
    )
  }
}

///|
pub fn project_point_on_segment(
  source : FloatCoordinate,
  target : FloatCoordinate,
  coordinate : FloatCoordinate,
) -> (Double, FloatCoordinate) {
  let dx = target.lon.0 - source.lon.0
  let dy = target.lat.0 - source.lat.0
  let rx = coordinate.lon.0 - source.lon.0
  let ry = coordinate.lat.0 - source.lat.0
  let unnormed_ratio = dx * rx + dy * ry
  let squared_length = dx * dx + dy * dy
  if squared_length < 2.220446049250313e-16 {
    (0.0, source)
  } else {
    let ratio = unnormed_ratio / squared_length
    let clamped = if ratio > 1.0 {
      1.0
    } else if ratio < 0.0 {
      0.0
    } else {
      ratio
    }
    (
      clamped,
      FloatCoordinate::new(
        FloatLongitude((1.0 - clamped) * source.lon.0 + target.lon.0 * clamped),
        FloatLatitude((1.0 - clamped) * source.lat.0 + target.lat.0 * clamped),
      ),
    )
  }
}

///|
pub fn find_closest_distance_to_segment(
  coordinate : Coordinate,
  segment_begin : Coordinate,
  segment_end : Coordinate,
) -> Double {
  let (ratio, point) = project_point_on_segment(
    FloatCoordinate::from_coordinate(segment_begin),
    FloatCoordinate::from_coordinate(segment_end),
    FloatCoordinate::from_coordinate(coordinate),
  )
  ignore(ratio)
  great_circle_distance(coordinate, Coordinate::from_float_coordinate(point))
}

///|
pub fn perpendicular_distance_with_nearest(
  segment_source : Coordinate,
  segment_target : Coordinate,
  query_location : Coordinate,
) -> (Double, Coordinate, Double) {
  let (ratio, projected) = project_point_on_segment(
    from_wgs84(FloatCoordinate::from_coordinate(segment_source)),
    from_wgs84(FloatCoordinate::from_coordinate(segment_target)),
    from_wgs84(FloatCoordinate::from_coordinate(query_location)),
  )
  let nearest = Coordinate::from_float_coordinate(to_wgs84(projected))
  (great_circle_distance(query_location, nearest), nearest, ratio)
}

///|
pub fn perpendicular_distance(
  segment_source : Coordinate,
  segment_target : Coordinate,
  query_location : Coordinate,
) -> Double {
  let (distance, _, _) = perpendicular_distance_with_nearest(
    segment_source, segment_target, query_location,
  )
  distance
}

///|
pub fn centroid(lhs : Coordinate, rhs : Coordinate) -> Coordinate {
  Coordinate::new(
    FixedLongitude((lhs.lon.0 + rhs.lon.0) / 2),
    FixedLatitude((lhs.lat.0 + rhs.lat.0) / 2),
  )
}

///|
pub fn bearing(first : Coordinate, second : Coordinate) -> Double {
  let first_lon = to_floating_longitude(first.lon).0
  let first_lat = to_floating_latitude(first.lat).0
  let second_lon = to_floating_longitude(second.lon).0
  let second_lat = to_floating_latitude(second.lat).0
  let result = cheap_ruler_for_latitudes(first.lat, second.lat).bearing(
    Point::new(first_lon, first_lat),
    Point::new(second_lon, second_lat),
  )
  if result < 0.0 {
    result + 360.0
  } else {
    result
  }
}

///|
pub fn compute_angle(
  first : Coordinate,
  second : Coordinate,
  third : Coordinate,
) -> Double {
  if first == second || second == third {
    return 180.0
  }
  let v1x = to_floating_longitude(FixedLongitude(first.lon.0 - second.lon.0)).0
  let v1y = lat_to_y(to_floating_latitude(first.lat)) -
    lat_to_y(to_floating_latitude(second.lat))
  let v2x = to_floating_longitude(FixedLongitude(third.lon.0 - second.lon.0)).0
  let v2y = lat_to_y(to_floating_latitude(third.lat)) -
    lat_to_y(to_floating_latitude(second.lat))
  let mut angle = (@math.atan2(v2y, v2x) - @math.atan2(v1y, v1x)) *
    180.0 /
    @math.PI
  while angle < 0.0 {
    angle += 360.0
  }
  angle
}

///|
pub fn circle_center(
  first : Coordinate,
  second : Coordinate,
  third : Coordinate,
) -> Coordinate? {
  if first == second || second == third || first == third {
    return None
  }
  let c2c1_lat = to_floating_latitude(FixedLatitude(second.lat.0 - first.lat.0)).0
  let c2c1_lon = to_floating_longitude(
      FixedLongitude(second.lon.0 - first.lon.0),
    ).0
  let c3c2_lat = to_floating_latitude(FixedLatitude(third.lat.0 - second.lat.0)).0
  let c3c2_lon = to_floating_longitude(
      FixedLongitude(third.lon.0 - second.lon.0),
    ).0
  let epsilon = 2.220446049250313e-16
  let abs_c2c1_lon = if c2c1_lon < 0.0 { -c2c1_lon } else { c2c1_lon }
  let abs_c3c2_lon = if c3c2_lon < 0.0 { -c3c2_lon } else { c3c2_lon }
  let abs_c2c1_lat = if c2c1_lat < 0.0 { -c2c1_lat } else { c2c1_lat }
  let abs_c3c2_lat = if c3c2_lat < 0.0 { -c3c2_lat } else { c3c2_lat }
  if (abs_c2c1_lon < epsilon && abs_c3c2_lon < epsilon) ||
    (abs_c2c1_lat < epsilon && abs_c3c2_lat < epsilon) {
    None
  } else if abs_c2c1_lon < epsilon {
    circle_center(first, third, second)
  } else if abs_c3c2_lon < epsilon {
    circle_center(second, first, third)
  } else {
    let c2c1_slope = c2c1_lat / c2c1_lon
    let c3c2_slope = c3c2_lat / c3c2_lon
    let abs_c2c1_slope = if c2c1_slope < 0.0 { -c2c1_slope } else { c2c1_slope }
    if abs_c2c1_slope < epsilon {
      circle_center(third, second, first)
    } else {
      let slope_difference = c2c1_slope - c3c2_slope
      let abs_slope_difference = if slope_difference < 0.0 {
        -slope_difference
      } else {
        slope_difference
      }
      if abs_slope_difference < epsilon {
        None
      } else {
        let c1_y = to_floating_latitude(first.lat).0
        let c1_x = to_floating_longitude(first.lon).0
        let c2_y = to_floating_latitude(second.lat).0
        let c2_x = to_floating_longitude(second.lon).0
        let c3_y = to_floating_latitude(third.lat).0
        let c3_x = to_floating_longitude(third.lon).0
        let lon = (
            c2c1_slope * c3c2_slope * (c1_y - c3_y) +
            c3c2_slope * (c1_x + c2_x) -
            c2c1_slope * (c2_x + c3_x)
          ) /
          (2.0 * (c3c2_slope - c2c1_slope))
        let lat = (0.5 * (c1_x + c2_x) - lon) / c2c1_slope + 0.5 * (c1_y + c2_y)
        if lon < -180.0 || lon > 180.0 || lat < -90.0 || lat > 90.0 {
          None
        } else {
          Some(
            Coordinate::from_floating(FloatLongitude(lon), FloatLatitude(lat)),
          )
        }
      }
    }
  }
}

///|
pub fn circle_radius(
  first : Coordinate,
  second : Coordinate,
  third : Coordinate,
) -> Double {
  match circle_center(first, second, third) {
    Some(center) => great_circle_distance(first, center)
    None => @double.infinity
  }
}

///|
pub fn interpolate_linear(
  factor : Double,
  from : Coordinate,
  to : Coordinate,
) -> Coordinate {
  Coordinate::new(
    FixedLongitude(
      (from.lon.0.to_double() + factor * (to.lon.0 - from.lon.0).to_double()).to_int(),
    ),
    FixedLatitude(
      (from.lat.0.to_double() + factor * (to.lat.0 - from.lat.0).to_double()).to_int(),
    ),
  )
}

///|
pub fn signed_area(
  first : Coordinate,
  second : Coordinate,
  third : Coordinate,
) -> Double {
  let lat1 = to_floating_latitude(first.lat).0
  let lon1 = to_floating_longitude(first.lon).0
  let lat2 = to_floating_latitude(second.lat).0
  let lon2 = to_floating_longitude(second.lon).0
  let lat3 = to_floating_latitude(third.lat).0
  let lon3 = to_floating_longitude(third.lon).0
  0.5 *
  (
    -lon2 * lat1 +
    lon3 * lat1 +
    lon1 * lat2 -
    lon3 * lat2 -
    lon1 * lat3 +
    lon2 * lat3
  )
}

///|
pub fn is_ccw(
  first : Coordinate,
  second : Coordinate,
  third : Coordinate,
) -> Bool {
  signed_area(first, second, third) > 0.0
}

///|
pub fn rotate_ccw_around_zero(
  coordinate : Coordinate,
  angle : Double,
) -> Coordinate {
  let c = @math.cos(angle)
  let s = @math.sin(angle)
  let lon = to_floating_longitude(coordinate.lon).0
  let lat = to_floating_latitude(coordinate.lat).0
  Coordinate::from_floating(
    FloatLongitude(c * lon - s * lat),
    FloatLatitude(s * lon + c * lat),
  )
}

///|
pub fn difference(lhs : Coordinate, rhs : Coordinate) -> Coordinate {
  Coordinate::new(
    FixedLongitude(lhs.lon.0 - rhs.lon.0),
    FixedLatitude(lhs.lat.0 - rhs.lat.0),
  )
}

///|
pub fn get_length(
  coordinates : ArrayView[Coordinate],
  operation : (Coordinate, Coordinate) -> Double,
) -> Double {
  let mut total = 0.0
  for i in 1..<coordinates.length() {
    total += operation(coordinates[i - 1], coordinates[i])
  }
  total
}

///|
pub fn find_closest_distance_to_coordinates(
  coordinate : Coordinate,
  coordinates : ArrayView[Coordinate],
) -> Double {
  let mut nearest = 1.7976931348623157e308
  for i in 1..<coordinates.length() {
    let distance = find_closest_distance_to_segment(
      coordinate,
      coordinates[i - 1],
      coordinates[i],
    )
    if distance < nearest {
      nearest = distance
    }
  }
  nearest
}

///|
pub fn find_closest_distance_between_lines(
  lhs : ArrayView[Coordinate],
  rhs : ArrayView[Coordinate],
) -> Double {
  let mut nearest = @double.infinity
  for coordinate in lhs {
    let distance = find_closest_distance_to_coordinates(coordinate, rhs)
    if distance < nearest {
      nearest = distance
    }
  }
  nearest
}

///|
pub fn are_parallel(
  lhs : ArrayView[Coordinate],
  rhs : ArrayView[Coordinate],
) -> Bool {
  let (lhs_start, lhs_end) = least_square_regression(lhs)
  let (rhs_start, rhs_end) = least_square_regression(rhs)
  let left = difference(lhs_start, lhs_end)
  let right = difference(rhs_start, rhs_end)
  let normalized = bearing(
    Coordinate::new(FixedLongitude(0), FixedLatitude(0)),
    left,
  )
  let rotated = rotate_ccw_around_zero(right, deg_to_rad(normalized - 90.0))
  let dy = rotated.lat.0.to_double()
  let dx = rotated.lon.0.to_double()
  if dx == 0.0 {
    false
  } else {
    let slope = dy / dx
    (if slope < 0.0 { -slope } else { slope }) < 0.20
  }
}

///|
pub fn least_square_regression(
  coordinates : ArrayView[Coordinate],
) -> (Coordinate, Coordinate) {
  let count = coordinates.length().to_double()
  let mut min_lon = to_floating_longitude(coordinates[0].lon).0
  let mut max_lon = min_lon
  let mut min_lat = to_floating_latitude(coordinates[0].lat).0
  let mut max_lat = min_lat
  let mut sum_lon = 0.0
  let mut sum_lat = 0.0
  for coordinate in coordinates {
    let lon = to_floating_longitude(coordinate.lon).0
    let lat = to_floating_latitude(coordinate.lat).0
    min_lon = if lon < min_lon { lon } else { min_lon }
    max_lon = if lon > max_lon { lon } else { max_lon }
    min_lat = if lat < min_lat { lat } else { min_lat }
    max_lat = if lat > max_lat { lat } else { max_lat }
    sum_lon += lon
    sum_lat += lat
  }
  if max_lat - min_lat > 2.0 * (max_lon - min_lon) {
    let rotated = coordinates.map(fn(c) {
      rotate_ccw_around_zero(c, deg_to_rad(-90.0))
    })
    let (a, b) = least_square_regression(rotated[:])
    return (
      rotate_ccw_around_zero(a, deg_to_rad(90.0)),
      rotate_ccw_around_zero(b, deg_to_rad(90.0)),
    )
  }
  let mean_lon = sum_lon / count
  let mean_lat = sum_lat / count
  let mut var_lon = 0.0
  let mut var_lat = 0.0
  let mut covariance = 0.0
  for coordinate in coordinates {
    let dx = to_floating_longitude(coordinate.lon).0 - mean_lon
    let dy = to_floating_latitude(coordinate.lat).0 - mean_lat
    var_lon += dx * dx
    var_lat += dy * dy
    covariance += dx * dy
  }
  let sigma_lon = (var_lon / (count - 1.0)).sqrt()
  let sigma_lat = (var_lat / (count - 1.0)).sqrt()
  if sigma_lon < 2.220446049250313e-16 || sigma_lat < 2.220446049250313e-16 {
    return (coordinates[0], coordinates[coordinates.length() - 1])
  }
  let slope = covariance /
    (count - 1.0) *
    sigma_lat /
    sigma_lon /
    (sigma_lon * sigma_lat)
  let intercept = mean_lat - slope * mean_lon
  let offset = 0.00001
  (
    Coordinate::from_floating(
      FloatLongitude(min_lon - offset),
      FloatLatitude(intercept + slope * (min_lon - offset)),
    ),
    Coordinate::from_floating(
      FloatLongitude(max_lon + offset),
      FloatLatitude(intercept + slope * (max_lon + offset)),
    ),
  )
}

///|
pub fn compute_area(polygon : ArrayView[Coordinate]) -> Double {
  if polygon.is_empty() {
    return 0.0
  }
  let mut ref_lat = polygon[0].lat
  for coordinate in polygon {
    if coordinate.lat.0 < ref_lat.0 {
      ref_lat = coordinate.lat
    }
  }
  let mut previous_base = Coordinate::new(polygon[0].lon, ref_lat)
  let mut previous_y = great_circle_distance(previous_base, polygon[0])
  let mut area = 0.0
  for coordinate in polygon[1:] {
    let current_base = Coordinate::new(coordinate.lon, ref_lat)
    let current_y = great_circle_distance(current_base, coordinate)
    let chunk = great_circle_distance(previous_base, current_base) *
      (previous_y + current_y)
    area += if current_base.lon.0 >= previous_base.lon.0 {
      chunk
    } else {
      -chunk
    }
    previous_base = current_base
    previous_y = current_y
  }
  area / 2.0
}
