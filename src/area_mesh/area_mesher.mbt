// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/area_mesher.hpp, src/extractor/area/area_mesher.cpp

///|
/// Highest ID that fits in 34 bits.
const FIRST_VIRTUAL_ID : Int64 = 17179869183L

///|
/// Generates virtual ways through areas and records their geometry for snapping.
pub(all) struct AreaMesher {
  mut added_ways : Int32
  mut max_vertices : Int32
  mut area_walking_speed : Double
  mut area_simplify_threshold : Double
  mut emit_visibility_graph : Bool
  priv area_collector : @area_core.AreaDataCollector
  priv ways_by_node : Map[
    @base.OSMNodeID,
    @sorted_set.SortedSet[@base.OSMWayID],
  ]
  priv mut next_way_id : Int64
  priv mut next_debug_node_id : Int64
}

///|
pub fn AreaMesher::new() -> AreaMesher {
  {
    added_ways: 0,
    max_vertices: 100,
    area_walking_speed: 1.4,
    area_simplify_threshold: 0.0,
    emit_visibility_graph: false,
    area_collector: @area_core.AreaDataCollector::new(),
    ways_by_node: {},
    next_way_id: FIRST_VIRTUAL_ID,
    next_debug_node_id: FIRST_VIRTUAL_ID,
  }
}

///|
pub fn AreaMesher::collector(self : AreaMesher) -> @area_core.AreaDataCollector {
  self.area_collector
}

///|
pub fn AreaMesher::init(
  self : AreaMesher,
  manager : @area_core.AreaManager,
  containers : @ebg.ExtractionContainers,
) -> Unit {
  let area_nodes = @sorted_set.SortedSet::from_array(manager.node_ids)
  for i, way in containers.ways_list {
    let start = containers.way_node_id_offsets[i]
    let end = containers.way_node_id_offsets[i + 1]
    for j in start..<end {
      let node = containers.used_node_id_list[j]
      if area_nodes.contains(node.value().reinterpret_as_int64()) {
        match self.ways_by_node.get(node) {
          Some(ways) => ways.insert(way)
          None => self.ways_by_node[node] = @sorted_set.SortedSet([way])
        }
      }
    }
  }
}

///|
fn copy_node_ref(node : @osmium.NodeRef) -> @osmium.NodeRef {
  @osmium.NodeRef::{
    ref: node.ref,
    location: @osmium.Location::{ x: node.location.x, y: node.location.y, },
  }
}

///|
fn open_ring(ring : Array[@osmium.NodeRef]) -> Array[@osmium.NodeRef] {
  Array::makei(Int32::max(0, ring.length() - 1), i => copy_node_ref(ring[i]))
}

///|
/// Copies each polygon of the area with the repeated closing nodes removed.
pub fn AreaMesher::area_builder(
  _self : AreaMesher,
  area : @osmium.Area,
) -> @area_core.OsmiumMultiPolygon {
  area.rings.map(ring => {
    outer: open_ring(ring.outer),
    inners: ring.inners.map(open_ring),
  })
}

///|
/// Finds where incident ways join or leave the outer ring.
pub fn AreaMesher::get_entry_points(
  self : AreaMesher,
  poly : @area_core.OsmiumPolygon,
) -> @area_core.NodeRefSet {
  let entries : @area_core.NodeRefSet = @sorted_set.SortedSet([])
  let outer = poly.outer
  let size = outer.length()
  if size == 0 {
    return entries
  }
  let empty_ways = @sorted_set.SortedSet([])
  let ways_at = (node : @osmium.NodeRef) => {
    self.ways_by_node
    .get(@base.to_alias(node.ref.reinterpret_as_uint64()))
    .unwrap_or(empty_ways)
  }
  let all_ways = @sorted_set.SortedSet([])
  let mut last_ways = ways_at(outer[0])
  for i in 1..<=size {
    let current = outer[i % size]
    let current_ways = ways_at(current)
    if !current_ways.is_subset(last_ways) {
      entries.insert(copy_node_ref(current))
    }
    if !last_ways.is_subset(current_ways) {
      entries.insert(copy_node_ref(outer[i - 1]))
    }
    for way in current_ways {
      all_ways.insert(way)
    }
    last_ways = current_ways
  }
  if entries.length() >= 2 && all_ways.length() >= 2 {
    entries
  } else {
    @sorted_set.SortedSet([])
  }
}

///|
/// Finds the reflex outer vertices and convex hole vertices that block visibility.
pub fn AreaMesher::get_obstacle_vertices(
  _self : AreaMesher,
  poly : @area_core.OsmiumPolygon,
) -> @area_core.NodeRefSet {
  let obstacles : @area_core.NodeRefSet = @sorted_set.SortedSet([])
  @area_core.for_each_ring(poly, ring => {
    @area_core.for_each_triplet_in_ring(ring, (previous, node, next) => {
      let a = @area_core.NodeRefPoint::new(previous)
      let b = @area_core.NodeRefPoint::new(node)
      let c = @area_core.NodeRefPoint::new(next)
      if @area_core.right(a, b, c) && !@area_core.collinear(a, b, c) {
        obstacles.insert(copy_node_ref(node))
      }
    })
  })
  @base.Log::new(LogDebug)
  .write("Obstacle vertices: \{obstacles.length()}")
  .flush()
  obstacles
}

