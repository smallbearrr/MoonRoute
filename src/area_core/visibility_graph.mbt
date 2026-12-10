// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/visibility_graph.hpp, src/extractor/area/visibility_graph.cpp

///|
pub const MERCATOR_COEFF : Double = 100.0

///|
pub(all) struct Vertex {
  point : FixedArray[Int64]
  mut prev : Vertex?
  mut next : Vertex?
  mut angle : Double
  mut distance : Double
  mut visible : Bool
  priv node : @osmium.NodeRef
}

///|
pub fn Vertex::default() -> Vertex {
  {
    point: [0L, 0L],
    prev: None,
    next: None,
    angle: 0.0,
    distance: 0.0,
    visible: false,
    node: @osmium.NodeRef::new(ref=0L),
  }
}

///|
pub fn Vertex::new(node : @osmium.NodeRef) -> Vertex {
  let projected = @geometry.mercator_forward(
    node.location.lon_without_check(),
    node.location.lat_without_check(),
  )
  {
    point: [
      (projected.x * MERCATOR_COEFF).to_int64(),
      (projected.y * MERCATOR_COEFF).to_int64(),
    ],
    prev: None,
    next: None,
    angle: 0.0,
    distance: 0.0,
    visible: false,
    node: copy_area_node(node),
  }
}

///|
pub fn Vertex::ref(self : Vertex) -> Int64 {
  self.node.ref
}

///|
pub fn Vertex::toNodeRef(self : Vertex) -> @osmium.NodeRef {
  copy_area_node(self.node)
}

///|
pub fn Vertex::get(self : Vertex, dimension : Int32) -> Double {
  self.point[dimension].to_double() / MERCATOR_COEFF
}

///|
pub fn Vertex::set(self : Vertex, dimension : Int32, value : Double) -> Unit {
  self.point[dimension] = (value * MERCATOR_COEFF).to_int64()
}

///|
pub impl @geometry.Point2 for Vertex with fn x(self) {
  self.get(0)
}

///|
pub impl @geometry.Point2 for Vertex with fn y(self) {
  self.get(1)
}

///|
pub impl @geometry.Point2 for Vertex with fn with_xy(self, x, y) {
  {
    point: [(x * MERCATOR_COEFF).to_int64(), (y * MERCATOR_COEFF).to_int64()],
    prev: self.prev,
    next: self.next,
    angle: self.angle,
    distance: self.distance,
    visible: self.visible,
    node: copy_area_node(self.node),
  }
}

///|
pub impl Eq for Vertex with fn equal(self, other) {
  self.ref() == other.ref()
}

///|
pub impl Compare for Vertex with fn compare(self, other) {
  if self.angle != other.angle {
    other.angle.compare(self.angle)
  } else if self.distance != other.distance {
    self.distance.compare(other.distance)
  } else {
    self.ref().compare(other.ref())
  }
}

///|
pub(all) struct Segment {
  mut first : Vertex
  mut second : Vertex
}

///|
pub fn Segment::new(first : Vertex, second : Vertex) -> Segment {
  { first, second, }
}

///|
pub impl Eq for Segment with fn equal(self, other) {
  physical_equal(self.first, other.first) &&
  physical_equal(self.second, other.second)
}

///|
pub type VertexPoly = @geometry.Polygon[Vertex]

///|
pub struct VisibilityGraph {}

///|
pub fn VisibilityGraph::new() -> VisibilityGraph {
  VisibilityGraph::{ }
}

