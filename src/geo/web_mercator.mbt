// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/web_mercator.hpp

///|
pub const DEGREE_TO_RAD : Double = 0.017453292519943295769236907684886

///|
pub const RAD_TO_DEGREE : Double = 1.0 / DEGREE_TO_RAD

///|
pub const EARTH_RADIUS_WGS84 : Double = 6378137.0

///|
pub const EPSG3857_MAX_LATITUDE : Double = 85.051128779806592378

///|
pub const MAXEXTENT : Double = EARTH_RADIUS_WGS84 * @math.PI

///|
pub const MAX_LONGITUDE : Double = 180.0

///|
pub const DEGREE_TO_PX : Double = MAXEXTENT / 180.0

///|
pub const TILE_SIZE : Double = 256.0

///|
pub fn clamp_latitude(lat : FloatLatitude) -> FloatLatitude {
  if lat.0 > EPSG3857_MAX_LATITUDE {
    FloatLatitude(EPSG3857_MAX_LATITUDE)
  } else if lat.0 < -EPSG3857_MAX_LATITUDE {
    FloatLatitude(-EPSG3857_MAX_LATITUDE)
  } else {
    lat
  }
}

///|
pub fn clamp_longitude(lon : FloatLongitude) -> FloatLongitude {
  if lon.0 > MAX_LONGITUDE {
    FloatLongitude(MAX_LONGITUDE)
  } else if lon.0 < -MAX_LONGITUDE {
    FloatLongitude(-MAX_LONGITUDE)
  } else {
    lon
  }
}

///|
pub fn y_to_lat(y : Double) -> FloatLatitude {
  let clamped_y = if y > 180.0 {
    180.0
  } else if y < -180.0 {
    -180.0
  } else {
    y
  }
  FloatLatitude(
    RAD_TO_DEGREE * 2.0 * @math.atan(@math.exp(clamped_y * DEGREE_TO_RAD)) -
    90.0,
  )
}

///|
pub fn lat_to_y(latitude : FloatLatitude) -> Double {
  let clamped = clamp_latitude(latitude).0
  let f = @math.sin(DEGREE_TO_RAD * clamped)
  RAD_TO_DEGREE * 0.5 * @math.ln((1.0 + f) / (1.0 - f))
}

///|
pub fn horner(x : Double, coefficients : ArrayView[Double]) -> Double {
  let mut result = 0.0
  for i = coefficients.length() - 1; i >= 0; i = i - 1 {
    result = result * x + coefficients[i]
  }
  result
}

///|
pub fn lat_to_y_approx(latitude : FloatLatitude) -> Double {
  if latitude.0 < -70.0 || latitude.0 > 70.0 {
    return lat_to_y(latitude)
  }
  let x = latitude.0
  let numerator = horner(x, [
    0.0, 1.00000000000089108431373566, 2.34439410386997223035693483e-06, -3.21291701673364717170998957e-04,
    -6.62778508496089940141103135e-10, 3.68188055470304769936079078e-08, 6.31192702320492485752941578e-14,
    -1.77274453235716299127325443e-12, -2.24563810831776747318521450e-18, 3.13524754818073129982475171e-17,
    2.09014225025314211415458228e-23, -9.82938075991732185095509716e-23,
  ])
  let denominator = horner(x, [
    1.0, 2.34439410398970701719081061e-06, -3.72061271627251952928813333e-04, -7.81802389685429267252612620e-10,
    5.18418724186576447072888605e-08, 9.37468561198098681003717477e-14, -3.30833288607921773936702558e-12,
    -4.78446279888774903983338274e-18, 9.32999229169156878168234191e-17, 9.17695141954265959600965170e-23,
    -8.72130728982012387640166055e-22, -3.23083224835967391884404730e-28,
  ])
  numerator / denominator
}

///|
pub fn pixel_to_degree(
  shift : Double,
  x : Double,
  y : Double,
) -> (Double, Double) {
  let b = shift / 2.0
  let converted_x = (x - b) / shift * 360.0
  let g = (y - b) / -(shift * 0.5 / @math.PI) / DEGREE_TO_RAD
  (converted_x, y_to_lat(g).0)
}

///|
pub fn degree_to_pixel_longitude(lon : FloatLongitude, zoom : UInt32) -> Double {
  let shift = (1U << zoom.to_int()).to_double() * TILE_SIZE
  let b = shift / 2.0
  b * (1.0 + lon.0 / 180.0)
}

///|
pub fn degree_to_pixel_latitude(lat : FloatLatitude, zoom : UInt32) -> Double {
  let shift = (1U << zoom.to_int()).to_double() * TILE_SIZE
  let b = shift / 2.0
  b * (1.0 - lat_to_y(lat) / 180.0)
}

///|
pub fn from_wgs84(coordinate : FloatCoordinate) -> FloatCoordinate {
  FloatCoordinate::new(
    coordinate.lon,
    FloatLatitude(lat_to_y_approx(coordinate.lat)),
  )
}

///|
pub fn to_wgs84(coordinate : FloatCoordinate) -> FloatCoordinate {
  FloatCoordinate::new(coordinate.lon, y_to_lat(coordinate.lat.0))
}

///|
pub fn xyz_to_wgs84(
  x : Int32,
  y : Int32,
  z : Int32,
  mercator_buffer~ : Int32 = 0,
) -> (Double, Double, Double, Double) {
  let buffer = mercator_buffer.to_double()
  let minx = x.to_double() * TILE_SIZE - buffer
  let miny = (y.to_double() + 1.0) * TILE_SIZE + buffer
  let maxx = (x.to_double() + 1.0) * TILE_SIZE + buffer
  let maxy = y.to_double() * TILE_SIZE - buffer
  let shift = (1U << z.to_int()).to_double() * TILE_SIZE
  let (minx, miny) = pixel_to_degree(shift, minx, miny)
  let (maxx, maxy) = pixel_to_degree(shift, maxx, maxy)
  (minx, miny, maxx, maxy)
}

///|
pub fn xyz_to_mercator(
  x : Int32,
  y : Int32,
  z : Int32,
) -> (Double, Double, Double, Double) {
  let (minx, miny, maxx, maxy) = xyz_to_wgs84(x, y, z)
  (
    clamp_longitude(FloatLongitude(minx)).0 * DEGREE_TO_PX,
    lat_to_y(FloatLatitude(miny)) * DEGREE_TO_PX,
    clamp_longitude(FloatLongitude(maxx)).0 * DEGREE_TO_PX,
    lat_to_y(FloatLatitude(maxy)) * DEGREE_TO_PX,
  )
}
