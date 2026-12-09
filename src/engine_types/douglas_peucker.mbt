// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/douglas_peucker.hpp, src/engine/douglas_peucker.cpp

///|
pub const DOUGLAS_PEUCKER_THRESHOLDS_SIZE : Int32 = 19

///|
pub let douglas_peucker_thresholds : ReadOnlyArray[UInt64] = [
  49438476562500, 12359619140625, 3089903027344, 772475756836, 193118939209, 48279515076,
  12069878769, 3017414761, 754326225, 188567824, 47141956, 11785489, 2944656, 736164,
  184041, 45796, 11449, 2809, 676,
]

///|
pub fn generateThreshold(
  min_pixel : Double,
  number_of_zoomlevels : UInt32,
) -> Array[UInt64] {
  let thresholds : Array[UInt64] = []
  for zoom in 0..<number_of_zoomlevels.to_int() {
    let shift = (1U << zoom).to_double() * 256.0
    let pixel_to_deg = 180.0 / (shift / 2.0)
    let minimum_degree = (min_pixel * pixel_to_deg * @geo.COORDINATE_PRECISION).to_uint64()
    thresholds.push(minimum_degree * minimum_degree)
  }
  thresholds
}

///|
pub fn douglasPeucker(
  geometry : ArrayView[@geo.Coordinate],
  zoom_level : UInt32,
) -> Array[@geo.Coordinate] {
  let size = geometry.length()
  if size < 2 {
    return []
  }
  let threshold = douglas_peucker_thresholds[zoom_level.to_int()]
  let projected = geometry.map(fn(coord) {
    @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(coord))
  })
  let necessary : Array[Bool] = Array::make(size, false)
  necessary[0] = true
  necessary[size - 1] = true
  let pending : Array[(Int32, Int32)] = [(0, size - 1)]
  while !pending.is_empty() {
    let (first, last) = pending.pop().unwrap()
    let mut max_distance = 0UL
    let mut farthest = last
    for idx in (first + 1)..<last {
      let (_, nearest) = @geo.project_point_on_segment(
        projected[first],
        projected[last],
        projected[idx],
      )
      let point = @geo.Coordinate::from_float_coordinate(nearest)
      let query = @geo.Coordinate::from_float_coordinate(projected[idx])
      let distance = @geo.squared_euclidean_distance(point, query)
      if distance > max_distance && distance > threshold {
        farthest = idx
        max_distance = distance
      }
    }
    if max_distance > threshold {
      necessary[farthest] = true
      if first < farthest {
        pending.push((first, farthest))
      }
      if farthest < last {
        pending.push((farthest, last))
      }
    }
  }
  let simplified : Array[@geo.Coordinate] = []
  for i, keep in necessary {
    if keep {
      simplified.push(geometry[i])
    }
  }
  simplified
}
