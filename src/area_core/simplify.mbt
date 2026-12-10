// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/simplify.hpp, src/extractor/area/simplify.cpp

///|
const METRES_PER_DEGREE : Double = 111319.49079327358

///|
pub fn effective_area(
  before : @osmium.NodeRef,
  at : @osmium.NodeRef,
  after : @osmium.NodeRef,
) -> Double {
  let scale = @math.cos(at.location.lat_without_check() * @math.PI / 180.0)
  let x = fn(node : @osmium.NodeRef) {
    node.location.lon_without_check() * scale * METRES_PER_DEGREE
  }
  let y = fn(node : @osmium.NodeRef) {
    node.location.lat_without_check() * METRES_PER_DEGREE
  }
  absolute(
    (x(at) - x(before)) * (y(after) - y(before)) -
    (x(after) - x(before)) * (y(at) - y(before)),
  ) /
  2.0
}

///|
fn thin_ring(
  ring : Array[@osmium.NodeRef],
  threshold : Double,
  keep : NodeRefSet,
) -> Array[@osmium.NodeRef] {
  let alive = Array::makei(ring.length(), i => i)
  while alive.length() > 3 {
    let count = alive.length()
    let mut smallest = @double.infinity
    let mut victim = count
    for i in 0..<count {
      let at = ring[alive[i]]
      if keep.contains(at) {
        continue
      }
      let before = ring[alive[(i + count - 1) % count]]
      let after = ring[alive[(i + 1) % count]]
      let area = effective_area(before, at, after)
      if area < smallest ||
        (area == smallest && victim < count && at.ref < ring[alive[victim]].ref) {
        smallest = area
        victim = i
      }
    }
    if victim == count || smallest >= threshold {
      break
    }
    ignore(alive.remove(victim))
  }
  alive.map(index => copy_area_node(ring[index]))
}

///|
fn ring_is_simple(ring : Array[@osmium.NodeRef]) -> Bool {
  let count = ring.length()
  for i in 0..<count {
    for j in (i + 1)..<count {
      if (j + 1) % count == i || (i + 1) % count == j {
        continue
      }
      if intersect(
          NodeRefPoint::new(ring[i]),
          NodeRefPoint::new(ring[(i + 1) % count]),
          NodeRefPoint::new(ring[j]),
          NodeRefPoint::new(ring[(j + 1) % count]),
          None,
        ) {
        return false
      }
    }
  }
  true
}

///|
pub fn simplify(
  poly : OsmiumPolygon,
  threshold : Double,
  keep : NodeRefSet,
) -> OsmiumPolygon {
  if !(threshold > 0.0) {
    return copy_area_polygon(poly)
  }
  let outer = thin_ring(poly.outer, threshold, keep)
  let inners = poly.inners.map(ring => thin_ring(ring, threshold, keep))
  if !ring_is_simple(outer) || inners.any(ring => !ring_is_simple(ring)) {
    return copy_area_polygon(poly)
  }
  { outer, inners, }
}
