// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/intersection_edge.hpp

///|
#valtype
#derive(Eq, Compare, Debug)
pub(all) struct IntersectionEdge {
  node : UInt32
  edge : UInt32
}

///|
pub type IntersectionEdges = Array[IntersectionEdge]

///|
#valtype
#derive(Eq, Compare, Debug)
pub(all) struct IntersectionEdgeGeometry {
  eid : UInt32
  initial_bearing : Double
  perceived_bearing : Double
  segment_length : Double
}

///|
pub type IntersectionEdgeGeometries = Array[IntersectionEdgeGeometry]
