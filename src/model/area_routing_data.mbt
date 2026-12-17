// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area_routing_data.hpp

///|
#valtype
#derive(Eq, Compare, Debug)
pub(all) struct AreaPolygonSegment {
  u : UInt32
  v : UInt32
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
    vertices_offset: 0,
    num_vertices: 0,
    rings_offset: 0,
    num_rings: 0,
    walking_speed: 0.0,
  }
}
