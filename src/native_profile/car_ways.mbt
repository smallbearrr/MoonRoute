// MoonRoute infrastructure, no OSRM source.

///|
fn car_tag(tags : @osmium.TagList, key : String) -> String? {
  match tags.get_value_by_key(key) {
    Some("") => None
    value => value
  }
}

///|
// Ordered key sets use a common tag in either direction, even on one-way roads.
fn car_tag_pair(
  way : @osmium.Way,
  keys : ReadOnlyArray[(String, String, String)],
) -> (String?, String?) {
  let mut forward = None
  let mut backward = None
  for (key, forward_key, backward_key) in keys {
    if forward is None {
      forward = car_tag(way.tags, forward_key)
    }
    if backward is None {
      backward = car_tag(way.tags, backward_key)
    }
    if forward is None || backward is None {
      let common = car_tag(way.tags, key)
      if forward is None {
        forward = common
      }
      if backward is None {
        backward = common
      }
    }
    if forward is Some(_) && backward is Some(_) {
      break
    }
  }
  (forward, backward)
}

///|
fn car_dimensions(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
) -> Unit {
  let (height_f, height_b) = car_tag_pair(way, [
    (
      "maxheight:physical", "maxheight:physical:forward", "maxheight:physical:backward",
    ),
    ("maxheight", "maxheight:forward", "maxheight:backward"),
  ])
  let (width_f, width_b) = car_tag_pair(way, [
    (
      "maxwidth:physical", "maxwidth:physical:forward", "maxwidth:physical:backward",
    ),
    ("maxwidth", "maxwidth:forward", "maxwidth:backward"),
    ("width", "width:forward", "width:backward"),
    ("est_width", "est_width:forward", "est_width:backward"),
  ])
  let (length_f, length_b) = car_tag_pair(way, [
    ("maxlength", "maxlength:forward", "maxlength:backward"),
  ])
  let (weight_f, weight_b) = car_tag_pair(way, [
    ("maxweightrating", "maxweightrating:forward", "maxweightrating:backward"),
    ("maxweight", "maxweight:forward", "maxweight:backward"),
  ])
  if height_f.bind(parse_meters).unwrap_or(4.5) < 2.0 ||
    width_f.bind(parse_meters).unwrap_or(3.0) <= 1.9 ||
    length_f.bind(parse_meters).unwrap_or(4.8) < 4.8 ||
    weight_f.bind(parse_weight).unwrap_or(2000.0) < 2000.0 {
    result.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
  if height_b.bind(parse_meters).unwrap_or(4.5) < 2.0 ||
    width_b.bind(parse_meters).unwrap_or(3.0) <= 1.9 ||
    length_b.bind(parse_meters).unwrap_or(4.8) < 4.8 ||
    weight_b.bind(parse_weight).unwrap_or(2000.0) < 2000.0 {
    result.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
}

///|
fn car_access(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  highway : String?,
) -> (String?, String?) {
  let (forward, backward) = car_tag_pair(way, [
    ("motorcar", "motorcar:forward", "motorcar:backward"),
    ("motor_vehicle", "motor_vehicle:forward", "motor_vehicle:backward"),
    ("vehicle", "vehicle:forward", "vehicle:backward"),
    ("access", "access:forward", "access:backward"),
  ])
  let forward = resolve_access(forward)
  let backward = resolve_access(backward)
  if highway.bind(speed_for_highway) is Some(_) {
    result.forward_restricted = is_restricted(forward)
    result.backward_restricted = is_restricted(backward)
  }
  if is_blacklisted(forward) && !result.forward_restricted {
    result.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
  if is_blacklisted(backward) && !result.backward_restricted {
    result.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
  (forward, backward)
}

///|
fn car_duration(way : @osmium.Way) -> Double? {
  if car_tag(way.tags, "duration") is Some(raw) &&
    @profile_api.durationIsValid(raw) {
    Some(@profile_api.parseDuration(raw).to_double().max(1.0))
  } else {
    None
  }
}

///|
fn all_hov_lanes(value : String?) -> Bool {
  guard value is Some(lanes) else { return false }
  for lane in lanes.split("|") {
    if lane != "designated" {
      return false
    }
  }
  true
}

///|
fn car_base_speed(
  result : @profile_api.ExtractionWay,
  highway : String?,
  forward_access : String?,
  backward_access : String?,
) -> Bool {
  if result.forward_speed != -1.0 {
    return true
  }
  if highway.bind(speed_for_highway) is Some(speed) {
    result.forward_speed = speed
    result.backward_speed = speed
  } else {
    if forward_access is Some(_) && !is_blacklisted(forward_access) {
      result.forward_speed = 10.0
    } else if forward_access is None && backward_access is Some(_) {
      result.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
    }
    if backward_access is Some(_) && !is_blacklisted(backward_access) {
      result.backward_speed = 10.0
    } else if backward_access is None && forward_access is Some(_) {
      result.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
    }
  }
  result.forward_speed != -1.0 ||
  result.backward_speed != -1.0 ||
  result.duration > 0.0
}

///|
fn car_surface_and_speed(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
) -> Unit {
  let (forward, backward) = car_tag_pair(way, [
    (
      "maxspeed:advisory", "maxspeed:advisory:forward", "maxspeed:advisory:backward",
    ),
    ("maxspeed", "maxspeed:forward", "maxspeed:backward"),
    ("source:maxspeed", "source:maxspeed:forward", "source:maxspeed:backward"),
    ("maxspeed:type", "maxspeed:type:forward", "maxspeed:type:backward"),
  ])
  if forward.bind(parse_maxspeed) is Some(speed) && speed > 0.0 {
    result.forward_speed = speed * 0.8
  }
  if backward.bind(parse_maxspeed) is Some(speed) && speed > 0.0 {
    result.backward_speed = speed * 0.8
  }
  for
    cap in [
      car_tag(way.tags, "surface").bind(surface_speed),
      car_tag(way.tags, "tracktype").bind(track_speed),
      car_tag(way.tags, "smoothness").bind(smoothness_speed),
    ] {
    if cap is Some(speed) {
      result.forward_speed = speed.min(result.forward_speed)
      result.backward_speed = speed.min(result.backward_speed)
    }
  }
}

///|
fn evaluate_way(
  way : @osmium.Way,
  _properties : @model.ProfileProperties,
  driving_side_index~ : @extractor_main.DrivingSideIndex = @extractor_main.DrivingSideIndex::new(
    @extractor_main.Off,
  ),
) -> @profile_api.ExtractionWay raise {
  let result = @profile_api.ExtractionWay::new()
  let highway = car_tag(way.tags, "highway")
  let bridge = car_tag(way.tags, "bridge")
  let route = car_tag(way.tags, "route")
  if highway is None && route is None {
    return result
  }

  result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  result.backward_travel_mode = @model.TRAVEL_MODE_DRIVING
  if blocked_way(way, highway) {
    return result
  }

  car_dimensions(way, result)
  let (forward_access, backward_access) = car_access(way, result, highway)
  if result.forward_travel_mode == @model.TRAVEL_MODE_INACCESSIBLE &&
    result.backward_travel_mode == @model.TRAVEL_MODE_INACCESSIBLE {
    return result
  }

  let (forward_oneway, reverse_oneway, oneway) = setup_oneway(way, highway)
  if forward_oneway {
    result.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
  if reverse_oneway {
    result.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
  }
  if forward_oneway || reverse_oneway {
    result.set_destinations(
      Some(
        @profile_api.canonicalizeStringList(
          destination_value(way, forward_oneway),
          ",",
        ),
      ),
    )
  }
  if route is Some("ferry" | "shuttle_train") {
    let speed = if route == Some("ferry") { 5.0 } else { 10.0 }
    if car_duration(way) is Some(duration) {
      result.duration = duration
    }
    result.forward_travel_mode = @model.TRAVEL_MODE_FERRY
    result.backward_travel_mode = @model.TRAVEL_MODE_FERRY
    result.forward_speed = speed
    result.backward_speed = speed
  }
  // The capacity tag is a string and therefore never equals the numeric zero.
  if bridge == Some("movable") {
    result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
    result.backward_travel_mode = @model.TRAVEL_MODE_DRIVING
    if car_duration(way) is Some(duration) {
      result.duration = duration
    } else {
      result.forward_speed = 5.0
      result.backward_speed = 5.0
    }
  }
  if car_tag(way.tags, "service") == Some("emergency_access") {
    result.forward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
    result.backward_travel_mode = @model.TRAVEL_MODE_INACCESSIBLE
    return result
  }
  let hov = car_tag(way.tags, "hov") == Some("designated")
  result.forward_restricted = result.forward_restricted ||
    hov ||
    all_hov_lanes(
      directional_tag(way, "hov:lanes", true, forward_oneway, reverse_oneway),
    )
  result.backward_restricted = result.backward_restricted ||
    hov ||
    all_hov_lanes(
      directional_tag(way, "hov:lanes", false, forward_oneway, reverse_oneway),
    )

  if !car_base_speed(result, highway, forward_access, backward_access) {
    return result
  }
  car_surface_and_speed(way, result)
  car_penalties(way, result, oneway)
  set_way_classes(way, result, forward_oneway, reverse_oneway)
  car_turn_lanes(way, result, forward_oneway, reverse_oneway)
  result.road_classification = road_classification(
    highway.unwrap_or(""),
    classification_lanes(way),
  )
  result.roundabout = car_tag(way.tags, "junction") == Some("roundabout")
  result.circular = car_tag(way.tags, "junction") == Some("circular")
  result.is_startpoint = (
      result.forward_travel_mode == @model.TRAVEL_MODE_DRIVING ||
      result.backward_travel_mode == @model.TRAVEL_MODE_DRIVING
    ) &&
    !(highway == Some("service") && forward_access == Some("private"))
  match car_tag(way.tags, "driving_side") {
    Some("left") => result.is_left_hand_driving = true
    Some("right") => result.is_left_hand_driving = false
    _ => {
      let nodes = way.nodes.map(node => {
        @extractor_main.WayNode::new(
          if node.location.valid() {
            Some(
              (
                node.location.lat_without_check(),
                node.location.lon_without_check(),
              ),
            )
          } else {
            None
          },
        )
      })
      result.is_left_hand_driving = driving_side_index
        .is_left_hand_traffic(@extractor_main.DrivingWay::new(nodes))
        .unwrap_or(false)
    }
  }
  car_names(way, result, highway.unwrap_or(""))
  // Standard setup uses routability and leaves both turn classification tables
  // empty. The distance weight and custom turn classes make no assignments.
  // Cardinal directions are disabled, so route relations do not rewrite refs.
  result
}
