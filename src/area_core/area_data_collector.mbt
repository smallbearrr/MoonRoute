// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/area_data_collector.hpp, src/extractor/area/area_data_collector.cpp

///|
pub(all) struct AreaPolygonSegment {
  u : @base.NodeID
  v : @base.NodeID
  vertices_offset : UInt32
  num_vertices : UInt32
  rings_offset : UInt32
  num_rings : UInt32
  walking_speed : Double
}

///|
pub fn AreaPolygonSegment::new() -> AreaPolygonSegment {
  {
    u: @base.SPECIAL_NODEID,
    v: @base.SPECIAL_NODEID,
    vertices_offset: 0U,
    num_vertices: 0U,
    rings_offset: 0U,
    num_rings: 0U,
    walking_speed: 0.0,
  }
}

///|
pub(all) struct ProfileProperties {
  mut area_walking_speed : Double
}

///|
pub fn ProfileProperties::new() -> ProfileProperties {
  { area_walking_speed: 1.4, }
}

///|
pub(all) struct PolygonRecord {
  mut boundary_vertices : Array[@osmium.NodeRef]
  mut obstacle_rings : Array[Array[@osmium.NodeRef]]
  mut walking_speed : Double
}

///|
pub fn PolygonRecord::new() -> PolygonRecord {
  { boundary_vertices: [], obstacle_rings: [], walking_speed: 0.0, }
}

///|
pub struct AreaDataCollector {
  records : Array[PolygonRecord]
}

///|
pub fn AreaDataCollector::new() -> AreaDataCollector {
  { records: [], }
}

///|
fn copy_area_node(node : @osmium.NodeRef) -> @osmium.NodeRef {
  @osmium.NodeRef::{
    ref: node.ref,
    location: @osmium.Location::{ x: node.location.x, y: node.location.y, },
  }
}

///|
fn copy_area_polygon(poly : OsmiumPolygon) -> OsmiumPolygon {
  {
    outer: poly.outer.map(copy_area_node),
    inners: poly.inners.map(ring => ring.map(copy_area_node)),
  }
}

///|
pub fn AreaDataCollector::record(
  self : AreaDataCollector,
  poly : OsmiumPolygon,
  walking_speed : Double,
) -> Unit {
  let copied = copy_area_polygon(poly)
  self.records.push({
    boundary_vertices: copied.outer,
    obstacle_rings: copied.inners,
    walking_speed,
  })
}

///|
pub fn AreaDataCollector::finalize(self : AreaDataCollector) -> Unit {
  self.records.sort_by((a, b) => {
    let first = a.boundary_vertices
    let second = b.boundary_vertices
    let count = Int32::min(first.length(), second.length())
    for i in 0..<count {
      let ordering = first[i].ref.compare(second[i].ref)
      if ordering != 0 {
        return ordering
      }
    }
    first.length().compare(second.length())
  })
}

///|
pub fn AreaDataCollector::polygons(
  self : AreaDataCollector,
) -> Array[PolygonRecord] {
  self.records
}

///|
pub fn AreaDataCollector::size(self : AreaDataCollector) -> Int32 {
  self.records.length()
}

///|
pub fn AreaDataCollector::clear(self : AreaDataCollector) -> Unit {
  self.records.clear()
}
