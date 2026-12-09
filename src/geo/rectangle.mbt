// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/rectangle.hpp

///|
pub(all) struct RectangleInt2D {
  mut min_lon : FixedLongitude
  mut max_lon : FixedLongitude
  mut min_lat : FixedLatitude
  mut max_lat : FixedLatitude
}

///|
pub fn RectangleInt2D::new(
  min_lon : FixedLongitude,
  max_lon : FixedLongitude,
  min_lat : FixedLatitude,
  max_lat : FixedLatitude,
) -> RectangleInt2D {
  { min_lon, max_lon, min_lat, max_lat, }
}

///|
pub fn RectangleInt2D::from_floating(
  min_lon : FloatLongitude,
  max_lon : FloatLongitude,
  min_lat : FloatLatitude,
  max_lat : FloatLatitude,
) -> RectangleInt2D {
  RectangleInt2D::new(
    to_fixed_longitude(min_lon),
    to_fixed_longitude(max_lon),
    to_fixed_latitude(min_lat),
    to_fixed_latitude(max_lat),
  )
}

///|
pub fn RectangleInt2D::default() -> RectangleInt2D {
  RectangleInt2D::new(
    FixedLongitude(2147483647),
    FixedLongitude(-2147483648),
    FixedLatitude(2147483647),
    FixedLatitude(-2147483648),
  )
}

///|
pub fn RectangleInt2D::merge_bounding_boxes(
  self : RectangleInt2D,
  other : RectangleInt2D,
) -> Unit {
  self.min_lon = FixedLongitude(min_int(self.min_lon.0, other.min_lon.0))
  self.max_lon = FixedLongitude(max_int(self.max_lon.0, other.max_lon.0))
  self.min_lat = FixedLatitude(min_int(self.min_lat.0, other.min_lat.0))
  self.max_lat = FixedLatitude(max_int(self.max_lat.0, other.max_lat.0))
}

///|
pub fn RectangleInt2D::centroid(self : RectangleInt2D) -> Coordinate {
  Coordinate::new(
    FixedLongitude((self.min_lon.0 + self.max_lon.0) / 2),
    FixedLatitude((self.min_lat.0 + self.max_lat.0) / 2),
  )
}

///|
pub fn RectangleInt2D::intersects(
  self : RectangleInt2D,
  other : RectangleInt2D,
) -> Bool {
  !(self.max_lon < other.min_lon ||
  self.min_lon > other.max_lon ||
  self.max_lat < other.min_lat ||
  self.min_lat > other.max_lat)
}

///|
pub fn RectangleInt2D::contains(
  self : RectangleInt2D,
  location : Coordinate,
) -> Bool {
  location.lon >= self.min_lon &&
  location.lon <= self.max_lon &&
  location.lat >= self.min_lat &&
  location.lat <= self.max_lat
}

///|
pub fn RectangleInt2D::is_valid(self : RectangleInt2D) -> Bool {
  self.min_lon.0 != 2147483647 &&
  self.max_lon.0 != -2147483648 &&
  self.min_lat.0 != 2147483647 &&
  self.max_lat.0 != -2147483648
}

///|
pub fn RectangleInt2D::get_min_squared_dist(
  self : RectangleInt2D,
  location : Coordinate,
) -> UInt64 {
  if self.contains(location) {
    0UL
  } else {
    let nearest_lon = if location.lon < self.min_lon {
      self.min_lon
    } else if location.lon > self.max_lon {
      self.max_lon
    } else {
      location.lon
    }
    let nearest_lat = if location.lat < self.min_lat {
      self.min_lat
    } else if location.lat > self.max_lat {
      self.max_lat
    } else {
      location.lat
    }
    squared_euclidean_distance(
      location,
      Coordinate::new(nearest_lon, nearest_lat),
    )
  }
}

///|
pub fn RectangleInt2D::expand_meters(
  coordinate : Coordinate,
  meters : Double,
) -> RectangleInt2D {
  let lat_offset = meters / METERS_PER_DEGREE_LAT
  let lon_offset = meters / meters_per_lng_degree(coordinate.lat)
  let fixed_lon = to_fixed_longitude(FloatLongitude(lon_offset)).0
  let fixed_lat = to_fixed_latitude(FloatLatitude(lat_offset)).0
  RectangleInt2D::new(
    FixedLongitude(coordinate.lon.0 - fixed_lon),
    FixedLongitude(coordinate.lon.0 + fixed_lon),
    FixedLatitude(coordinate.lat.0 - fixed_lat),
    FixedLatitude(coordinate.lat.0 + fixed_lat),
  )
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}
