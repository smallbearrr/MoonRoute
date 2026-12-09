// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_way.hpp

///|
pub(all) struct ExtractionWay {
  mut forward_classes : Map[String, Bool]
  mut backward_classes : Map[String, Bool]
  mut forward_speed : Double
  mut backward_speed : Double
  mut forward_rate : Double
  mut backward_rate : Double
  mut duration : Double
  mut weight : Double
  mut name : String
  mut forward_ref : String
  mut backward_ref : String
  mut pronunciation : String
  mut destinations : String
  mut exits : String
  mut turn_lanes_forward : String
  mut turn_lanes_backward : String
  mut road_classification : @model.RoadClassification
  mut forward_travel_mode : @model.TravelMode
  mut backward_travel_mode : @model.TravelMode
  mut roundabout : Bool
  mut circular : Bool
  mut is_startpoint : Bool
  mut forward_restricted : Bool
  mut backward_restricted : Bool
  mut is_left_hand_driving : Bool
  mut highway_turn_classification : Byte
  mut access_turn_classification : Byte
}

///|
pub fn ExtractionWay::new() -> Self {
  let way = {
    forward_classes: Map([]),
    backward_classes: Map([]),
    forward_speed: 0.0,
    backward_speed: 0.0,
    forward_rate: 0.0,
    backward_rate: 0.0,
    duration: 0.0,
    weight: 0.0,
    name: "",
    forward_ref: "",
    backward_ref: "",
    pronunciation: "",
    destinations: "",
    exits: "",
    turn_lanes_forward: "",
    turn_lanes_backward: "",
    road_classification: @model.RoadClassification::new(),
    forward_travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    backward_travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    roundabout: false,
    circular: false,
    is_startpoint: true,
    forward_restricted: false,
    backward_restricted: false,
    is_left_hand_driving: false,
    highway_turn_classification: 0,
    access_turn_classification: 0,
  }
  way.clear()
  way
}

///|
pub fn ExtractionWay::clear(self : Self) -> Unit {
  self.forward_speed = -1.0
  self.backward_speed = -1.0
  self.forward_rate = -1.0
  self.backward_rate = -1.0
  self.duration = -1.0
  self.weight = -1.0
  self.name = ""
  self.forward_ref = ""
  self.backward_ref = ""
  self.pronunciation = ""
  self.destinations = ""
  self.exits = ""
  self.turn_lanes_forward = ""
  self.turn_lanes_backward = ""
  self.road_classification = @model.RoadClassification::new()
  self.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  self.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  self.roundabout = false
  self.circular = false
  self.is_startpoint = true
  self.forward_restricted = false
  self.backward_restricted = false
  self.is_left_hand_driving = false
  self.highway_turn_classification = 0
  self.access_turn_classification = 0
}

///|
fn maybeSetString(value : String?) -> String {
  value.unwrap_or("")
}

///|
pub fn ExtractionWay::set_name(self : Self, value : String?) -> Unit {
  self.name = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_name(self : Self) -> String {
  self.name
}

///|
pub fn ExtractionWay::set_forward_ref(self : Self, value : String?) -> Unit {
  self.forward_ref = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_forward_ref(self : Self) -> String {
  self.forward_ref
}

///|
pub fn ExtractionWay::set_backward_ref(self : Self, value : String?) -> Unit {
  self.backward_ref = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_backward_ref(self : Self) -> String {
  self.backward_ref
}

///|
pub fn ExtractionWay::set_destinations(self : Self, value : String?) -> Unit {
  self.destinations = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_destinations(self : Self) -> String {
  self.destinations
}

///|
pub fn ExtractionWay::set_exits(self : Self, value : String?) -> Unit {
  self.exits = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_exits(self : Self) -> String {
  self.exits
}

///|
pub fn ExtractionWay::set_pronunciation(self : Self, value : String?) -> Unit {
  self.pronunciation = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_pronunciation(self : Self) -> String {
  self.pronunciation
}

///|
pub fn ExtractionWay::set_turn_lanes_forward(
  self : Self,
  value : String?,
) -> Unit {
  self.turn_lanes_forward = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_turn_lanes_forward(self : Self) -> String {
  self.turn_lanes_forward
}

///|
pub fn ExtractionWay::set_turn_lanes_backward(
  self : Self,
  value : String?,
) -> Unit {
  self.turn_lanes_backward = maybeSetString(value)
}

///|
pub fn ExtractionWay::get_turn_lanes_backward(self : Self) -> String {
  self.turn_lanes_backward
}
