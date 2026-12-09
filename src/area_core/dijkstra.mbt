// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/dijkstra.hpp

///|
const DISTANCE_EPSILON : Double = 0.000000000001

///|
struct DijkstraEdge {
  other : Int32
  weight : Double
}

///|
pub struct Dijkstra[T] {
  priv vertices : Array[T]
  priv seen_vertices : Array[(T, Int32)]
  priv mut distances : Array[Double]
  priv mut predecessors : Array[Int32]
  priv adjacency : Array[Array[DijkstraEdge]]
}

///|
pub fn[T] Dijkstra::new() -> Dijkstra[T] {
  {
    vertices: [],
    seen_vertices: [],
    distances: [],
    predecessors: [],
    adjacency: [],
  }
}

///|
fn[T : Compare] Dijkstra::find_vertex(self : Dijkstra[T], vertex : T) -> Int32? {
  for (candidate, index) in self.seen_vertices {
    if !(candidate < vertex) && !(vertex < candidate) {
      return Some(index)
    }
  }
  None
}

///|
pub fn[T : Compare] Dijkstra::add_vertex(
  self : Dijkstra[T],
  vertex : T,
) -> Int32 {
  match self.find_vertex(vertex) {
    Some(index) => index
    None => {
      let index = self.vertices.length()
      self.vertices.push(vertex)
      self.seen_vertices.push((vertex, index))
      self.adjacency.push([])
      index
    }
  }
}

///|
pub fn[T : Compare] Dijkstra::index_of(self : Dijkstra[T], vertex : T) -> Int32 {
  match self.find_vertex(vertex) {
    Some(index) => index
    None => abort("Dijkstra vertex not found")
  }
}

///|
pub fn[T] Dijkstra::get_vertex(self : Dijkstra[T], index : Int32) -> T {
  self.vertices[index]
}

///|
pub fn[T : Compare] Dijkstra::add_edge(
  self : Dijkstra[T],
  u : T,
  v : T,
  weight : Double,
) -> Unit {
  let iu = self.add_vertex(u)
  let iv = self.add_vertex(v)
  self.adjacency[iu].push({ other: iv, weight, })
  self.adjacency[iv].push({ other: iu, weight, })
}

///|
pub fn[T] Dijkstra::get_predecessors(self : Dijkstra[T]) -> ArrayView[Int32] {
  self.predecessors[:]
}

///|
pub fn[T] Dijkstra::get_distances(self : Dijkstra[T]) -> ArrayView[Double] {
  self.distances[:]
}

///|
fn significantly_shorter(lhs : Double, rhs : Double) -> Bool {
  lhs + DISTANCE_EPSILON < rhs
}

///|
fn approximately_equal(lhs : Double, rhs : Double) -> Bool {
  (lhs - rhs).abs() <= DISTANCE_EPSILON
}

///|
pub fn[T : Compare] Dijkstra::run(self : Dijkstra[T], source : Int32) -> Unit {
  let vertex_count = self.vertices.length()
  self.distances = Array::make(vertex_count, @double.infinity)
  self.predecessors = Array::makei(vertex_count, i => i)
  let settled = Array::make(vertex_count, false)
  self.distances[source] = 0.0
  let queue = IndexPriorityQueue::new(vertex_count, (u, v) => {
    if self.distances[u] < self.distances[v] {
      true
    } else if self.distances[v] < self.distances[u] {
      false
    } else {
      u < v
    }
  })
  queue.insert(source)
  while !queue.empty() {
    let u = queue.pop()
    if !settled[u] {
      settled[u] = true
      let distance_u = self.distances[u]
      for edge in self.adjacency[u] {
        let v = edge.other
        if !settled[v] {
          let candidate = distance_u + edge.weight
          if significantly_shorter(candidate, self.distances[v]) {
            self.distances[v] = candidate
            self.predecessors[v] = u
            queue.insert_or_decrease(v)
          } else if approximately_equal(candidate, self.distances[v]) &&
            self.vertices[u] < self.vertices[self.predecessors[v]] {
            self.predecessors[v] = u
            queue.insert_or_decrease(v)
          }
        }
      }
    }
  }
}

///|
pub fn[T] Dijkstra::num_vertices(self : Dijkstra[T]) -> Int32 {
  self.vertices.length()
}

///|
pub fn[T] Dijkstra::num_edges(self : Dijkstra[T]) -> Int32 {
  let mut adjacency_count = 0
  for edges in self.adjacency {
    adjacency_count += edges.length()
  }
  adjacency_count / 2
}
