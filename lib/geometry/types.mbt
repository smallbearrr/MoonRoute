// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum CoordSys {
  Cartesian
  SphericalDegree
}

///|
#derive(Eq, Debug)
pub(all) struct Point {
  x : Double
  y : Double
}

///|
pub(open) trait Point2 {
  fn x(Self) -> Double
  fn y(Self) -> Double
  fn with_xy(Self, Double, Double) -> Self
}

///|
pub impl Point2 for Point with fn x(self) {
  self.x
}

///|
pub impl Point2 for Point with fn y(self) {
  self.y
}

///|
pub impl Point2 for Point with fn with_xy(_self, x, y) {
  Point::{ x, y, }
}

///|
#derive(Eq, Debug)
pub(all) struct Box {
  min_corner : Point
  max_corner : Point
}

///|
pub fn Box::new(min_corner : Point, max_corner : Point) -> Box {
  { min_corner, max_corner, }
}

///|
#derive(Eq, Debug)
pub(all) struct Segment {
  first : Point
  second : Point
}

///|
pub(all) struct Polygon[P] {
  outer : Array[P]
  inners : Array[Array[P]]
}

///|
pub type Ring[P] = Array[P]

///|
pub type Linestring = Array[Point]

///|
pub fn Box::covers(self : Box, point : Point) -> Bool {
  point.x >= self.min_corner.x &&
  point.x <= self.max_corner.x &&
  point.y >= self.min_corner.y &&
  point.y <= self.max_corner.y
}

///|
pub fn Box::intersects(self : Box, other : Box) -> Bool {
  self.min_corner.x <= other.max_corner.x &&
  other.min_corner.x <= self.max_corner.x &&
  self.min_corner.y <= other.max_corner.y &&
  other.min_corner.y <= self.max_corner.y
}

///|
pub fn Box::extend_box(self : Box, other : Box) -> Box {
  Box::{
    min_corner: Point::{
      x: if self.min_corner.x < other.min_corner.x {
        self.min_corner.x
      } else {
        other.min_corner.x
      },
      y: if self.min_corner.y < other.min_corner.y {
        self.min_corner.y
      } else {
        other.min_corner.y
      },
    },
    max_corner: Point::{
      x: if self.max_corner.x > other.max_corner.x {
        self.max_corner.x
      } else {
        other.max_corner.x
      },
      y: if self.max_corner.y > other.max_corner.y {
        self.max_corner.y
      } else {
        other.max_corner.y
      },
    },
  }
}

///|
pub fn within_box(point : Point, box : Box) -> Bool {
  point.x > box.min_corner.x &&
  point.x < box.max_corner.x &&
  point.y > box.min_corner.y &&
  point.y < box.max_corner.y
}

///|
pub fn[P : Point2] envelope(points : Array[P]) -> Box {
  if points.length() == 0 {
    abort("cannot build an envelope from an empty point array")
  }
  let first = points[0]
  let mut min_x = first.x()
  let mut min_y = first.y()
  let mut max_x = min_x
  let mut max_y = min_y
  for point in points {
    min_x = if point.x() < min_x { point.x() } else { min_x }
    min_y = if point.y() < min_y { point.y() } else { min_y }
    max_x = if point.x() > max_x { point.x() } else { max_x }
    max_y = if point.y() > max_y { point.y() } else { max_y }
  }
  Box::{
    min_corner: Point::{ x: min_x, y: min_y, },
    max_corner: Point::{ x: max_x, y: max_y, },
  }
}
