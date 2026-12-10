// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/area_geodesic.hpp, src/engine/area_geodesic.cpp

///|
/// Length in metres and ordered interior bends of a shortest path.
#derive(Default, Debug)
pub(all) struct Geodesic {
  length : Double
  bends : Array[@geo.Coordinate]
}

///|
/// Maximum total vertex count for building a visibility graph.
pub const GEODESIC_MAX_VERTICES : Int32 = 256

///|
/// Maximum number of cached visibility graphs.
pub const GEODESIC_CACHE_SIZE : Int32 = 32

///|
priv struct GeodesicEdge {
  other : Int32
  weight : Double
}

///|
priv struct SolvedArea {
  coordinates : Array[@geo.Coordinate]
  rings : Array[Ring]
  mut adjacency : FixedArray[Array[GeodesicEdge]]
}

///|
fn SolvedArea::describes(
  self : SolvedArea,
  rings : ArrayView[ArrayView[@geo.Coordinate]],
) -> Bool {
  if rings.length() != self.rings.length() {
    return false
  }
  let mut at = 0
  for ring_index, ring in rings {
    if ring.length() != self.rings[ring_index].length() {
      return false
    }
    for coordinate in ring {
      if coordinate != self.coordinates[at] {
        return false
      }
      at += 1
    }
  }
  true
}

///|
fn SolvedArea::project_rings(
  rings : ArrayView[ArrayView[@geo.Coordinate]],
  vertex_count : Int32,
) -> SolvedArea {
  let coordinates = Array(capacity=vertex_count)
  let projected = Array(capacity=rings.length())
  for ring in rings {
    let points = Array(capacity=ring.length())
    for coordinate in ring {
      coordinates.push(coordinate)
      points.push(project(coordinate))
    }
    projected.push(points[:])
  }
  { coordinates, rings: projected, adjacency: [], }
}

///|
fn SolvedArea::build_adjacency(self : SolvedArea) -> Unit {
  self.adjacency = FixedArray::makei(self.coordinates.length(), _ => [])
  let mut u = 0
  for ring in self.rings {
    for point in ring {
      for v in visible_vertices(point, self.rings) {
        if v > u {
          let weight = @geo.great_circle_distance(
            self.coordinates[u],
            self.coordinates[v],
          )
          self.adjacency[u].push({ other: v, weight, })
          self.adjacency[v].push({ other: u, weight, })
        }
      }
      u += 1
    }
  }
}

///|
priv struct GeodesicCacheEntry {
  dataset : UInt32
  area_key : UInt64
  area : SolvedArea
}

///|
priv struct GeodesicCache {
  // Least recently used first.
  entries : Array[GeodesicCacheEntry]
  index : Map[UInt64, GeodesicCacheEntry]
}

///|
let geodesic_cache : GeodesicCache = { entries: [], index: {}, }

///|
fn geodesic_cache_hash(dataset : UInt32, area_key : UInt64) -> UInt64 {
  (dataset.to_uint64() << 32) ^ (area_key * 0x9e3779b97f4a7c15UL)
}

///|
fn GeodesicCache::find(
  self : GeodesicCache,
  dataset : UInt32,
  area_key : UInt64,
) -> SolvedArea? {
  let hash = geodesic_cache_hash(dataset, area_key)
  guard self.index.get(hash) is Some(entry) &&
    entry.dataset == dataset &&
    entry.area_key == area_key else {
    return None
  }
  for i, candidate in self.entries {
    if candidate.dataset == entry.dataset &&
      candidate.area_key == entry.area_key &&
      physical_equal(candidate.area.coordinates, entry.area.coordinates) {
      ignore(self.entries.remove(i))
      self.entries.push(entry)
      break
    }
  }
  Some(entry.area)
}

///|
fn GeodesicCache::put(
  self : GeodesicCache,
  dataset : UInt32,
  area_key : UInt64,
  area : SolvedArea,
) -> Unit {
  let entry = { dataset, area_key, area, }
  self.entries.push(entry)
  self.index[geodesic_cache_hash(dataset, area_key)] = entry
  if self.entries.length() > GEODESIC_CACHE_SIZE {
    let evicted = self.entries.remove(0)
    self.index.remove(geodesic_cache_hash(evicted.dataset, evicted.area_key))
  }
}

