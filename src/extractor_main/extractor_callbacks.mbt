// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extractor_callbacks.hpp, src/extractor/extractor_callbacks.cpp

///|
pub type ClassesMap = Map[String, @model.ClassData]

///|
type NameKey = (String, String, String, String, String)

///|
pub struct ExtractorCallbacks {
  external_memory : @ebg.ExtractionContainers
  priv string_map : Map[NameKey, @base.StringViewID]
  priv classes_map : ClassesMap
  priv lane_description_map : @model.LaneDescriptionMap
  priv fallback_to_duration : Bool
  priv force_split_edges : Bool
  priv mut query_nodes_submitted : Int32
  priv mut node_wrappers_skipped : Int32
}

///|
pub fn ExtractorCallbacks::new(
  extraction_containers : @ebg.ExtractionContainers,
  classes_map : ClassesMap,
  lane_description_map : @model.LaneDescriptionMap,
  properties : @model.ProfileProperties,
) -> Self {
  ignore(lane_description_map.concurrent_find_or_add([]))
  {
    external_memory: extraction_containers,
    string_map: Map([(("", "", "", "", ""), @base.EMPTY_STRINGVIEWID)]),
    classes_map,
    lane_description_map,
    fallback_to_duration: properties.fallback_to_duration,
    force_split_edges: properties.force_split_edges,
    query_nodes_submitted: 0,
    node_wrappers_skipped: 0,
  }
}

///|
pub fn ExtractorCallbacks::process_node(
  self : Self,
  input_node : @osmium.Node,
  _result_node : @profile_api.ExtractionNode,
) -> Unit raise {
  let id = @base.to_alias(input_node.id.reinterpret_as_uint64())
  let lon = @geo.to_fixed_unsafe_longitude(
    @geo.UnsafeFloatLongitude(input_node.location.lon()),
  )
  let lat = @geo.to_fixed_unsafe_latitude(
    @geo.UnsafeFloatLatitude(input_node.location.lat()),
  )
  self.external_memory.all_nodes_list.push(@model.QueryNode::new(lon, lat, id))
  self.query_nodes_submitted += 1
}

///|
fn copy_input_turn_path(path : @model.InputTurnPath) -> @model.InputTurnPath {
  match path {
    AsNodePath(_) => path
    AsWayPath(way) => AsWayPath({ ..way, via: way.via.copy(), })
  }
}

///|
pub fn ExtractorCallbacks::process_restriction(
  self : Self,
  restriction : @model.InputTurnRestriction,
) -> Unit {
  self.external_memory.restrictions_list.push({
    ..restriction,
    turn_path: copy_input_turn_path(restriction.turn_path),
    condition: restriction.condition.map(hours => {
      ..hours,
      times: hours.times.copy(),
      weekdays: hours.weekdays.copy(),
      monthdays: hours.monthdays.copy(),
    }),
  })
}

///|
pub fn ExtractorCallbacks::process_maneuver_override(
  self : Self,
  maneuver_override : @model.InputManeuverOverride,
) -> Unit {
  self.external_memory.external_maneuver_overrides_list.push({
    ..maneuver_override,
    turn_path: copy_input_turn_path(maneuver_override.turn_path),
  })
}

///|
fn edge_or_meter_value(
  by_way : Double,
  by_meter : Double,
  edge_count : Int32,
) -> @model.ByEdgeOrByMeterValue {
  if by_way >= 0.0 {
    @model.ByEdgeOrByMeterValue::from_edge(
      @model.by_edge,
      by_way / edge_count.to_double(),
    )
  } else {
    @model.ByEdgeOrByMeterValue::from_meter(@model.by_meter, by_meter)
  }
}

///|
fn ExtractorCallbacks::classes_to_mask(
  self : Self,
  classes : Map[String, Bool],
) -> @model.ClassData raise @base.Exception {
  let mut mask : @model.ClassData = 0
  for name, enabled in classes {
    if !@model.isValidClassName(name) {
      raise @base.Exception::Exception(
        "Invalid class name \{name} only [a-Z0-9] allowed.",
      )
    }
    if enabled {
      let class_mask = match self.classes_map.get(name) {
        Some(class_mask) => class_mask
        None => {
          let index = self.classes_map.length()
          let max_index = @model.MAX_CLASS_INDEX.to_int()
          if index > max_index {
            raise @base.Exception::Exception(
              "Maximum number of classes is \{max_index + 1}",
            )
          }
          let class_mask = @model.getClassData(index)
          self.classes_map[name] = class_mask
          class_mask
        }
      }
      mask = mask | class_mask
    }
  }
  mask
}

