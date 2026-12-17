// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/edge_based_node.hpp

///|
#valtype
pub(all) struct EdgeBasedNode {
  geometry_id : @base.GeometryID
  component_id : @base.ComponentID
  annotation_id : UInt32
  segregated : Bool
}
