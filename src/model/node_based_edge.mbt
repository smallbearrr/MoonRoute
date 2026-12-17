// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_based_edge.hpp

///|
#valtype
pub(all) struct NodeBasedEdgeClassification {
  forward : Bool
  backward : Bool
  is_split : Bool
  roundabout : Bool
  circular : Bool
  startpoint : Bool
  restricted : Bool
  road_classification : RoadClassification
  highway_turn_classification : Byte
  access_turn_classification : Byte
}

///|
pub fn NodeBasedEdgeClassification::new() -> NodeBasedEdgeClassification {
  {
    forward: false,
    backward: false,
    is_split: false,
    roundabout: false,
    circular: false,
    startpoint: false,
    restricted: false,
    road_classification: RoadClassification::new(),
    highway_turn_classification: 0,
    access_turn_classification: 0,
  }
}

///|
pub fn NodeBasedEdgeClassification::with_values(
  forward : Bool,
  backward : Bool,
  is_split : Bool,
  roundabout : Bool,
  circular : Bool,
  startpoint : Bool,
  restricted : Bool,
  road_classification : RoadClassification,
  highway_turn_classification : Byte,
  access_turn_classification : Byte,
) -> NodeBasedEdgeClassification {
  {
    forward,
    backward,
    is_split,
    roundabout,
    circular,
    startpoint,
    restricted,
    road_classification,
    highway_turn_classification: highway_turn_classification & 0x0f,
    access_turn_classification: access_turn_classification & 0x0f,
  }
}

///|
pub fn NodeBasedEdgeClassification::is_restricted(
  self : NodeBasedEdgeClassification,
) -> Bool {
  self.restricted
}

///|
fn NodeBasedEdgeClassification::equal_fields(
  self : NodeBasedEdgeClassification,
  other : NodeBasedEdgeClassification,
) -> Bool {
  self.road_classification == other.road_classification &&
  self.forward == other.forward &&
  self.backward == other.backward &&
  self.is_split == other.is_split &&
  self.roundabout == other.roundabout &&
  self.circular == other.circular &&
  self.startpoint == other.startpoint &&
  self.restricted == other.restricted
}

///|
pub impl Eq for NodeBasedEdgeClassification with fn equal(self, other) {
  self.equal_fields(other)
}

///|
#valtype
pub(all) struct NodeBasedEdgeAnnotation {
  string_view_id : UInt32
  lane_description_id : UInt16
  classes : ClassData
  travel_mode : TravelMode
  is_left_hand_driving : Bool
}

///|
pub fn NodeBasedEdgeAnnotation::can_combine_with(
  self : NodeBasedEdgeAnnotation,
  other : NodeBasedEdgeAnnotation,
) -> Bool {
  self.string_view_id == other.string_view_id &&
  self.classes == other.classes &&
  self.travel_mode == other.travel_mode &&
  self.is_left_hand_driving == other.is_left_hand_driving
}

///|
pub fn NodeBasedEdgeAnnotation::less(
  self : NodeBasedEdgeAnnotation,
  other : NodeBasedEdgeAnnotation,
) -> Bool {
  if self.string_view_id != other.string_view_id {
    return self.string_view_id < other.string_view_id
  }
  if self.lane_description_id != other.lane_description_id {
    return self.lane_description_id < other.lane_description_id
  }
  if self.classes != other.classes {
    return self.classes < other.classes
  }
  if self.travel_mode != other.travel_mode {
    return self.travel_mode < other.travel_mode
  }
  self.is_left_hand_driving < other.is_left_hand_driving
}

///|
#valtype
pub(all) struct NodeBasedEdge {
  source : UInt32
  target : UInt32
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  geometry_id : @base.GeometryID
  annotation_data : UInt32
  flags : NodeBasedEdgeClassification
}

///|
pub fn NodeBasedEdge::new() -> NodeBasedEdge {
  {
    source: @base.SPECIAL_NODEID,
    target: @base.SPECIAL_NODEID,
    weight: @base.to_alias(0),
    duration: @base.to_alias(0),
    distance: @base.to_alias(0.0),
    geometry_id: @base.GeometryID::default(),
    annotation_data: 0xffffffffU,
    flags: NodeBasedEdgeClassification::new(),
  }
}

///|
pub fn NodeBasedEdge::with_values(
  source : UInt32,
  target : UInt32,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  geometry_id : @base.GeometryID,
  annotation_data : UInt32,
  flags : NodeBasedEdgeClassification,
) -> NodeBasedEdge {
  {
    source,
    target,
    weight,
    duration,
    distance,
    geometry_id,
    annotation_data,
    flags,
  }
}

///|
pub fn NodeBasedEdge::less(self : NodeBasedEdge, other : NodeBasedEdge) -> Bool {
  if self.source != other.source {
    return self.source < other.source
  }
  if self.target != other.target {
    return self.target < other.target
  }
  if self.weight != other.weight {
    return self.weight < other.weight
  }
  self.flags.forward &&
  self.flags.backward &&
  (!other.flags.forward || !other.flags.backward)
}

///|
#valtype
pub(all) struct NodeBasedEdgeWithOSM {
  source : UInt32
  target : UInt32
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  geometry_id : @base.GeometryID
  annotation_data : UInt32
  flags : NodeBasedEdgeClassification
  osm_source_id : @base.OSMNodeID
  osm_target_id : @base.OSMNodeID
}

///|
pub fn NodeBasedEdgeWithOSM::new() -> NodeBasedEdgeWithOSM {
  {
    source: @base.SPECIAL_NODEID,
    target: @base.SPECIAL_NODEID,
    weight: @base.to_alias(0),
    duration: @base.to_alias(0),
    distance: @base.to_alias(0.0),
    geometry_id: @base.GeometryID::default(),
    annotation_data: 0xffffffffU,
    flags: NodeBasedEdgeClassification::new(),
    osm_source_id: @base.min_osm_nodeid,
    osm_target_id: @base.min_osm_nodeid,
  }
}

///|
pub fn NodeBasedEdgeWithOSM::with_values(
  osm_source_id : @base.OSMNodeID,
  osm_target_id : @base.OSMNodeID,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  geometry_id : @base.GeometryID,
  annotation_data : UInt32,
  flags : NodeBasedEdgeClassification,
) -> NodeBasedEdgeWithOSM {
  {
    source: @base.SPECIAL_NODEID,
    target: @base.SPECIAL_NODEID,
    weight,
    duration,
    distance,
    geometry_id,
    annotation_data,
    flags,
    osm_source_id,
    osm_target_id,
  }
}
