// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/typedefs.hpp

///|
pub type OuterRing = Array[@osmium.NodeRef]

///|
pub type InnerRing = Array[@osmium.NodeRef]

///|
pub type OsmiumPolygon = @geometry.Polygon[@osmium.NodeRef]

///|
pub type OsmiumMultiPolygon = Array[OsmiumPolygon]

///|
pub type NodeRefSet = @sorted_set.SortedSet[@osmium.NodeRef]

///|
pub(all) struct NodeRefPoint(@osmium.NodeRef)

///|
pub fn NodeRefPoint::new(node : @osmium.NodeRef) -> NodeRefPoint {
  NodeRefPoint(node)
}

///|
pub fn NodeRefPoint::node(self : NodeRefPoint) -> @osmium.NodeRef {
  self.0
}

///|
pub impl @geometry.Point2 for NodeRefPoint with fn x(self) {
  self.0.location.lon_without_check()
}

///|
pub impl @geometry.Point2 for NodeRefPoint with fn y(self) {
  self.0.location.lat_without_check()
}

///|
pub impl @geometry.Point2 for NodeRefPoint with fn with_xy(self, x, y) {
  NodeRefPoint(@osmium.NodeRef::{
    ref: self.0.ref,
    location: @osmium.Location::new(lon=x, lat=y),
  })
}

///|
#derive(Eq, Compare)
pub(all) struct OsmiumSegment {
  first : @osmium.NodeRef
  second : @osmium.NodeRef
}

///|
pub fn OsmiumSegment::new(
  first : @osmium.NodeRef,
  second : @osmium.NodeRef,
) -> OsmiumSegment {
  if first.ref < second.ref {
    OsmiumSegment::{ first, second, }
  } else {
    OsmiumSegment::{ first: second, second: first, }
  }
}

///|
pub fn node_ref_coordinate(node : @osmium.NodeRef, dimension : Int32) -> Double {
  if dimension == 0 {
    node.location.lon_without_check()
  } else {
    node.location.lat_without_check()
  }
}

///|
pub fn set_node_ref_coordinate(
  node : @osmium.NodeRef,
  dimension : Int32,
  value : Double,
) -> Unit {
  if dimension == 0 {
    node.location.set_lon(value)
  } else {
    node.location.set_lat(value)
  }
}