///|
fn lane_string_to_description(
  lane_string : String,
) -> @model.TurnLaneDescription {
  if lane_string.is_empty() {
    return []
  }
  let description = []
  for lane in lane_string.split("|") {
    let mut mask = @model.empty
    for token in lane.split(";") {
      if token.is_empty() {
        continue
      }
      let indicator = match token {
        "none" => @model.none
        "through" => @model.straight
        "sharp_left" => @model.sharp_left
        "left" => @model.left
        "slight_left" => @model.slight_left
        "slight_right" => @model.slight_right
        "right" => @model.right
        "sharp_right" => @model.sharp_right
        "reverse" => @model.uturn
        "merge_to_left" => @model.merge_to_left
        "merge_to_right" => @model.merge_to_right
        _ => {
          @base.Log::new(LogDebug)
          .write("Unsupported lane tag found: \"\{token}\"")
          .flush()
          return []
        }
      }
      mask = mask | indicator
    }
    description.push(if mask == @model.empty { @model.none } else { mask })
  }
  description
}

///|
fn ExtractorCallbacks::lane_description_id(
  self : Self,
  lanes : String,
) -> (@base.LaneDescriptionID, Int32) {
  if lanes.is_empty() {
    return (@base.INVALID_LANE_DESCRIPTIONID, 0)
  }
  let description = lane_string_to_description(lanes)
  let id = self.lane_description_map.concurrent_find_or_add(description)
  (id.to_uint16(), description.length())
}

///|
fn ExtractorCallbacks::name_id(
  self : Self,
  parsed_way : @profile_api.ExtractionWay,
  road_ref : String,
) -> @base.StringViewID {
  let key = (
    parsed_way.name,
    parsed_way.destinations,
    road_ref,
    parsed_way.pronunciation,
    parsed_way.exits,
  )
  if self.string_map.get(key) is Some(id) {
    return id
  }
  let memory = self.external_memory
  // The existing terminal offset starts the new group of five strings.
  let id = (memory.name_offsets.length() - 1).reinterpret_as_uint()
  for
    value in [
      parsed_way.name,
      parsed_way.destinations,
      parsed_way.pronunciation,
      road_ref,
      parsed_way.exits,
    ] {
    for byte in @utf8.encode(value) {
      memory.name_char_data.push(byte)
    }
    memory.name_offsets.push(memory.name_char_data.length())
  }
  self.string_map[key] = id
  id
}

///|
fn ExtractorCallbacks::add_way_edges(
  self : Self,
  nodes : Array[@osmium.NodeRef],
  parsed_way : @profile_api.ExtractionWay,
  annotation : @model.NodeBasedEdgeAnnotation,
  weight : @model.WeightData,
  duration : @model.DurationData,
  lane_count : Byte,
  forward~ : Bool,
  backward~ : Bool,
  split~ : Bool,
) -> Unit {
  let memory = self.external_memory
  let annotation_id = memory.all_edges_annotation_data_list.length()
  memory.all_edges_annotation_data_list.push(annotation)
  let road = parsed_way.road_classification
  let restricted = if forward {
    parsed_way.forward_restricted
  } else {
    parsed_way.backward_restricted
  }
  let source_coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(-2147483648),
    @geo.FixedLatitude(-2147483648),
  )
  @base.for_each_pair(nodes[:], (first, last) => {
    let classification = @model.RoadClassification::with_values(
      road.is_motorway_class() || road.is_ramp_class(),
      road.is_link_class(),
      road.is_low_priority_road_class(),
      road.get_priority(),
      lane_count,
    )
    let flags = @model.NodeBasedEdgeClassification::with_values(
      forward,
      backward,
      split,
      parsed_way.roundabout,
      parsed_way.circular,
      parsed_way.is_startpoint,
      restricted,
      classification,
      parsed_way.highway_turn_classification,
      parsed_way.access_turn_classification,
    )
    let edge = @model.NodeBasedEdgeWithOSM::with_values(
      @base.to_alias(first.ref.reinterpret_as_uint64()),
      @base.to_alias(last.ref.reinterpret_as_uint64()),
      @base.to_alias(0),
      @base.to_alias(0),
      @base.to_alias(0.0),
      @base.GeometryID::default(),
      annotation_id.reinterpret_as_uint(),
      flags,
    )
    memory.all_edges_list.push(
      @model.InternalExtractorEdge::with_edge(
        edge, weight, duration, source_coordinate,
      ),
    )
  })
}

