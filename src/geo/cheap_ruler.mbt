// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/cheap_ruler.hpp

///|
pub type CoordinateType = Double

///|
#derive(Eq, Debug)
pub(all) struct Point {
  x : CoordinateType
  y : CoordinateType
}

///|
pub fn Point::new(x : CoordinateType, y : CoordinateType) -> Point {
  { x, y, }
}

///|
pub struct CheapRuler {
  ky : Double
  kx : Double
}

///|
pub fn CheapRuler::new(latitude : Double) -> CheapRuler {
  let rad = 3.141592653589793 / 180.0
  let re = 6378.137
  let fe = 1.0 / 298.257223563
  let e2 = fe * (2.0 - fe)
  let mul = rad * re * 1000.0
  let coslat = @math.cos(latitude * rad)
  let w2 = 1.0 / (1.0 - e2 * (1.0 - coslat * coslat))
  let w = w2.sqrt()
  let kx = mul * w * coslat
  let ky = mul * w * w2 * (1.0 - e2)
  { ky, kx, }
}

///|
fn long_diff(a : Double, b : Double) -> Double {
  let value = a - b
  let quotient = value / 360.0
  let lower = @math.floor(quotient)
  let fraction = quotient - lower
  let nearest = if fraction < 0.5 {
    lower
  } else if fraction > 0.5 {
    lower + 1.0
  } else if @math.floor(lower / 2.0) * 2.0 == lower {
    lower
  } else {
    lower + 1.0
  }
  value - nearest * 360.0
}

///|
pub fn CheapRuler::square_distance(
  self : CheapRuler,
  a : Point,
  b : Point,
) -> Double {
  let dx = long_diff(a.x, b.x) * self.kx
  let dy = (a.y - b.y) * self.ky
  dx * dx + dy * dy
}

///|
pub fn CheapRuler::distance(self : CheapRuler, a : Point, b : Point) -> Double {
  self.square_distance(a, b).sqrt()
}

///|
fn CheapRuler::distance_xy(
  self : CheapRuler,
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
) -> Double {
  let dx = long_diff(ax, bx) * self.kx
  let dy = (ay - by) * self.ky
  (dx * dx + dy * dy).sqrt()
}

///|
pub fn CheapRuler::bearing(self : CheapRuler, a : Point, b : Point) -> Double {
  let dx = long_diff(b.x, a.x) * self.kx
  let dy = (b.y - a.y) * self.ky
  @math.atan2(dx, dy) / (3.141592653589793 / 180.0)
}
