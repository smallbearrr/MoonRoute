// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/leg_geometry.hpp

///|
pub(all) struct Annotation {
  distance : Double
  duration : Double
  weight : Double
  datasource : @base.DatasourceID
}

///|
pub(all) struct LegGeometry {
  mut locations : Array[@geo.Coordinate]
  mut segment_offsets : Array[Int32]
  mut segment_distances : Array[Double]
  mut node_ids : Array[@base.NodeID]
  mut annotations : Array[Annotation]
}

///|
pub fn LegGeometry::front_index(
  self : LegGeometry,
  segment_index : Int32,
) -> Int32 {
  self.segment_offsets[segment_index]
}

///|
pub fn LegGeometry::back_index(
  self : LegGeometry,
  segment_index : Int32,
) -> Int32 {
  self.segment_offsets[segment_index + 1]
}

///|
pub fn LegGeometry::get_number_of_segments(self : LegGeometry) -> Int32 {
  @base.assertion(
    self.segment_offsets.length() > 0,
    "segment_offsets must not be empty",
  )
  self.segment_offsets.length() - 1
}
