// MoonRoute infrastructure, no OSRM source.

///|
fn absolute(value : Double) -> Double {
  if value < 0.0 {
    -value
  } else {
    value
  }
}

///|
fn minimum(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn maximum(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
pub fn[P : Point2] equals(first : P, second : P) -> Bool {
  let x1 = first.x()
  let y1 = first.y()
  let x2 = second.x()
  let y2 = second.y()
  if x1 == x2 && y1 == y2 {
    true
  } else {
    let scale_x = maximum(1.0, maximum(absolute(x1), absolute(x2)))
    let scale_y = maximum(1.0, maximum(absolute(y1), absolute(y2)))
    absolute(x1 - x2) <= 2.220446049250313e-16 * scale_x &&
    absolute(y1 - y2) <= 2.220446049250313e-16 * scale_y
  }
}

///|
pub fn[P : Point2] comparable_distance(
  system : CoordSys,
  first : P,
  second : P,
) -> Double {
  match system {
    Cartesian => {
      let dx = first.x() - second.x()
      let dy = first.y() - second.y()
      dx * dx + dy * dy
    }
    SphericalDegree => {
      let radians = 0.017453292519943295
      let lat1 = first.y() * radians
      let lat2 = second.y() * radians
      let dlat = (second.y() - first.y()) * radians
      let dlon = (second.x() - first.x()) * radians
      let sin_lat = @math.sin(dlat / 2.0)
      let sin_lon = @math.sin(dlon / 2.0)
      let value = sin_lat * sin_lat +
        @math.cos(lat1) * @math.cos(lat2) * sin_lon * sin_lon
      minimum(1.0, maximum(0.0, value))
    }
  }
}

///|
pub fn[P : Point2] distance(system : CoordSys, first : P, second : P) -> Double {
  match system {
    Cartesian => comparable_distance(Cartesian, first, second).sqrt()
    SphericalDegree =>
      2.0 *
      @math.asin(comparable_distance(SphericalDegree, first, second).sqrt())
  }
}

///|
pub fn mercator_forward(lon_degree : Double, lat_degree : Double) -> Point {
  let radians = 0.017453292519943295
  let longitude = lon_degree * radians
  let latitude = lat_degree * radians
  let radius = 6378137.0
  let y = if lat_degree == 0.0 {
    0.0
  } else {
    radius * @math.ln(@math.tan(0.7853981633974483 + latitude / 2.0))
  }
  Point::{ x: radius * longitude, y, }
}

///|
fn orient(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  px : Double,
  py : Double,
) -> Double {
  (bx - ax) * (py - ay) - (by - ay) * (px - ax)
}

///|
fn point_on_segment(
  px : Double,
  py : Double,
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
) -> Bool {
  orient(ax, ay, bx, by, px, py) == 0.0 &&
  px >= minimum(ax, bx) &&
  px <= maximum(ax, bx) &&
  py >= minimum(ay, by) &&
  py <= maximum(ay, by)
}

///|
fn[P : Point2] cartesian_ring_contains(point : P, ring : Array[P]) -> Bool {
  let count = ring.length()
  let mut winding = 0
  if count < 3 {
    return false
  }
  for i = 0; i < count; i = i + 1 {
    let a = ring[i]
    let b = ring[(i + 1) % count]
    let ax = a.x()
    let ay = a.y()
    let bx = b.x()
    let by = b.y()
    if point_on_segment(point.x(), point.y(), ax, ay, bx, by) {
      return false
    }
    if ay <= point.y() {
      if by > point.y() && orient(ax, ay, bx, by, point.x(), point.y()) > 0.0 {
        winding = winding + 1
      }
    } else if by <= point.y() &&
      orient(ax, ay, bx, by, point.x(), point.y()) < 0.0 {
      winding = winding - 1
    }
  }
  winding != 0
}

///|
fn[P : Point2] cartesian_ring_on_boundary(point : P, ring : Array[P]) -> Bool {
  let count = ring.length()
  for i = 0; i < count; i = i + 1 {
    let a = ring[i]
    let b = ring[(i + 1) % count]
    if point_on_segment(point.x(), point.y(), a.x(), a.y(), b.x(), b.y()) {
      return true
    }
  }
  false
}

///|
priv struct Vec3 {
  x : Double
  y : Double
  z : Double
}

///|
fn sphere_vector(lon : Double, lat : Double) -> Vec3 {
  let radians = 0.017453292519943295
  let longitude = lon * radians
  let latitude = lat * radians
  let cos_latitude = @math.cos(latitude)
  Vec3::{
    x: cos_latitude * @math.cos(longitude),
    y: cos_latitude * @math.sin(longitude),
    z: @math.sin(latitude),
  }
}

///|
fn sphere_dot(a : Vec3, b : Vec3) -> Double {
  a.x * b.x + a.y * b.y + a.z * b.z
}

///|
fn sphere_cross(a : Vec3, b : Vec3) -> Vec3 {
  Vec3::{
    x: a.y * b.z - a.z * b.y,
    y: a.z * b.x - a.x * b.z,
    z: a.x * b.y - a.y * b.x,
  }
}

///|
fn normalize_longitude_delta(delta : Double) -> Double {
  let mut normalized = delta
  while normalized > 180.0 {
    normalized = normalized - 360.0
  }
  while normalized < -180.0 {
    normalized = normalized + 360.0
  }
  normalized
}

///|
fn sphere_angle(a : Vec3, b : Vec3, cross : Vec3) -> Double {
  @math.atan2(sphere_dot(cross, cross).sqrt(), sphere_dot(a, b))
}

///|
priv enum SphereRingLocation {
  Outside
  Boundary
  Inside
}

///|
fn[P : Point2] locate_in_sphere_ring(
  point : P,
  ring : Array[P],
) -> SphereRingLocation {
  let count = ring.length()
  let longitude = point.x()
  let latitude = point.y()
  let p = sphere_vector(0.0, latitude)
  let mut winding = 0
  for i = 0; i < count; i = i + 1 {
    let first = ring[i]
    let second = ring[(i + 1) % count]
    let point_delta = normalize_longitude_delta(longitude - first.x())
    if latitude == first.y() &&
      (point_delta == 0.0 || absolute(latitude) == 90.0) {
      return Boundary
    }
    let edge_delta = normalize_longitude_delta(second.x() - first.x())
    let a = sphere_vector(-point_delta, first.y())
    let b = sphere_vector(edge_delta - point_delta, second.y())
    let normal = sphere_cross(a, b)
    let side = sphere_dot(normal, p)
    // Check the great-circle plane and the minor arc. The arc check excludes
    // points on the continuation of an edge, including the opposite meridian.
    if absolute(side) <= 1.0e-14 * sphere_dot(normal, normal).sqrt() {
      let ap = sphere_angle(a, p, sphere_cross(a, p))
      let pb = sphere_angle(p, b, sphere_cross(p, b))
      if absolute(ap + pb - sphere_angle(a, b, normal)) <= 1.0e-14 {
        return Boundary
      }
    }
    // Count each crossing at the lower longitude endpoint only, regardless
    // of direction, so two edges touching the ray at an extremum cancel.
    if edge_delta > 0.0 &&
      point_delta >= 0.0 &&
      point_delta < edge_delta &&
      side < 0.0 {
      winding = winding + 1
    } else if edge_delta < 0.0 &&
      point_delta >= edge_delta &&
      point_delta < 0.0 &&
      side > 0.0 {
      winding = winding - 1
    }
  }
  if count >= 3 && winding != 0 {
    Inside
  } else {
    Outside
  }
}

///|
pub fn[P : Point2] within_polygon(
  system : CoordSys,
  point : P,
  polygon : Polygon[P],
) -> Bool {
  let inside_outer = match system {
    Cartesian => cartesian_ring_contains(point, polygon.outer)
    SphericalDegree => locate_in_sphere_ring(point, polygon.outer) is Inside
  }
  if !inside_outer {
    return false
  }
  for ring in polygon.inners {
    let in_or_on_hole = match system {
      Cartesian =>
        cartesian_ring_on_boundary(point, ring) ||
        cartesian_ring_contains(point, ring)
      SphericalDegree => !(locate_in_sphere_ring(point, ring) is Outside)
    }
    if in_or_on_hole {
      return false
    }
  }
  true
}

///|
fn clip_segment(box : Box, first : Point, second : Point) -> (Point, Point)? {
  let dx = second.x - first.x
  let dy = second.y - first.y
  let mut low = 0.0
  let mut high = 1.0
  let mut accepted = true
  let p = [-dx, dx, -dy, dy]
  let q = [
    first.x - box.min_corner.x,
    box.max_corner.x - first.x,
    first.y - box.min_corner.y,
    box.max_corner.y - first.y,
  ]
  for i = 0; i < 4; i = i + 1 {
    if p[i] == 0.0 {
      if q[i] < 0.0 {
        accepted = false
      }
    } else {
      let ratio = q[i] / p[i]
      if p[i] < 0.0 {
        if ratio > high {
          accepted = false
        }
        if ratio > low {
          low = ratio
        }
      } else {
        if ratio < low {
          accepted = false
        }
        if ratio < high {
          high = ratio
        }
      }
    }
  }
  if !accepted {
    None
  } else {
    let start = if low == 0.0 {
      first
    } else {
      Point::{ x: first.x + low * dx, y: first.y + low * dy, }
    }
    let end = if high == 1.0 {
      second
    } else {
      Point::{ x: first.x + high * dx, y: first.y + high * dy, }
    }
    Some((start, end))
  }
}

///|
pub fn clip_linestring(box : Box, line : Linestring) -> Array[Linestring] {
  let output : Array[Linestring] = []
  let current : Array[Point] = []
  if line.length() == 0 {
    return output
  }
  if line.length() == 1 {
    if box.covers(line[0]) {
      output.push([line[0]])
    }
    return output
  }
  for i = 0; i + 1 < line.length(); i = i + 1 {
    match clip_segment(box, line[i], line[i + 1]) {
      None =>
        if current.length() > 0 {
          output.push(current.copy())
          current.clear()
        }
      Some((start, end)) =>
        if current.length() == 0 {
          current.push(start)
          if start != end || line[i] == line[i + 1] {
            current.push(end)
          }
        } else if current[current.length() - 1] == start && box.covers(line[i]) {
          if start != end || line[i] == line[i + 1] {
            current.push(end)
          }
        } else {
          output.push(current.copy())
          current.clear()
          current.push(start)
          if start != end || line[i] == line[i + 1] {
            current.push(end)
          }
        }
    }
  }
  if current.length() > 0 {
    output.push(current)
  }
  output
}
