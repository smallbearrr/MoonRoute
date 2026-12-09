// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_segment.hpp

///|
pub(all) struct ExtractionSegment {
  source : @geo.Coordinate
  target : @geo.Coordinate
  distance : Double
  mut weight : Double
  mut duration : Double
  flags : @model.NodeBasedEdgeClassification
}

///|
pub fn ExtractionSegment::new(
  source : @geo.Coordinate,
  target : @geo.Coordinate,
  distance : Double,
  weight : Double,
  duration : Double,
  flags : @model.NodeBasedEdgeClassification,
) -> ExtractionSegment {
  { source, target, distance, weight, duration, flags, }
}