///|
pub fn VisibilityGraph::run(
  self : VisibilityGraph,
  poly : OsmiumPolygon,
  work_set : NodeRefSet,
) -> @sorted_set.SortedSet[OsmiumSegment] {
  let vertices : VertexPoly = {
    outer: poly.outer.map(Vertex::new),
    inners: poly.inners.map(ring => ring.map(Vertex::new)),
  }
  let by_id : Map[Int64, Vertex] = {}
  for_each_ring(vertices, ring => {
    for_each_pair_in_ring(ring, (vertex, next) => {
      vertex.next = Some(next)
      next.prev = Some(vertex)
    })
    for vertex in ring {
      if !by_id.contains(vertex.ref()) {
        by_id[vertex.ref()] = vertex
      }
    }
  })
  let result : @sorted_set.SortedSet[OsmiumSegment] = @sorted_set.SortedSet([])
  for observer in work_set {
    match by_id.get(observer.ref) {
      None => continue
      Some(vertex) =>
        for target in self.visible_vertices(vertices, vertex) {
          if target.visible &&
            work_set.contains(@osmium.NodeRef::new(ref=target.ref())) {
            result.insert(
              OsmiumSegment::new(copy_area_node(observer), target.toNodeRef()),
            )
          }
        }
    }
  }
  result
}

///|
fn update_sweep_status(
  tau : Array[Segment],
  first : Vertex,
  second : Vertex,
  erase : Bool,
) -> Unit {
  if erase {
    let mut index = 0
    while index < tau.length() {
      let edge = tau[index]
      if edge.first == first && edge.second == second {
        ignore(tau.remove(index))
      } else {
        index += 1
      }
    }
  } else {
    tau.push(Segment::new(first, second))
  }
}

///|
pub fn VisibilityGraph::visible_vertices(
  self : VisibilityGraph,
  poly : VertexPoly,
  observer : Vertex,
) -> Array[Vertex] {
  let clockwise : Array[Vertex] = []
  for_each_ring(poly, ring => {
    for vertex in ring {
      if vertex != observer {
        clockwise.push(vertex)
      }
    }
  })
  for vertex in clockwise {
    vertex.distance = @geometry.comparable_distance(Cartesian, observer, vertex)
    let dx = vertex.get(0) - observer.get(0)
    let dy = vertex.get(1) - observer.get(1)
    let magnitude = 1.0 - dx / (absolute(dx) + absolute(dy))
    let sign = dy.reinterpret_as_int64() & 0x8000000000000000L
    vertex.angle = ((magnitude.reinterpret_as_int64() & 0x7fffffffffffffffL) |
    sign).reinterpret_as_double()
  }
  clockwise.sort()
  if clockwise.is_empty() {
    return clockwise
  }
  let tau : Array[Segment] = []
  let q = clockwise[0]
  for vertex in clockwise {
    if vertex.next is Some(next) &&
      !physical_equal(observer, next) &&
      intersect(observer, q, vertex, next, None, ray_segment=true) {
      tau.push(Segment::new(vertex, next))
    }
  }
  let mut previous : Vertex? = None
  for vertex in clockwise {
    vertex.visible = self.visible(observer, previous, vertex, tau)
    previous = Some(vertex)
    if vertex.prev is Some(prev) {
      update_sweep_status(tau, prev, vertex, leftOrOn(observer, vertex, prev))
    }
    if vertex.next is Some(next) {
      update_sweep_status(tau, vertex, next, leftOrOn(observer, vertex, next))
    }
  }
  clockwise
}

///|
fn segment_touches(edge : Segment, vertex : Vertex) -> Bool {
  (
    edge.first.point[0] == vertex.point[0] &&
    edge.first.point[1] == vertex.point[1]
  ) ||
  (
    edge.second.point[0] == vertex.point[0] &&
    edge.second.point[1] == vertex.point[1]
  )
}

///|
pub fn VisibilityGraph::visible(
  _self : VisibilityGraph,
  observer : Vertex,
  prev_w : Vertex?,
  w : Vertex,
  tau : Array[Segment],
) -> Bool {
  if w.next is Some(next) &&
    w.prev is Some(prev) &&
    in_open_cone(next, w, prev, observer) {
    return false
  }
  let origin = match prev_w {
    Some(previous) if collinear(observer, previous, w) => {
      if !previous.visible {
        return false
      }
      previous
    }
    _ => observer
  }
  for edge in tau {
    if segment_touches(edge, origin) || segment_touches(edge, w) {
      continue
    }
    if intersect(origin, w, edge.first, edge.second, None) {
      return false
    }
  }
  true
}
