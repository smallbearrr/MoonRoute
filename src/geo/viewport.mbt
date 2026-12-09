// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/viewport.hpp

///|
pub const MAX_ZOOM : UInt32 = 18

///|
pub const MIN_ZOOM : UInt32 = 1

///|
pub const VIEWPORT_WIDTH : Double = 8.0 * TILE_SIZE

///|
pub const VIEWPORT_HEIGHT : Double = 5.0 * TILE_SIZE

///|
pub const INV_LOG_2 : Double = 1.4426950408889634

///|
pub fn get_fitted_zoom(
  south_west : Coordinate,
  north_east : Coordinate,
) -> UInt32 {
  let min_x = degree_to_pixel_longitude(
    to_floating_longitude(south_west.lon),
    MAX_ZOOM,
  )
  let max_y = degree_to_pixel_latitude(
    to_floating_latitude(south_west.lat),
    MAX_ZOOM,
  )
  let max_x = degree_to_pixel_longitude(
    to_floating_longitude(north_east.lon),
    MAX_ZOOM,
  )
  let min_y = degree_to_pixel_latitude(
    to_floating_latitude(north_east.lat),
    MAX_ZOOM,
  )
  let width_ratio = (max_x - min_x) / VIEWPORT_WIDTH
  let height_ratio = (max_y - min_y) / VIEWPORT_HEIGHT
  let zoom = MAX_ZOOM.to_double() -
    max_double(@math.ln(width_ratio), @math.ln(height_ratio)) * INV_LOG_2
  if zoom <= 1.7976931348623157e308 && zoom >= -1.7976931348623157e308 {
    max_uint(MIN_ZOOM, zoom.to_int().to_uint())
  } else {
    MIN_ZOOM
  }
}

///|
fn max_double(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn max_uint(a : UInt32, b : UInt32) -> UInt32 {
  if a > b {
    a
  } else {
    b
  }
}