///|
fn with_ring_edges(
  segments : @sorted_set.SortedSet[@area_core.OsmiumSegment],
  poly : @area_core.OsmiumPolygon,
) -> Unit {
  // The visibility sweep does not report adjacent vertices on the rings.
  @area_core.for_each_ring(poly, ring => {
    @area_core.for_each_pair_in_ring(ring, (u, v) => {
      segments.insert(@area_core.OsmiumSegment::new(u, v))
    })
  })
}

///|
fn angular_distance(u : @osmium.NodeRef, v : @osmium.NodeRef) -> Double {
  // Dijkstra's absolute epsilon assumes these weights are angles in radians.
  @geometry.distance(
    SphericalDegree,
    @area_core.NodeRefPoint::new(u),
    @area_core.NodeRefPoint::new(v),
  )
}

///|
fn run_dijkstra(
  poly : @area_core.OsmiumPolygon,
  visibility : @sorted_set.SortedSet[@area_core.OsmiumSegment],
  entries : @area_core.NodeRefSet,
) -> @sorted_set.SortedSet[@area_core.OsmiumSegment] {
  let paths = @area_core.Dijkstra::new()
  let ring_edges = @sorted_set.SortedSet([])
  @area_core.for_each_ring(poly, ring => {
    @area_core.for_each_pair_in_ring(ring, (u, v) => {
      ring_edges.insert(@area_core.OsmiumSegment::new(u, v))
      paths.add_edge(u, v, angular_distance(u, v))
    })
  })
  @base.Log::new(LogDebug)
  .write("  The polygon has \{ring_edges.length()} edges:")
  .flush()
  @base.Log::new(LogDebug)
  .write("  The vis_map has \{visibility.length()} edges:")
  .flush()
  for segment in visibility {
    if !ring_edges.contains(segment) {
      let u = segment.first
      let v = segment.second
      let weight = angular_distance(u, v)
      paths.add_edge(u, v, weight)
      @base.Log::new(LogDebug)
      .write("    \{u.ref} -> \{v.ref} \{weight}")
      .flush()
    }
  }
  let count = paths.num_vertices()
  @base.Log::new(LogDebug)
  .write(
    "Running Dijkstra on: \{entries.length()} entry points, \{count} vertices and \{paths.num_edges()} edges.",
  )
  .flush()
  let result = @sorted_set.SortedSet([])
  for entry in entries {
    let root = paths.index_of(entry)
    paths.run(root)
    let predecessors = paths.get_predecessors()
    // Keep the paths from every vertex to this entry, including obstacle corners.
    for target in 0..<count {
      for v = target, step = 0
          v != root && v != predecessors[v]
          v = predecessors[v], step = step + 1 {
        if step > count {
          @base.Log::new(LogWarning)
          .write(
            "Shortest-path tree has a cycle at node \{paths.get_vertex(v).ref}, giving up on this entry point.",
          )
          .flush()
          break
        }
        result.insert(
          @area_core.OsmiumSegment::new(
            paths.get_vertex(v),
            paths.get_vertex(predecessors[v]),
          ),
        )
      }
    }
  }
  result
}

///|
priv struct MeshWays {
  tags : Array[(String, String)]
  relations : @osm_ext.ExtractionRelationContainer
  parent_ids : Array[Int64]
}

///|
fn MeshWays::emit(
  self : MeshWays,
  segments : @sorted_set.SortedSet[@area_core.OsmiumSegment],
  output : @osmium.Buffer,
  first_id : Int64,
) -> Int64 {
  let mut id = first_id
  for segment in segments {
    let u = segment.first.ref
    let v = segment.second.ref
    @base.Log::new(LogDebug).write("    Reporting: \{u} -> \{v}").flush()
    ignore(
      output.add_way(id~, version=1U, tags=self.tags, nodes=[
        @osmium.NodeRef::new(ref=u),
        @osmium.NodeRef::new(ref=v),
      ]),
    )
    for parent in self.parent_ids {
      self.relations.add_relation_member(parent, id, Way)
    }
    id -= 1L
  }
  id
}

