// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/internal_extractor_edge.hpp

///|
pub struct ValueByEdge {}

///|
pub struct ValueByMeter {}

///|
pub let by_edge : ValueByEdge = ValueByEdge::{ }

///|
pub let by_meter : ValueByMeter = ValueByMeter::{ }

///|
pub(all) struct ByEdgeOrByMeterValue {
  value : Float
}

///|
pub fn ByEdgeOrByMeterValue::new() -> ByEdgeOrByMeterValue {
  { value: 0.0, }
}

///|
pub fn ByEdgeOrByMeterValue::from_edge(
  _tag : ValueByEdge,
  input : Double,
) -> ByEdgeOrByMeterValue {
  { value: Float::from_double(input), }
}

///|
pub fn ByEdgeOrByMeterValue::from_meter(
  _tag : ValueByMeter,
  input : Double,
) -> ByEdgeOrByMeterValue {
  { value: -Float::from_double(input), }
}

///|
pub fn ByEdgeOrByMeterValue::call(
  self : ByEdgeOrByMeterValue,
  distance : Double,
) -> Double {
  if self.value >= 0.0 {
    self.value.to_double()
  } else {
    -distance / self.value.to_double()
  }
}

///|
pub(all) struct InternalExtractorEdge {
  mut result : NodeBasedEdgeWithOSM
  mut weight_data : ByEdgeOrByMeterValue
  mut duration_data : ByEdgeOrByMeterValue
  mut source_coordinate : @geo.Coordinate
}

///|
pub type WeightData = ByEdgeOrByMeterValue

///|
pub type DurationData = ByEdgeOrByMeterValue

///|
pub fn InternalExtractorEdge::new() -> InternalExtractorEdge {
  {
    result: NodeBasedEdgeWithOSM::new(),
    weight_data: ByEdgeOrByMeterValue::new(),
    duration_data: ByEdgeOrByMeterValue::new(),
    source_coordinate: @geo.Coordinate::new(
      @geo.FixedLongitude(0),
      @geo.FixedLatitude(0),
    ),
  }
}

///|
pub fn InternalExtractorEdge::with_osm_nodes(
  source : @base.OSMNodeID,
  target : @base.OSMNodeID,
  weight_data : WeightData,
  duration_data : DurationData,
  source_coordinate : @geo.Coordinate,
) -> InternalExtractorEdge {
  {
    result: {
      source: @base.SPECIAL_NODEID,
      target: @base.SPECIAL_NODEID,
      weight: @base.to_alias(0),
      duration: @base.to_alias(0),
      distance: @base.to_alias(0.0),
      geometry_id: @base.GeometryID::default(),
      annotation_data: 0xffffffffU,
      flags: NodeBasedEdgeClassification::new(),
      osm_source_id: source,
      osm_target_id: target,
    },
    weight_data,
    duration_data,
    source_coordinate,
  }
}

///|
pub fn InternalExtractorEdge::with_edge(
  edge : NodeBasedEdgeWithOSM,
  weight_data : WeightData,
  duration_data : DurationData,
  source_coordinate : @geo.Coordinate,
) -> InternalExtractorEdge {
  { result: edge, weight_data, duration_data, source_coordinate, }
}