///|
pub fn ExtractorCallbacks::process_way(
  self : Self,
  input_way : @osmium.Way,
  parsed_way : @profile_api.ExtractionWay,
) -> Unit raise @base.Exception {
  let forward_accessible = parsed_way.forward_travel_mode !=
    @model.TRAVEL_MODE_INACCESSIBLE
  let backward_accessible = parsed_way.backward_travel_mode !=
    @model.TRAVEL_MODE_INACCESSIBLE
  if (!forward_accessible || parsed_way.forward_speed <= 0.0) &&
    (!backward_accessible || parsed_way.backward_speed <= 0.0) &&
    parsed_way.duration <= 0.0 {
    return
  }
  if !self.fallback_to_duration &&
    (!forward_accessible || parsed_way.forward_rate <= 0.0) &&
    (!backward_accessible || parsed_way.backward_rate <= 0.0) &&
    parsed_way.weight <= 0.0 {
    return
  }
  let nodes = input_way.nodes
  if nodes.length() <= 1 {
    return
  }
  if input_way.id == 9223372036854775807L {
    @base.Log::new(LogDebug)
    .write("found bogus way with id: \{input_way.id} of size \{nodes.length()}")
    .flush()
    return
  }

  let edge_count = nodes.length() - 1
  fn costs(
    accessible : Bool,
    speed : Double,
    rate : Double,
  ) -> (@model.WeightData, @model.DurationData) {
    if !accessible {
      let zero = @model.ByEdgeOrByMeterValue::new()
      return (zero, zero)
    }
    @base.assertion(
      parsed_way.duration > 0.0 || speed > 0.0,
      "invalid duration or speed",
    )
    let duration = edge_or_meter_value(
      parsed_way.duration,
      speed / 3.6,
      edge_count,
    )
    let weight = if self.fallback_to_duration {
      duration
    } else {
      @base.assertion(
        parsed_way.weight > 0.0 || rate > 0.0,
        "invalid weight or rate",
      )
      edge_or_meter_value(parsed_way.weight, rate, edge_count)
    }
    (weight, duration)
  }
  let (forward_weight, forward_duration) = costs(
    forward_accessible,
    parsed_way.forward_speed,
    parsed_way.forward_rate,
  )
  let (backward_weight, backward_duration) = costs(
    backward_accessible,
    parsed_way.backward_speed,
    parsed_way.backward_rate,
  )

  let forward_classes = self.classes_to_mask(parsed_way.forward_classes)
  let backward_classes = self.classes_to_mask(parsed_way.backward_classes)
  let (forward_lanes, forward_lane_count) = self.lane_description_id(
    parsed_way.turn_lanes_forward,
  )
  let (backward_lanes, backward_lane_count) = self.lane_description_id(
    parsed_way.turn_lanes_backward,
  )
  let deduced_lanes = (forward_lane_count + backward_lane_count).to_byte()
  let lane_count = deduced_lanes.max(
    parsed_way.road_classification.get_number_of_lanes(),
  )
  let forward_name_id = self.name_id(parsed_way, parsed_way.forward_ref)
  let backward_name_id = self.name_id(parsed_way, parsed_way.backward_ref)
  let forward = forward_accessible &&
    (
      parsed_way.forward_speed > 0.0 ||
      parsed_way.forward_rate > 0.0 ||
      parsed_way.duration > 0.0 ||
      parsed_way.weight > 0.0
    )
  let backward = backward_accessible &&
    (
      parsed_way.backward_speed > 0.0 ||
      parsed_way.backward_rate > 0.0 ||
      parsed_way.duration > 0.0 ||
      parsed_way.weight > 0.0
    )
  let split = forward &&
    backward &&
    (
      self.force_split_edges ||
      parsed_way.forward_rate != parsed_way.backward_rate ||
      parsed_way.forward_speed != parsed_way.backward_speed ||
      parsed_way.forward_travel_mode != parsed_way.backward_travel_mode ||
      forward_lanes != backward_lanes ||
      forward_classes != backward_classes ||
      parsed_way.forward_ref != parsed_way.backward_ref
    )

  if forward {
    self.add_way_edges(
      nodes,
      parsed_way,
      {
        string_view_id: forward_name_id,
        lane_description_id: forward_lanes,
        classes: forward_classes,
        travel_mode: parsed_way.forward_travel_mode,
        is_left_hand_driving: parsed_way.is_left_hand_driving,
      },
      forward_weight,
      forward_duration,
      lane_count,
      forward=true,
      backward=backward && !split,
      split~,
    )
  }
  if backward && (!forward || split) {
    self.add_way_edges(
      nodes,
      parsed_way,
      {
        string_view_id: backward_name_id,
        lane_description_id: backward_lanes,
        classes: backward_classes,
        travel_mode: parsed_way.backward_travel_mode,
        is_left_hand_driving: parsed_way.is_left_hand_driving,
      },
      backward_weight,
      backward_duration,
      lane_count,
      forward=false,
      backward=true,
      split~,
    )
  }

  let memory = self.external_memory
  for node in nodes {
    memory.used_node_id_list.push(
      @base.to_alias(node.ref.reinterpret_as_uint64()),
    )
  }
  memory.ways_list.push(@base.to_alias(input_way.id.reinterpret_as_uint64()))
  memory.way_node_id_offsets.push(memory.used_node_id_list.length())
}
