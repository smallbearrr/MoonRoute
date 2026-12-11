// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/geojson_debug_policies.hpp, src/util/geojson_debug_policies.cpp

///|
pub(all) struct NodeIdVectorToLineString {
  node_coordinates : ArrayView[@geo.Coordinate]
}

///|
pub fn NodeIdVectorToLineString::new(
  node_coordinates : ArrayView[@geo.Coordinate],
) -> NodeIdVectorToLineString {
  { node_coordinates, }
}

///|
pub fn NodeIdVectorToLineString::convert(
  self : NodeIdVectorToLineString,
  node_ids : ArrayView[@base.NodeID],
  properties? : @json.Object,
) -> @json.Object {
  let converter = NodeIdToCoordinate::new(self.node_coordinates)
  let coordinates = node_ids.map(node_id => converter.convert(node_id))
  make_feature(
    "LineString",
    @json.JsonArray::{ values: coordinates, },
    properties?,
  )
}

///|
pub(all) struct CoordinateVectorToLineString {}

///|
pub fn CoordinateVectorToLineString::new() -> CoordinateVectorToLineString {
  CoordinateVectorToLineString::{ }
}

///|
pub fn CoordinateVectorToLineString::convert(
  _self : CoordinateVectorToLineString,
  coordinates : ArrayView[@geo.Coordinate],
  properties? : @json.Object,
) -> @json.Object {
  make_feature("LineString", make_json_array(coordinates), properties?)
}

///|
pub(all) struct NodeIdVectorToMultiPoint {
  node_coordinates : ArrayView[@geo.Coordinate]
}

///|
pub fn NodeIdVectorToMultiPoint::new(
  node_coordinates : ArrayView[@geo.Coordinate],
) -> NodeIdVectorToMultiPoint {
  { node_coordinates, }
}

///|
pub fn NodeIdVectorToMultiPoint::convert(
  self : NodeIdVectorToMultiPoint,
  node_ids : ArrayView[@base.NodeID],
  properties? : @json.Object,
) -> @json.Object {
  let converter = NodeIdToCoordinate::new(self.node_coordinates)
  let coordinates = node_ids.map(node_id => converter.convert(node_id))
  make_feature(
    "MultiPoint",
    @json.JsonArray::{ values: coordinates, },
    properties?,
  )
}

///|
pub(all) struct CoordinateVectorToMultiPoint {}

///|
pub fn CoordinateVectorToMultiPoint::new() -> CoordinateVectorToMultiPoint {
  CoordinateVectorToMultiPoint::{ }
}

///|
pub fn CoordinateVectorToMultiPoint::convert(
  _self : CoordinateVectorToMultiPoint,
  coordinates : ArrayView[@geo.Coordinate],
  properties? : @json.Object,
) -> @json.Object {
  make_feature("MultiPoint", make_json_array(coordinates), properties?)
}
