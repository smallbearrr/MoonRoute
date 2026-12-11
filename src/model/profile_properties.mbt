// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/profile_properties.hpp

///|
pub const DEFAULT_MAX_SPEED : Double = 180.0 / 3.6

///|
pub const MAX_WEIGHT_NAME_LENGTH : Int32 = 255

///|
pub const MAX_CLASS_NAME_LENGTH : Int32 = 255

///|
pub(all) struct ProfileProperties {
  mut traffic_signal_penalty : Int32
  mut u_turn_penalty : Int32
  mut max_speed_for_map_matching : Double
  mut max_collapse_distance : Double
  mut continue_straight_at_waypoint : Bool
  mut use_turn_restrictions : Bool
  mut left_hand_driving : Bool
  mut fallback_to_duration : Bool
  mut weight_name : String
  mut class_names : Array[String]
  mut excludable_classes : Array[ClassData]
  mut weight_precision : UInt32
  mut force_split_edges : Bool
  mut call_tagless_node_function : Bool
  mut area_emit_visibility_graph : Bool
  mut area_walking_speed : Double
  mut area_simplify_threshold : Double
}

///|
pub fn ProfileProperties::new() -> ProfileProperties {
  {
    traffic_signal_penalty: 0,
    u_turn_penalty: 0,
    max_speed_for_map_matching: DEFAULT_MAX_SPEED,
    max_collapse_distance: 30.0,
    continue_straight_at_waypoint: true,
    use_turn_restrictions: false,
    left_hand_driving: false,
    fallback_to_duration: true,
    weight_name: "duration",
    class_names: Array::make(MAX_CLASS_INDEX.to_int() + 1, ""),
    excludable_classes: Array::make(
      MAX_EXCLUDABLE_CLASSES.to_int(),
      INVALID_CLASS_DATA,
    ),
    weight_precision: 1U,
    force_split_edges: false,
    call_tagless_node_function: true,
    area_emit_visibility_graph: false,
    area_walking_speed: 1.4,
    area_simplify_threshold: 0.0,
  }
}

///|
pub fn ProfileProperties::get_uturn_penalty(self : ProfileProperties) -> Double {
  self.u_turn_penalty.to_double() / 10.0
}

///|
pub fn ProfileProperties::set_uturn_penalty(
  self : ProfileProperties,
  value : Double,
) -> Unit {
  self.u_turn_penalty = (value * 10.0).to_int()
}

///|
pub fn ProfileProperties::get_traffic_signal_penalty(
  self : ProfileProperties,
) -> Double {
  self.traffic_signal_penalty.to_double() / 10.0
}

///|
pub fn ProfileProperties::set_traffic_signal_penalty(
  self : ProfileProperties,
  value : Double,
) -> Unit {
  self.traffic_signal_penalty = (value * 10.0).to_int()
}

///|
pub fn ProfileProperties::get_max_speed_for_map_matching(
  self : ProfileProperties,
) -> Double {
  self.max_speed_for_map_matching
}

///|
pub fn ProfileProperties::set_max_speed_for_map_matching(
  self : ProfileProperties,
  value : Double,
) -> Unit {
  self.max_speed_for_map_matching = value
}

///|
pub fn ProfileProperties::get_max_collapse_distance(
  self : ProfileProperties,
) -> Double {
  self.max_collapse_distance
}

///|
pub fn ProfileProperties::set_max_collapse_distance(
  self : ProfileProperties,
  value : Double,
) -> Unit {
  self.max_collapse_distance = value
}

///|
pub fn ProfileProperties::set_weight_name(
  self : ProfileProperties,
  name : String,
) -> Unit {
  self.weight_name = truncate_profile_name(name, MAX_WEIGHT_NAME_LENGTH)
  self.fallback_to_duration = name == "duration"
}

///|
pub fn ProfileProperties::get_weight_name(self : ProfileProperties) -> String {
  self.weight_name
}

///|
pub fn ProfileProperties::set_excludable_classes(
  self : ProfileProperties,
  index : Int32,
  classes : ClassData,
) -> Unit {
  self.excludable_classes[index] = classes
}

///|
pub fn ProfileProperties::classes_are_excludable(
  self : ProfileProperties,
  classes : ClassData,
) -> Int32? {
  for index = 0; index < self.excludable_classes.length(); index = index + 1 {
    if self.excludable_classes[index] == classes {
      return Some(index)
    }
  }
  None
}

///|
pub fn ProfileProperties::set_class_name(
  self : ProfileProperties,
  index : Int32,
  name : String,
) -> Unit {
  self.class_names[index] = truncate_profile_name(name, MAX_CLASS_NAME_LENGTH)
}

///|
fn truncate_profile_name(name : String, max_bytes : Int32) -> String {
  let encoded = @utf8.encode(name)
  read_profile_name_bytes(encoded[:max_bytes.min(encoded.length())])
}

///|
fn profile_name_end(bytes : BytesView) -> Int32 {
  let mut end = 0
  while end < bytes.length() && bytes[end] != 0 {
    end += 1
  }
  end
}

///|
fn read_profile_name_bytes(bytes : BytesView) -> String {
  @utf8.decode_lossy(bytes[:profile_name_end(bytes)], ignore_bom=true)
}

///|
pub fn ProfileProperties::get_class_name_for_index(
  self : ProfileProperties,
  index : Int32,
) -> String {
  self.class_names[index]
}

///|
pub fn ProfileProperties::get_weight_multiplier(
  self : ProfileProperties,
) -> Double {
  let mut multiplier = 1.0
  for _ in 0..<self.weight_precision.to_int() {
    multiplier = multiplier * 10.0
  }
  multiplier
}

///|
pub fn ProfileProperties::get_max_turn_weight(
  self : ProfileProperties,
) -> Double {
  @base.from_alias(@base.maximal_turn_penalty).to_double() /
  self.get_weight_multiplier()
}
