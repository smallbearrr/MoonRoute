// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/query_node.hpp

///|
pub type KeyType = @base.OSMNodeID

///|
pub type ValueType = Int32

///|
#valtype
#derive(Eq)
pub(all) struct QueryNode {
  lon : @geo.FixedLongitude
  lat : @geo.FixedLatitude
  node_id : KeyType
}

///|
pub const MIN_VALUE : Int32 = -2147483648

///|
pub const MAX_VALUE : Int32 = 2147483647

///|
pub fn QueryNode::new(
  lon : @geo.FixedLongitude,
  lat : @geo.FixedLatitude,
  node_id : KeyType,
) -> QueryNode {
  { lon, lat, node_id, }
}

///|
pub fn QueryNode::default() -> QueryNode {
  {
    lon: @geo.FixedLongitude(2147483647),
    lat: @geo.FixedLatitude(2147483647),
    node_id: @base.special_osm_nodeid,
  }
}

///|
pub fn QueryNode::min_value() -> QueryNode {
  {
    lon: @geo.FixedLongitude(-180000000),
    lat: @geo.FixedLatitude(-90000000),
    node_id: @base.min_osm_nodeid,
  }
}

///|
pub fn QueryNode::max_value() -> QueryNode {
  {
    lon: @geo.FixedLongitude(180000000),
    lat: @geo.FixedLatitude(90000000),
    node_id: @base.max_osm_nodeid,
  }
}
