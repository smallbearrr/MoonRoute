// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/util.hpp

///|
pub fn[P : @geometry.Point2] area2(a : P, b : P, c : P) -> Double {
  (b.x() - a.x()) * (c.y() - a.y()) - (c.x() - a.x()) * (b.y() - a.y())
}

///|
pub fn[P : @geometry.Point2] left(a : P, b : P, c : P) -> Bool {
  area2(a, b, c) > 0.0
}

///|
pub fn[P : @geometry.Point2] leftOrOn(a : P, b : P, c : P) -> Bool {
  area2(a, b, c) >= 0.0
}

///|
pub fn[P : @geometry.Point2] right(a : P, b : P, c : P) -> Bool {
  area2(a, b, c) < 0.0
}

///|
pub fn[P : @geometry.Point2] rightOrOn(a : P, b : P, c : P) -> Bool {
  area2(a, b, c) <= 0.0
}

///|
fn absolute(value : Double) -> Double {
  if value < 0.0 {
    -value
  } else {
    value
  }
}

///|
pub fn[P : @geometry.Point2] collinear(a : P, b : P, c : P) -> Bool {
  let value = area2(a, b, c)
  if value == 0.0 {
    return true
  }
  let dx1 = b.x() - a.x()
  let dy1 = b.y() - a.y()
  let dx2 = c.x() - a.x()
  let dy2 = c.y() - a.y()
  let edge1 = absolute(dx1) + absolute(dy1)
  let edge2 = absolute(dx2) + absolute(dy2)
  let scale = edge1 * edge2
  let scaled_epsilon = scale * 0.000000001
  let epsilon = if scaled_epsilon > 0.000000000000001 {
    scaled_epsilon
  } else {
    0.000000000000001
  }
  absolute(value) <= epsilon
}

///|
pub fn[P : @geometry.Point2] intersect(
  a : P,
  b : P,
  c : P,
  d : P,
  output : Ref[P]?,
  ray_segment~ : Bool = false,
  compare~ : (Double, Double) -> Bool = fn(left, right) { left <= right },
) -> Bool {
  let ydc = d.y() - c.y()
  let ycd = c.y() - d.y()
  let yba = b.y() - a.y()
  let yab = a.y() - b.y()
  let denom = a.x() * ydc + b.x() * ycd + d.x() * yba + c.x() * yab
  if denom == 0.0 {
    return false
  }
  let num = a.x() * ydc + c.x() * (a.y() - d.y()) + d.x() * (c.y() - a.y())
  let mut s = num / denom
  if side(c, d, a) == 0.0 {
    s = 0.0
  }
  if side(c, d, b) == 0.0 {
    s = 1.0
  }
  if compare(s, 0.0) {
    return false
  }
  if !ray_segment && compare(1.0, s) {
    return false
  }
  let num_t = -(a.x() * (c.y() - b.y()) +
    b.x() * (a.y() - c.y()) +
    c.x() * (b.y() - a.y()))
  let mut t = num_t / denom
  if side(a, b, c) == 0.0 {
    t = 0.0
  }
  if side(a, b, d) == 0.0 {
    t = 1.0
  }
  if compare(t, 0.0) || compare(1.0, t) {
    return false
  }
  match output {
    Some(result) =>
      result.val = result.val.with_xy(
        a.x() + s * (b.x() - a.x()),
        a.y() + s * (b.y() - a.y()),
      )
    None => ()
  }
  true
}

///|
pub fn[P : @geometry.Point2] intersect_closed(
  a : P,
  b : P,
  c : P,
  d : P,
  output : Ref[P]?,
  ray_segment~ : Bool = false,
) -> Bool {
  intersect(a, b, c, d, output, ray_segment~, compare=fn(left, right) {
    left < right
  })
}

///|
fn[P : @geometry.Point2] side(p : P, q : P, r : P) -> Double {
  (q.x() - p.x()) * (r.y() - p.y()) - (q.y() - p.y()) * (r.x() - p.x())
}

///|
pub fn[P : @geometry.Point2] in_closed_cone(
  a0 : P,
  a : P,
  a1 : P,
  b : P,
) -> Bool {
  if leftOrOn(a, a1, a0) {
    leftOrOn(a, b, a0) && leftOrOn(b, a, a1)
  } else {
    !(leftOrOn(a, b, a1) && leftOrOn(b, a, a0))
  }
}

///|
pub fn[P : @geometry.Point2] in_open_cone(a0 : P, a : P, a1 : P, b : P) -> Bool {
  if leftOrOn(a, a1, a0) {
    left(a, b, a0) && left(b, a, a1)
  } else {
    !(left(a, b, a1) && left(b, a, a0))
  }
}

///|
pub fn[T] for_each_pair_in_ring(
  ring : Array[T],
  callback : (T, T) -> Unit raise?,
) -> Unit raise? {
  let size = ring.length()
  for index = 0; index < size; index = index + 1 {
    callback(ring[index], ring[(index + 1) % size])
  }
}

///|
pub fn[T] for_each_triplet_in_ring(
  ring : Array[T],
  callback : (T, T, T) -> Unit raise?,
) -> Unit raise? {
  let size = ring.length()
  for index = 0; index < size; index = index + 1 {
    let previous = (index + size - 1) % size
    let next = (index + 1) % size
    callback(ring[previous], ring[index], ring[next])
  }
}

///|
pub fn[T] for_each_ring(
  polygon : @geometry.Polygon[T],
  callback : (Array[T]) -> Unit raise?,
) -> Unit raise? {
  callback(polygon.outer)
  for inner in polygon.inners {
    callback(inner)
  }
}
