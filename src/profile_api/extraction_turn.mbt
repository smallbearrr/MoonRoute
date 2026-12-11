// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_turn.hpp

///|
pub type EdgeData = @model.NodeBasedEdgeData

///|
pub(all) struct ExtractionTurnLeg {
  pub mut is_restricted : Bool
  pub mut is_motorway : Bool
  pub mut is_link : Bool
  pub mut number_of_lanes : Int32
  pub mut highway_turn_classification : Int32
  pub mut access_turn_classification : Int32
  pub mut speed : Int32
  pub mut distance : Double
  pub mut priority_class : @model.Enum
  pub mut is_incoming : Bool
  pub mut is_outgoing : Bool
}

///|
pub fn ExtractionTurnLeg::new(
  is_restricted : Bool,
  is_motorway : Bool,
  is_link : Bool,
  number_of_lanes : Int32,
  highway_turn_classification : Int32,
  access_turn_classification : Int32,
  speed : Int32,
  distance : Double,
  priority_class : @model.Enum,
  is_incoming : Bool,
  is_outgoing : Bool,
) -> ExtractionTurnLeg {
  {
    is_restricted,
    is_motorway,
    is_link,
    number_of_lanes,
    highway_turn_classification,
    access_turn_classification,
    speed,
    distance,
    priority_class,
    is_incoming,
    is_outgoing,
  }
}

///|
pub fn ExtractionTurnLeg::from_edge(
  edge_data : EdgeData,
  is_incoming : Bool,
  is_outgoing : Bool,
) -> ExtractionTurnLeg {
  let distance = @base.from_alias(edge_data.distance).to_double()
  let duration = @base.from_alias(edge_data.duration).to_double()
  let speed = (36.0 * distance / duration).to_int()
  let road = edge_data.flags.road_classification
  ExtractionTurnLeg::new(
    edge_data.flags.restricted,
    road.is_motorway_class(),
    road.is_link_class(),
    road.get_number_of_lanes().to_int(),
    edge_data.flags.highway_turn_classification.to_int(),
    edge_data.flags.access_turn_classification.to_int(),
    speed,
    distance,
    road.get_priority(),
    is_incoming,
    is_outgoing,
  )
}

///|
pub(all) struct ExtractionTurn {
  pub angle : Double
  pub number_of_roads : Int32
  pub is_u_turn : Bool
  pub has_traffic_light : Bool
  pub is_left_hand_driving : Bool
  pub source_restricted : Bool
  pub source_mode : @model.TravelMode
  pub source_is_motorway : Bool
  pub source_is_link : Bool
  pub source_is_roundabout : Bool
  pub source_number_of_lanes : Int32
  pub source_highway_turn_classification : Int32
  pub source_access_turn_classification : Int32
  pub source_speed : Int32
  pub source_priority_class : @model.Enum
  pub target_restricted : Bool
  pub target_mode : @model.TravelMode
  pub target_is_motorway : Bool
  pub target_is_link : Bool
  pub target_is_roundabout : Bool
  pub target_number_of_lanes : Int32
  pub target_highway_turn_classification : Int32
  pub target_access_turn_classification : Int32
  pub target_speed : Int32
  pub target_priority_class : @model.Enum
  pub from : @base.NodeID
  pub via : @base.NodeID
  pub to : @base.NodeID
  pub source_road : ExtractionTurnLeg
  pub target_road : ExtractionTurnLeg
  pub roads_on_the_right : Array[ExtractionTurnLeg]
  pub roads_on_the_left : Array[ExtractionTurnLeg]
  pub mut weight : Double
  pub mut duration : Double
}

///|
pub fn ExtractionTurn::new(
  angle : Double,
  number_of_roads : Int32,
  is_u_turn : Bool,
  has_traffic_light : Bool,
  is_left_hand_driving : Bool,
  source_restricted : Bool,
  source_mode : @model.TravelMode,
  source_is_motorway : Bool,
  source_is_link : Bool,
  source_is_roundabout : Bool,
  source_number_of_lanes : Int32,
  source_highway_turn_classification : Int32,
  source_access_turn_classification : Int32,
  source_speed : Int32,
  source_priority_class : @model.Enum,
  target_restricted : Bool,
  target_mode : @model.TravelMode,
  target_is_motorway : Bool,
  target_is_link : Bool,
  target_is_roundabout : Bool,
  target_number_of_lanes : Int32,
  target_highway_turn_classification : Int32,
  target_access_turn_classification : Int32,
  target_speed : Int32,
  target_priority_class : @model.Enum,
  source_road : ExtractionTurnLeg,
  target_road : ExtractionTurnLeg,
  roads_on_the_right : Array[ExtractionTurnLeg],
  roads_on_the_left : Array[ExtractionTurnLeg],
  from : @base.NodeID,
  via : @base.NodeID,
  to : @base.NodeID,
) -> ExtractionTurn {
  {
    angle: 180.0 - angle,
    number_of_roads,
    is_u_turn,
    has_traffic_light,
    is_left_hand_driving,
    source_restricted,
    source_mode,
    source_is_motorway,
    source_is_link,
    source_is_roundabout,
    source_number_of_lanes,
    source_highway_turn_classification,
    source_access_turn_classification,
    source_speed,
    source_priority_class,
    target_restricted,
    target_mode,
    target_is_motorway,
    target_is_link,
    target_is_roundabout,
    target_number_of_lanes,
    target_highway_turn_classification,
    target_access_turn_classification,
    target_speed,
    target_priority_class,
    from,
    via,
    to,
    source_road: { ..source_road, },
    target_road: { ..target_road, },
    roads_on_the_right: roads_on_the_right.map(road => { ..road, }),
    roads_on_the_left: roads_on_the_left.map(road => { ..road, }),
    weight: 0.0,
    duration: 0.0,
  }
}

///|
pub fn ExtractionTurn::from_edges(
  from : @base.NodeID,
  via : @base.NodeID,
  to : @base.NodeID,
  source_edge : EdgeData,
  target_edge : EdgeData,
  roads_on_the_right : Array[ExtractionTurnLeg],
  roads_on_the_left : Array[ExtractionTurnLeg],
  has_traffic_light : Bool,
) -> ExtractionTurn {
  ExtractionTurn::new(
    0.0,
    2,
    false,
    has_traffic_light,
    false,
    false,
    @model.TRAVEL_MODE_DRIVING,
    false,
    false,
    false,
    1,
    0,
    0,
    0,
    0,
    false,
    @model.TRAVEL_MODE_DRIVING,
    false,
    false,
    false,
    1,
    0,
    0,
    0,
    0,
    ExtractionTurnLeg::from_edge(source_edge, true, false),
    ExtractionTurnLeg::from_edge(target_edge, false, true),
    roads_on_the_right,
    roads_on_the_left,
    from,
    via,
    to,
  )
}