///|
fn SolvedArea::shortest(
  self : SolvedArea,
  from : @geo.Coordinate,
  to : @geo.Coordinate,
  projected_from : Point,
  projected_to : Point,
) -> Geodesic? {
  let count = self.coordinates.length()
  let source = count
  let target = count + 1
  let extra : FixedArray[Array[GeodesicEdge]] = [[], []]
  let incident : FixedArray[Array[GeodesicEdge]] = FixedArray::makei(count, _ => {
    []
  })
  let attach = (which, at, projected) => {
    for v in visible_vertices(projected, self.rings) {
      let weight = @geo.great_circle_distance(at, self.coordinates[v])
      extra[which].push({ other: v, weight, })
      incident[v].push({ other: count + which, weight, })
    }
  }
  attach(0, from, projected_from)
  attach(1, to, projected_to)

  if !self.rings.any(ring => crosses_ring(projected_from, projected_to, ring)) {
    let weight = @geo.great_circle_distance(from, to)
    extra[0].push({ other: target, weight, })
    extra[1].push({ other: source, weight, })
  }

  let best = FixedArray::make(count + 2, @double.infinity)
  let came_from = FixedArray::make(count + 2, count + 2)
  let queue = @area_core.IndexPriorityQueue::new(count + 2, (u, v) => {
    best[u] < best[v] || (best[u] == best[v] && u < v)
  })
  best[source] = 0.0
  queue.insert(source)
  while !queue.empty() {
    let here = queue.pop()
    if here == target {
      break
    }
    let distance = best[here]
    let relax = (edge : GeodesicEdge) => {
      let candidate = distance + edge.weight
      if candidate < best[edge.other] {
        best[edge.other] = candidate
        came_from[edge.other] = here
        queue.insert_or_decrease(edge.other)
      }
    }
    if here < count {
      for edge in self.adjacency[here] {
        relax(edge)
      }
      for edge in incident[here] {
        relax(edge)
      }
    } else {
      for edge in extra[here - count] {
        relax(edge)
      }
    }
  }

  if best[target] == @double.infinity {
    return None
  }
  let bends = []
  for node = came_from[target]; node < count; node = came_from[node] {
    bends.push(self.coordinates[node])
  }
  Some({ length: best[target], bends: bends.rev(), })
}

///|
/// Finds the shortest path between points inside the area. Returns None
/// for exterior points, disconnected paths, and areas above the vertex limit.
pub fn geodesic_between(
  dataset : UInt32,
  area_key : UInt64,
  rings : ArrayView[ArrayView[@geo.Coordinate]],
  from : @geo.Coordinate,
  to : @geo.Coordinate,
) -> Geodesic? {
  if rings.is_empty() || rings[0].length() < 3 {
    return None
  }
  let mut vertices = 0
  for ring in rings {
    if ring.length() > GEODESIC_MAX_VERTICES - vertices {
      return None
    }
    vertices += ring.length()
  }

  let projected_from = project(from)
  let projected_to = project(to)
  let (area, cached) = match geodesic_cache.find(dataset, area_key) {
    Some(area) if area.describes(rings) => (area, true)
    _ => (SolvedArea::project_rings(rings, vertices), false)
  }
  if !inside_area(projected_from, area.rings) ||
    !inside_area(projected_to, area.rings) {
    return None
  }
  if !cached {
    area.build_adjacency()
    geodesic_cache.put(dataset, area_key, area)
  }
  if from == to {
    return Some({ length: 0.0, bends: [], })
  }
  area.shortest(from, to, projected_from, projected_to)
}

///|
/// Drops all cached visibility graphs.
pub fn forget_cached_geodesics() -> Unit {
  geodesic_cache.entries.clear()
  geodesic_cache.index.clear()
}

///|
/// Returns the number of visibility graphs in the cache.
pub fn cached_geodesic_count() -> Int32 {
  geodesic_cache.entries.length()
}
