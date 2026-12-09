// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/road_classification.hpp

///|
pub type Enum = Byte

///|
pub const MOTORWAY : Enum = 0

///|
pub const MOTORWAY_LINK : Enum = 1

///|
pub const TRUNK : Enum = 2

///|
pub const TRUNK_LINK : Enum = 3

///|
pub const PRIMARY : Enum = 4

///|
pub const PRIMARY_LINK : Enum = 5

///|
pub const SECONDARY : Enum = 6

///|
pub const SECONDARY_LINK : Enum = 7

///|
pub const TERTIARY : Enum = 8

///|
pub const TERTIARY_LINK : Enum = 9

///|
pub const MAIN_RESIDENTIAL : Enum = 10

///|
pub const SIDE_RESIDENTIAL : Enum = 11

///|
pub const ALLEY : Enum = 12

///|
pub const PARKING : Enum = 13

///|
pub const LINK_ROAD : Enum = 14

///|
pub const UNCLASSIFIED : Enum = 15

///|
pub const BIKE_PATH : Enum = 16

///|
pub const FOOT_PATH : Enum = 18

///|
pub const CONNECTIVITY : Enum = 31

///|
pub struct RoadClassification {
  mut motorway_class : Bool
  mut link_class : Bool
  mut may_be_ignored : Bool
  mut road_priority_class : Enum
  mut number_of_lanes : Byte
}

///|
pub fn RoadClassification::new() -> RoadClassification {
  {
    motorway_class: false,
    link_class: false,
    may_be_ignored: false,
    road_priority_class: CONNECTIVITY,
    number_of_lanes: 0,
  }
}

///|
pub fn RoadClassification::with_values(
  motorway_class : Bool,
  link_class : Bool,
  may_be_ignored : Bool,
  road_priority_class : Enum,
  number_of_lanes : Byte,
) -> RoadClassification {
  {
    motorway_class,
    link_class,
    may_be_ignored,
    road_priority_class,
    number_of_lanes,
  }
}

///|
pub fn RoadClassification::is_motorway_class(self : RoadClassification) -> Bool {
  self.motorway_class && !self.link_class
}

///|
pub fn RoadClassification::set_motorway_flag(
  self : RoadClassification,
  new_value : Bool,
) -> Unit {
  self.motorway_class = new_value
}

///|
pub fn RoadClassification::is_ramp_class(self : RoadClassification) -> Bool {
  self.motorway_class && self.link_class
}

///|
pub fn RoadClassification::is_link_class(self : RoadClassification) -> Bool {
  self.link_class
}

///|
pub fn RoadClassification::set_link_class(
  self : RoadClassification,
  new_value : Bool,
) -> Unit {
  self.link_class = new_value
}

///|
pub fn RoadClassification::is_low_priority_road_class(
  self : RoadClassification,
) -> Bool {
  self.may_be_ignored
}

///|
pub fn RoadClassification::set_low_priority_flag(
  self : RoadClassification,
  new_value : Bool,
) -> Unit {
  self.may_be_ignored = new_value
}

///|
pub fn RoadClassification::get_number_of_lanes(
  self : RoadClassification,
) -> Byte {
  self.number_of_lanes
}

///|
pub fn RoadClassification::set_number_of_lanes(
  self : RoadClassification,
  new_value : Byte,
) -> Unit {
  self.number_of_lanes = new_value
}

///|
pub fn RoadClassification::get_priority(self : RoadClassification) -> Enum {
  self.road_priority_class
}

///|
pub fn RoadClassification::get_class(self : RoadClassification) -> Enum {
  self.road_priority_class
}

///|
pub fn RoadClassification::set_class(
  self : RoadClassification,
  new_value : Enum,
) -> Unit {
  self.road_priority_class = new_value
}

///|
pub fn RoadClassification::to_string(self : RoadClassification) -> String {
  let motorway = if self.motorway_class { "motorway" } else { "normal" }
  let link = if self.link_class { "_link" } else { "" }
  let priority = self.road_priority_class.to_int().to_string()
  if self.may_be_ignored {
    "\{motorway}\{link} ignorable \{priority}"
  } else {
    "\{motorway}\{link} important \{priority}"
  }
}

///|
pub fn RoadClassification::equal(
  self : RoadClassification,
  other : RoadClassification,
) -> Bool {
  self.motorway_class == other.motorway_class &&
  self.link_class == other.link_class &&
  self.may_be_ignored == other.may_be_ignored &&
  self.road_priority_class == other.road_priority_class
}

///|
pub impl Eq for RoadClassification with fn equal(self, other) {
  RoadClassification::equal(self, other)
}

///|
pub fn canBeSeenAsFork(
  first : RoadClassification,
  second : RoadClassification,
) -> Bool {
  let first_priority = RoadClassification::get_priority(first).to_int()
  let second_priority = RoadClassification::get_priority(second).to_int()
  let difference = first_priority - second_priority
  (if difference < 0 { -difference } else { difference }) <= 1
}

///|
pub fn getRoadGroup(classification : RoadClassification) -> Byte {
  match RoadClassification::get_priority(classification) {
    0 | 1 => 0
    2 | 3 => 1
    4 | 5 | 6 | 7 | 8 | 9 => 2
    10 | 11 | 12 | 13 => 3
    14 | 15 => 4
    16 => 5
    18 => 6
    _ => 7
  }
}

///|
pub fn strictlyLess(lhs : RoadClassification, rhs : RoadClassification) -> Bool {
  if !RoadClassification::is_low_priority_road_class(lhs) &&
    RoadClassification::is_low_priority_road_class(rhs) {
    return false
  }
  if RoadClassification::is_low_priority_road_class(lhs) &&
    !RoadClassification::is_low_priority_road_class(rhs) {
    return true
  }
  getRoadGroup(lhs) > getRoadGroup(rhs)
}

///|
pub fn isLinkTo(link : RoadClassification, road : RoadClassification) -> Bool {
  if !RoadClassification::is_link_class(link) ||
    RoadClassification::is_link_class(road) {
    return false
  }
  match RoadClassification::get_priority(link) {
    MOTORWAY_LINK => RoadClassification::get_priority(road) == MOTORWAY
    TRUNK_LINK => RoadClassification::get_priority(road) == TRUNK
    PRIMARY_LINK => RoadClassification::get_priority(road) == PRIMARY
    SECONDARY_LINK => RoadClassification::get_priority(road) == SECONDARY
    TERTIARY_LINK => RoadClassification::get_priority(road) == TERTIARY
    _ => false
  }
}

///|
pub fn obviousByRoadClass(
  in_classification : RoadClassification,
  obvious_candidate : RoadClassification,
  compare_candidate : RoadClassification,
) -> Bool {
  let has_high_priority = 1.75 *
    RoadClassification::get_priority(obvious_candidate).to_int().to_double() <
    RoadClassification::get_priority(compare_candidate).to_int().to_double()
  let continues_on_same_class = RoadClassification::equal(
    in_classification, obvious_candidate,
  )
  (has_high_priority && continues_on_same_class) ||
  (
    !RoadClassification::is_low_priority_road_class(obvious_candidate) &&
    !RoadClassification::is_low_priority_road_class(in_classification) &&
    RoadClassification::is_low_priority_road_class(compare_candidate)
  )
}
