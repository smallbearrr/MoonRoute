// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/area_visibility.hpp, src/engine/area_visibility.cpp

///|
/// A two-dimensional Cartesian point used for area visibility.
#derive(Default, Eq, Debug)
pub(all) struct Point {
  x : Double
  y : Double
}

///|
pub impl @geometry.Point2 for Point with fn x(self) {
  self.x
}

///|
pub impl @geometry.Point2 for Point with fn y(self) {
  self.y
}

///|
pub impl @geometry.Point2 for Point with fn with_xy(_self, x, y) {
  { x, y, }
}

///|
/// Projects a WGS84 coordinate into Web Mercator degrees.
pub fn project(coordinate : @geo.Coordinate) -> Point {
  {
    x: @geo.to_floating_longitude(coordinate.lon).0,
    y: @geo.lat_to_y(@geo.to_floating_latitude(coordinate.lat)),
  }
}

///|
/// A view into the shared vertex array. An area's first ring is its outer
/// boundary and the remaining rings are obstacles.
pub type Ring = ArrayView[Point]

///|
fn distance_squared_to_segment(point : Point, a : Point, b : Point) -> Double {
  let dx = b.x - a.x
  let dy = b.y - a.y
  let length_squared = dx * dx + dy * dy
  let t = if length_squared > 0.0 {
    let ratio = ((point.x - a.x) * dx + (point.y - a.y) * dy) / length_squared
    ratio.clamp(min=0.0, max=1.0)
  } else {
    0.0
  }
  let ex = point.x - (a.x + t * dx)
  let ey = point.y - (a.y + t * dy)
  ex * ex + ey * ey
}

///|
fn on_any_ring(
  point : Point,
  rings : ArrayView[Ring],
  tolerance : Double,
) -> Bool {
  let limit = tolerance * tolerance
  for ring in rings {
    let size = ring.length()
    for i, a in ring {
      if distance_squared_to_segment(point, a, ring[(i + 1) % size]) <= limit {
        return true
      }
    }
  }
  false
}

///|
/// Returns whether the open segment crosses a ring edge. Vertex touches are
/// excluded.
pub fn crosses_ring(from : Point, to : Point, ring : Ring) -> Bool {
  let size = ring.length()
  for i, a in ring {
    let b = ring[(i + 1) % size]
    // Edges incident to either endpoint cannot obstruct the segment.
    if a == from || a == to || b == from || b == to {
      continue
    }
    if @area_core.intersect(from, to, a, b, None) {
      return true
    }
  }
  false
}

///|
/// Tests containment by casting a ray in the positive x direction. Use a
/// separate boundary check when points on the ring must count as inside.
pub fn inside_ring(point : Point, ring : Ring) -> Bool {
  let size = ring.length()
  let mut inside = false
  for i, a in ring {
    let b = ring[(i + 1) % size]
    if (a.y > point.y) != (b.y > point.y) &&
      point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x {
      inside = !inside
    }
  }
  inside
}

///|
/// Returns whether the point is inside the outer ring and outside all obstacles.
pub fn inside_area(point : Point, rings : ArrayView[Ring]) -> Bool {
  if rings.is_empty() || !inside_ring(point, rings[0]) {
    return false
  }
  for i in 1..<rings.length() {
    if inside_ring(point, rings[i]) {
      return false
    }
  }
  true
}

///|
/// Returns the indices of visible vertices in the flattened ring order.
pub fn visible_vertices(point : Point, rings : ArrayView[Ring]) -> Array[Int32] {
  let visible = []
  let mut offset = 0
  for ring in rings {
    for i, vertex in ring {
      // Once crossings are ruled out, the midpoint distinguishes the interior
      // from the exterior. A midpoint on a wall also keeps the line visible.
      let midpoint = {
        x: (point.x + vertex.x) / 2.0,
        y: (point.y + vertex.y) / 2.0,
      }
      let length = @math.hypot(vertex.x - point.x, vertex.y - point.y)
      let tolerance = length * 1.0e-9 + 1.0e-12
      if !inside_area(midpoint, rings) &&
        !on_any_ring(midpoint, rings, tolerance) {
        continue
      }
      if !rings.any(other => crosses_ring(point, vertex, other)) {
        visible.push(offset + i)
      }
    }
    offset += ring.length()
  }
  visible
}