///|
/// Meshes each polygon and appends its virtual ways to the output buffer.
/// Debug builds also append diagnostic nodes and write graph snapshots.
pub fn AreaMesher::mesh_area(
  self : AreaMesher,
  area : @osmium.Area,
  out_buffer : @osmium.Buffer,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  let prefix = if area.id % 2L == 1L { "r" } else { "w" }
  let area_id = "\{prefix}\{area.orig_id()}"
  @base.Log::new(LogDebug)
  .write("Meshing area: \{area.tags.get_value_or("name", "")} id: \{area_id}")
  .flush()
  let parent_ids = relations.get_relations_for(area).to_owned()
  @base.Log::new(LogDebug)
  .write("  Found \{parent_ids.length()} parent relations.")
  .flush()
  let tags : Array[(String, String)] = []
  for tag in area.tags.iter() {
    if tag.key != "area" {
      tags.push((tag.key, tag.value))
    }
  }
  tags.push(("osrm:virtual", "yes"))
  let ways = MeshWays::{ tags, relations, parent_ids, }

  for drawn in self.area_builder(area) {
    let entries = self.get_entry_points(drawn)
    if entries.length() < 2 {
      @base.Log::new(LogDebug)
      .write("  Poly outer size: \{drawn.outer.length()}")
      .flush()
      @base.Log::new(LogDebug)
      .write("  Poly inner rings: \{drawn.inners.length()}")
      .flush()
      @base.Log::new(LogDebug)
      .write("  Not enough entry points: \{entries.length()}")
      .flush()
      continue
    }

    let poly = @area_core.simplify(drawn, self.area_simplify_threshold, entries)
    if poly.outer.length() != drawn.outer.length() {
      @base.Log::new(LogDebug)
      .write(
        "  Simplified outer ring \{drawn.outer.length()} -> \{poly.outer.length()} vertices",
      )
      .flush()
    }
    // Record an accessible area even if the vertex limit rules out meshing.
    self.area_collector.record(poly, self.area_walking_speed)
    let work_vertices = self.get_obstacle_vertices(poly)
    @base.Log::new(LogDebug)
    .write(
      "  Starting VisibilityGraph on area with \{entries.length()} entry points and \{work_vertices.length()} obstacle points.",
    )
    .flush()
    if MESH_DIAGNOSTICS {
      self.emit_debug_nodes(entries, "entry_points", out_buffer)
      self.emit_debug_nodes(work_vertices, "obstacle_points", out_buffer)
    }
    for node in entries {
      work_vertices.insert(node)
    }
    if work_vertices.length() > self.max_vertices {
      @base.Log::new(LogWarning)
      .write(
        "Too many vertices (\{work_vertices.length()}/\{self.max_vertices}) for meshing. OSM id: \{area_id}",
      )
      .flush()
      continue
    }

    let visibility = @area_core.VisibilityGraph::new().run(poly, work_vertices)
    @base.Log::new(LogDebug)
    .write(
      "  After running VisibilityGraph we have \{visibility.length()} visible edges.",
    )
    .flush()
    if MESH_DIAGNOSTICS {
      write_debug_mesh(
        "osrm-area-routing-visgraph-debug",
        area_id,
        visibility,
        ways,
        self.next_way_id,
      )
    }
    let segments = if self.emit_visibility_graph {
      visibility
    } else {
      run_dijkstra(poly, visibility, entries)
    }
    with_ring_edges(segments, poly)
    @base.Log::new(LogDebug)
    .write(
      "  After running Dijkstra there are \{segments.length()} edges left.",
    )
    .flush()
    self.next_way_id = ways.emit(segments, out_buffer, self.next_way_id)
    self.added_ways += segments.length()
    if MESH_DIAGNOSTICS {
      write_debug_mesh(
        "osrm-area-routing-dijkstra-debug",
        area_id,
        segments,
        ways,
        self.next_way_id,
      )
    }
  }
}

///|
pub fn AreaMesher::mesh_buffer(
  self : AreaMesher,
  in_buffer : @osmium.Buffer,
  out_buffer : @osmium.Buffer,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  for area in in_buffer.areas() {
    self.mesh_area(area, out_buffer, relations)
  }
}

///|
/// Raises an exception when called. Use `BufferReader` to read areas from an input buffer.
pub fn AreaMesher::read(
  _self : AreaMesher,
) -> @osmium.Buffer raise @base.Exception {
  raise @base.exception(
    "AreaMesher::read is unavailable. Use BufferReader to read areas.",
  )
}

///|
pub struct BufferReader {
  priv input : @osmium.Buffer
  priv end : Int32
  priv mut cursor : Int32
  priv mut eof : Bool
}

///|
pub fn BufferReader::new(input : @osmium.Buffer) -> BufferReader {
  { input, end: input.len(), cursor: 0, eof: false, }
}

///|
/// Returns up to four areas, then returns `None` once and raises on later reads.
pub fn BufferReader::read(
  self : BufferReader,
) -> @osmium.Buffer? raise @base.Exception {
  if self.eof {
    raise @base.exception(
      "extractor::area::BufferReader: cannot read in status 'closed', 'eof', or 'error'",
    )
  }
  if self.cursor == self.end {
    self.eof = true
    return None
  }
  let output = @osmium.Buffer::new()
  while self.cursor < self.end && output.len() < 4 {
    if self.input.get(self.cursor) is Area(area) {
      let rings = area.rings.map(ring => @osmium.AreaRing::{
        outer: ring.outer.map(copy_node_ref),
        inners: ring.inners.map(inner => inner.map(copy_node_ref)),
      })
      ignore(output.push(Area({ ..area, rings, })))
    }
    self.cursor += 1
  }
  Some(output)
}
