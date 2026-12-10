// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/area_clearance.hpp, src/engine/area_clearance.cpp

///|
/// Distance to the nearest ring segment, with the location and direction
/// needed to move away from it. Distances are in projected units.
#derive(Default, Debug)
pub(all) struct Clearance {
  distance : Double
  nearest : Point
  gradient : Point
  ring : Int32
  segment : Int32
}

///|
fn nearest_on_segment(point : Point, a : Point, b : Point) -> (Double, Point) {
  let dx = b.x - a.x
  let dy = b.y - a.y
  let length_squared = dx * dx + dy * dy
  let t = if length_squared > 0.0 {
    let ratio = ((point.x - a.x) * dx + (point.y - a.y) * dy) / length_squared
    ratio.clamp(min=0.0, max=1.0)
  } else {
    0.0
  }
  let nearest = { x: a.x + t * dx, y: a.y + t * dy, }
  let ex = point.x - nearest.x
  let ey = point.y - nearest.y
  (ex * ex + ey * ey, nearest)
}

///|
/// Measures unsigned clearance against all rings, including the outer
/// boundary. Ties go to the first segment in ring order.
pub fn clearance(point : Point, rings : ArrayView[Ring]) -> Clearance {
  let mut best_squared = @double.infinity
  let mut nearest : Point = { x: 0.0, y: 0.0, }
  let mut best_ring = 0
  let mut best_segment = 0
  for r, ring in rings {
    let size = ring.length()
    if size < 2 {
      continue
    }
    for i, a in ring {
      let (distance_squared, at) = nearest_on_segment(
        point,
        a,
        ring[(i + 1) % size],
      )
      if distance_squared < best_squared {
        best_squared = distance_squared
        nearest = at
        best_ring = r
        best_segment = i
      }
    }
  }
  if !best_squared.is_finite() {
    return {
      distance: 0.0,
      nearest: { x: 0.0, y: 0.0, },
      gradient: { x: 0.0, y: 0.0, },
      ring: 0,
      segment: 0,
    }
  }
  let distance = best_squared.sqrt()
  let gradient = if distance > 0.0 {
    {
      x: (point.x - nearest.x) / distance,
      y: (point.y - nearest.y) / distance,
    }
  } else {
    { x: 0.0, y: 0.0, }
  }
  { distance, nearest, gradient, ring: best_ring, segment: best_segment, }
}

///|
/// Returns the local ground length of one projected unit in Web Mercator.
pub fn metres_per_projected_unit(latitude_degrees : Double) -> Double {
  let metres_per_degree = @geo.EARTH_RADIUS * @geo.DEGREE_TO_RAD
  let latitude = latitude_degrees.clamp(min=-89.9, max=89.9)
  metres_per_degree * @math.cos(latitude * @geo.DEGREE_TO_RAD)
}
