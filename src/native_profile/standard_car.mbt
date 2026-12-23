// MoonRoute infrastructure, no OSRM source.

///|
pub struct NativeCarEnvironment {
  state : @profile_api.ScriptingEnvironmentState
  properties : @model.ProfileProperties
  driving_side_index : @extractor_main.DrivingSideIndex
}

///|
pub fn NativeCarEnvironment::new(
  driving_side_index~ : @extractor_main.DrivingSideIndex = @extractor_main.DrivingSideIndex::new(
    @extractor_main.Off,
  ),
) -> NativeCarEnvironment {
  let properties = @model.ProfileProperties::new()
  properties.set_max_speed_for_map_matching(50.0)
  properties.set_weight_name("routability")
  properties.set_uturn_penalty(20.0)
  properties.continue_straight_at_waypoint = true
  properties.use_turn_restrictions = true
  // The setup key is process_call_tagless_node. The host reads
  // call_tagless_node_function, so this profile keeps the host default.
  {
    state: @profile_api.ScriptingEnvironmentState::new(),
    properties,
    driving_side_index,
  }
}

///|
fn access_priority(value : String) -> Int32 {
  if value
    is ("yes"
    | "motorcar"
    | "motor_vehicle"
    | "vehicle"
    | "permissive"
    | "designated"
    | "hov") {
    3
  } else if value
    is ("private"
    | "delivery"
    | "destination"
    | "customers"
    | "permit"
    | "residents"
    | "unknown") {
    2
  } else if value
    is ("no"
    | "agricultural"
    | "forestry"
    | "emergency"
    | "psv"
    | "taxi"
    | "share_taxi"
    | "minibus"
    | "bus"
    | "foot"
    | "emergency_vehicle"
    | "restricted"
    | "military"
    | "official") {
    1
  } else {
    0
  }
}

///|
fn resolve_access(value : String?) -> String? {
  let raw = match value {
    Some(raw) => raw
    None => return None
  }
  if !raw.contains(";") {
    return Some(raw)
  }
  let mut best = ""
  let mut best_priority = -1
  for part in raw.split(";") {
    if part.is_empty() {
      continue
    }
    let trimmed = part.trim(chars=" \t\n\r\x0b\x0c").to_owned()
    let priority = access_priority(trimmed)
    if priority > best_priority {
      best = trimmed
      best_priority = priority
    }
  }
  Some(if best_priority < 0 { raw } else { best })
}

///|

///|
fn first_tag(node : @osmium.Node, keys : Array[String]) -> String? {
  for key in keys {
    if car_tag(node.tags, key) is Some(value) {
      return Some(value)
    }
  }
  None
}

///|
fn ascii_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn leading_digits(value : StringView) -> Int32 {
  let mut stop = 0
  while stop < value.length() && ascii_digit(value[stop]) {
    stop += 1
  }
  stop
}

///|
fn parse_car_number(value : StringView) -> Double? {
  match @syntax.parse_number(@utf8.encode(value)) {
    Some(@syntax.Int(n)) => Some(n.to_double())
    Some(@syntax.Float(n)) => Some(n)
    None => None
  }
}

///|
fn parse_measurement(value : String) -> Double? {
  let mut start = 0
  while start < value.length() && !ascii_digit(value[start]) {
    start += 1
  }
  let mut stop = start + leading_digits(value[start:])
  if stop == start {
    return None
  }
  if stop < value.length() && (value[stop] == '.' || value[stop] == ',') {
    stop += 1 + leading_digits(value[stop + 1:])
  }
  parse_car_number(
    value[start:stop].to_owned().replace_all(old=",", new=".")[:],
  )
}

///|
fn parse_meters(value : String) -> Double? {
  guard parse_measurement(value) is Some(meters) else { return None }
  if value[:].split_once("'") is Some((_, rest)) {
    let mut pos = 0
    while pos < rest.length() && !ascii_digit(rest[pos]) {
      pos += 1
    }
    let inches = parse_car_number(rest[pos:pos + leading_digits(rest[pos:])]).unwrap_or(
      0.0,
    )
    Some((meters * 12.0 + inches) * 0.0254)
  } else {
    Some(meters)
  }
}

///|
fn parse_weight(value : String) -> Double? {
  parse_measurement(value).map(number => {
    if value.contains("lbs") {
      number * 0.45359237
    } else if value.contains("kg") {
      number
    } else {
      number * 1000.0
    }
  })
}

///|
fn parse_speed(value : String) -> Double? {
  let number = parse_car_number(value[:leading_digits(value[:])])
  if value.contains("mph") || value.contains("mp/h") {
    number.map(speed => speed * 1.609)
  } else {
    number
  }
}

///|
fn maxspeed_fallback(value : String) -> Double? {
  let lower = value.to_lower()
  let exact = match lower {
    "at:rural" => Some(100.0)
    "at:trunk" => Some(100.0)
    "ar:urban" => Some(40.0)
    "ar:rural" => Some(110.0)
    "be:motorway" => Some(120.0)
    "be-bru:rural" => Some(70.0)
    "be-bru:urban" => Some(30.0)
    "be-vlg:rural" => Some(70.0)
    "bg:motorway" => Some(140.0)
    "by:urban" => Some(60.0)
    "by:motorway" => Some(110.0)
    "ca-on:rural" => Some(80.0)
    "ch:rural" => Some(80.0)
    "ch:trunk" => Some(100.0)
    "ch:motorway" => Some(120.0)
    "de:living_street" => Some(7.0)
    "de:rural" => Some(100.0)
    "de:motorway" => Some(0.0)
    "dk:rural" => Some(80.0)
    "es:trunk" => Some(90.0)
    "fr:rural" => Some(80.0)
    "gb:nsl_single" | "uk:nsl_single" => Some(96.54)
    "gb:nsl_dual" | "uk:nsl_dual" => Some(112.63)
    "gb:motorway" | "uk:motorway" => Some(112.63)
    "lv:living_street" => Some(20.0)
    "nl:rural" => Some(80.0)
    "nl:trunk" => Some(100.0)
    "no:rural" => Some(80.0)
    "no:motorway" => Some(110.0)
    "ph:urban" => Some(40.0)
    "ph:rural" => Some(80.0)
    "ph:motorway" => Some(100.0)
    "pl:rural" => Some(100.0)
    "pl:expressway" => Some(120.0)
    "pl:motorway" => Some(140.0)
    "ro:trunk" => Some(100.0)
    "ru:living_street" => Some(20.0)
    "ru:urban" => Some(60.0)
    "ru:motorway" => Some(110.0)
    "za:urban" => Some(60.0)
    "za:rural" => Some(100.0)
    "none" => Some(140.0)
    _ => None
  }
  match exact {
    Some(_) => exact
    None => {
      let alpha = (c : UInt16) => c >= 'a' && c <= 'z'
      for i in 2..<lower.length() {
        if lower[i] == ':' &&
          alpha(lower[i - 1]) &&
          alpha(lower[i - 2]) &&
          i + 1 < lower.length() &&
          alpha(lower[i + 1]) {
          let mut end = i + 2
          while end < lower.length() && alpha(lower[end]) {
            end += 1
          }
          return match lower[i + 1:end] {
            "urban" => Some(50.0)
            "rural" => Some(90.0)
            "trunk" => Some(110.0)
            "motorway" => Some(130.0)
            _ => None
          }
        }
      }
      None
    }
  }
}

///|
fn parse_maxspeed(value : String) -> Double? {
  match parse_speed(value) {
    Some(speed) => Some(speed)
    None => maxspeed_fallback(value)
  }
}

///|
fn first_value(values : Array[String?]) -> String? {
  for value in values {
    match value {
      Some(_) => return value
      None => ()
    }
  }
  None
}

///|
fn destination_tag(way : @osmium.Way, forward : Bool, key : String) -> String? {
  let directional = if forward { key + ":forward" } else { key + ":backward" }
  match car_tag(way.tags, directional) {
    Some(value) => Some(value.replace_all(old=";", new=", "))
    None =>
      car_tag(way.tags, key).map(value => value.replace_all(old=";", new=", "))
  }
}

///|
fn destination_value(way : @osmium.Way, forward : Bool) -> String {
  let reference = destination_tag(way, forward, "destination:ref")
  let destination = destination_tag(way, forward, "destination")
  let street = destination_tag(way, forward, "destination:street")
  match (reference, destination) {
    (Some(reference), Some(destination)) => reference + ": " + destination
    (Some(reference), None) => reference
    (None, Some(destination)) => destination
    (None, None) => street.unwrap_or("")
  }
}

///|
fn directional_tag(
  way : @osmium.Way,
  key : String,
  forward : Bool,
  forward_oneway : Bool,
  reverse_oneway : Bool,
) -> String? {
  let suffix = if forward { ":forward" } else { ":backward" }
  match car_tag(way.tags, key + suffix) {
    Some(value) => Some(value)
    None => {
      let common = car_tag(way.tags, key)
      if forward_oneway {
        if forward {
          common
        } else {
          None
        }
      } else if reverse_oneway {
        if forward {
          None
        } else {
          common
        }
      } else {
        common
      }
    }
  }
}

///|
fn prefixed_tag(way : @osmium.Way, key : String) -> String? {
  for restriction in ["motorcar", "motor_vehicle", "vehicle"] {
    match car_tag(way.tags, key + ":" + restriction) {
      Some(value) => return Some(value)
      None => ()
    }
  }
  None
}

///|
fn is_blacklisted(value : String?) -> Bool {
  match value {
    Some(value) =>
      value
      is ("no"
      | "agricultural"
      | "forestry"
      | "emergency"
      | "psv"
      | "taxi"
      | "share_taxi"
      | "minibus"
      | "bus"
      | "foot"
      | "emergency_vehicle"
      | "restricted"
      | "military"
      | "official"
      | "customers"
      | "private"
      | "delivery"
      | "destination"
      | "permit"
      | "residents")
    None => false
  }
}

///|
fn is_restricted(value : String?) -> Bool {
  match value {
    Some(value) =>
      value
      is ("private"
      | "delivery"
      | "destination"
      | "customers"
      | "permit"
      | "residents"
      | "unknown")
    None => false
  }
}

///|
fn speed_for_highway(highway : String) -> Double? {
  match highway {
    "motorway" => Some(90.0)
    "motorway_link" => Some(45.0)
    "trunk" => Some(85.0)
    "trunk_link" => Some(40.0)
    "primary" => Some(65.0)
    "primary_link" => Some(30.0)
    "secondary" => Some(55.0)
    "secondary_link" => Some(25.0)
    "tertiary" => Some(40.0)
    "tertiary_link" => Some(20.0)
    "unclassified" | "residential" => Some(25.0)
    "living_street" => Some(10.0)
    "service" => Some(15.0)
    "winter_road" => Some(20.0)
    "ice_road" => Some(15.0)
    _ => None
  }
}

///|
fn surface_speed(surface : String) -> Double? {
  match surface {
    "cement" | "compacted" | "fine_gravel" => Some(80.0)
    "paving_stones" | "metal" | "bricks" => Some(60.0)
    "grass"
    | "wood"
    | "sett"
    | "grass_paver"
    | "gravel"
    | "unpaved"
    | "ground"
    | "dirt"
    | "pebblestone"
    | "tartan" => Some(40.0)
    "cobblestone" | "clay" => Some(30.0)
    "earth" | "stone" | "rocky" | "sand" => Some(20.0)
    "laterite" => Some(15.0)
    "mud" => Some(10.0)
    "ice" => Some(20.0)
    "snow" => Some(30.0)
    _ => None
  }
}

///|
fn track_speed(track : String) -> Double? {
  match track {
    "grade1" => Some(60.0)
    "grade2" => Some(40.0)
    "grade3" => Some(30.0)
    "grade4" => Some(25.0)
    "grade5" => Some(20.0)
    _ => None
  }
}

///|
fn smoothness_speed(smoothness : String) -> Double? {
  match smoothness {
    "intermediate" => Some(80.0)
    "bad" => Some(40.0)
    "very_bad" => Some(20.0)
    "horrible" => Some(10.0)
    "very_horrible" => Some(5.0)
    "impassable" => Some(0.0)
    _ => None
  }
}

///|
fn road_classification(
  highway : String,
  lanes : Byte,
) -> @model.RoadClassification {
  let (motorway, link, priority) = match highway {
    "motorway" => (true, false, @model.MOTORWAY)
    "motorway_link" => (true, true, @model.MOTORWAY_LINK)
    "trunk" => (true, false, @model.TRUNK)
    "trunk_link" => (true, true, @model.TRUNK_LINK)
    "primary" => (false, false, @model.PRIMARY)
    "primary_link" => (false, true, @model.PRIMARY_LINK)
    "secondary" => (false, false, @model.SECONDARY)
    "secondary_link" => (false, true, @model.SECONDARY_LINK)
    "tertiary" => (false, false, @model.TERTIARY)
    "tertiary_link" => (false, true, @model.TERTIARY_LINK)
    "residential" => (false, false, @model.MAIN_RESIDENTIAL)
    "living_street" => (false, false, @model.SIDE_RESIDENTIAL)
    "unclassified" => (false, false, @model.UNCLASSIFIED)
    "service" => (false, false, @model.ALLEY)
    "track" | "path" => (false, false, @model.BIKE_PATH)
    "footway" | "pedestrian" | "steps" => (false, false, @model.FOOT_PATH)
    _ => (false, false, @model.CONNECTIVITY)
  }
  let is_road_type = speed_for_highway(highway) is Some(_) &&
    !(highway is ("service" | "ice_road" | "winter_road"))
  @model.RoadClassification::with_values(
    motorway,
    link,
    !is_road_type,
    priority,
    lanes,
  )
}

///|
fn obstacle_direction(value : String?) -> @osm_ext.Direction {
  match value {
    Some("forward") => @osm_ext.Direction::Forward
    Some("backward") => @osm_ext.Direction::Backward
    Some("both") => @osm_ext.Direction::Both
    _ => @osm_ext.Direction::None
  }
}

///|
fn add_node_obstacles(
  node : @osmium.Node,
  map : @osm_ext.ObstacleMap,
  output : Array[(Int64, @osm_ext.Obstacle)]?,
) -> Unit {
  let add = (obstacle : @osm_ext.Obstacle) => {
    match output {
      Some(values) => values.push((node.id, obstacle))
      None =>
        map.emplace_osm(
          @base.to_alias(node.id.reinterpret_as_uint64()),
          obstacle,
        )
    }
  }
  let access = resolve_access(
    first_tag(node, ["motorcar", "motor_vehicle", "vehicle", "access"]),
  )
  if access is Some(value) &&
    is_blacklisted(Some(value)) &&
    !is_restricted(Some(value)) {
    add(@osm_ext.Obstacle::new(@osm_ext.Type::Barrier))
  } else if access is None {
    match car_tag(node.tags, "barrier") {
      Some(barrier) => {
        let whitelist = barrier
          is ("cattle_grid"
          | "border_control"
          | "toll_booth"
          | "sally_port"
          | "no"
          | "entrance"
          | "height_restrictor"
          | "arch")
        let gate = barrier is ("gate" | "lift_gate")
        let rising = car_tag(node.tags, "bollard") == Some("rising")
        let kerb = car_tag(node.tags, "kerb")
        let flat_kerb = kerb is Some("lowered" | "flush")
        let crossing_kerb = barrier == "kerb" &&
          car_tag(node.tags, "highway") == Some("crossing")
        let sensory = car_tag(node.tags, "sensory")
        let audible_fence = barrier == "fence" &&
          sensory is Some("audible" | "audio")
        let restricted_by_height = barrier == "height_restrictor" &&
          car_tag(node.tags, "maxheight") is Some(value) &&
          parse_meters(value) is Some(measure) &&
          measure < 2.0
        if (
            !whitelist &&
            !gate &&
            !rising &&
            !flat_kerb &&
            !crossing_kerb &&
            !audible_fence
          ) ||
          restricted_by_height {
          add(@osm_ext.Obstacle::new(@osm_ext.Type::Barrier))
        }
        if gate {
          add(
            @osm_ext.Obstacle::new(
              @osm_ext.Type::Gate,
              direction=@osm_ext.Direction::Both,
              duration=60.0,
              weight=0.0,
            ),
          )
        }
      }
      None => ()
    }
  }
  if car_tag(node.tags, "highway") is Some(highway) {
    for (name, kind) in @osm_ext.enum_type_initializer_list {
      if name != highway || kind == @osm_ext.Type::Barrier {
        continue
      }
      let kind = if kind == @osm_ext.Type::Stop &&
        car_tag(node.tags, "stop") == Some("minor") {
        @osm_ext.Type::StopMinor
      } else {
        kind
      }
      let obstacle_direction_value = if highway == "traffic_signals" {
        obstacle_direction(
          first_value([
            car_tag(node.tags, "traffic_signals:direction"),
            car_tag(node.tags, "direction"),
          ]),
        )
      } else {
        obstacle_direction(car_tag(node.tags, "direction"))
      }
      let obstacle_duration = match kind {
        @osm_ext.Type::TrafficSignals => 2.0
        @osm_ext.Type::Stop => 2.0
        @osm_ext.Type::StopMinor => if highway == "stop" { 2.0 } else { 0.0 }
        @osm_ext.Type::GiveWay => 1.0
        _ => 0.0
      }
      add(
        @osm_ext.Obstacle::new(
          kind,
          direction=obstacle_direction_value,
          duration=Float::from_double(obstacle_duration),
          weight=0.0,
        ),
      )
      break
    }
  }
}

///|
fn blocked_way(way : @osmium.Way, highway : String?) -> Bool {
  if car_tag(way.tags, "area") == Some("yes") ||
    highway == Some("steps") ||
    highway == Some("construction") ||
    car_tag(way.tags, "railway") == Some("construction") ||
    highway
    is Some("area" | "reversible" | "impassable" | "hov_lanes" | "proposed") ||
    car_tag(way.tags, "impassable") == Some("yes") ||
    car_tag(way.tags, "status") == Some("impassable") ||
    car_tag(way.tags, "oneway") == Some("reversible") ||
    (
      car_tag(way.tags, "proposed") is Some(_) &&
      (highway is None || highway == Some("proposed"))
    ) {
    return true
  }
  if car_tag(way.tags, "construction") is Some(value) &&
    !(value is ("no" | "widening" | "minor")) {
    return true
  }
  false
}

///|
fn setup_oneway(way : @osmium.Way, highway : String?) -> (Bool, Bool, String?) {
  let raw = match prefixed_tag(way, "oneway") {
    Some(value) => Some(value)
    None => car_tag(way.tags, "oneway")
  }
  let implied = highway == Some("motorway") ||
    car_tag(way.tags, "junction") is Some("roundabout" | "circular")
  match raw {
    Some("-1") => (false, true, raw)
    Some("yes" | "1" | "true") => (true, false, raw)
    _ => (implied && raw != Some("no"), false, raw)
  }
}

///|
fn set_way_classes(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  forward_oneway : Bool,
  reverse_oneway : Bool,
) -> Unit {
  if car_tag(way.tags, "tunnel") is Some(tunnel) && tunnel != "no" {
    result.forward_classes["tunnel"] = true
    result.backward_classes["tunnel"] = true
  }
  if directional_tag(way, "toll", true, forward_oneway, reverse_oneway) ==
    Some("yes") {
    result.forward_classes["toll"] = true
  }
  if directional_tag(way, "toll", false, forward_oneway, reverse_oneway) ==
    Some("yes") {
    result.backward_classes["toll"] = true
  }
  if directional_tag(way, "route", true, forward_oneway, reverse_oneway) ==
    Some("ferry") {
    result.forward_classes["ferry"] = true
  }
  if directional_tag(way, "route", false, forward_oneway, reverse_oneway) ==
    Some("ferry") {
    result.backward_classes["ferry"] = true
  }
  if result.forward_restricted {
    result.forward_classes["restricted"] = true
  }
  if result.backward_restricted {
    result.backward_classes["restricted"] = true
  }
  if car_tag(way.tags, "highway") is Some("motorway" | "motorway_link") {
    result.forward_classes["motorway"] = true
    result.backward_classes["motorway"] = true
  }
}

///|
fn evaluate_node(
  node : @osmium.Node,
  map : @osm_ext.ObstacleMap,
  output : Array[(Int64, @osm_ext.Obstacle)]?,
) -> Unit {
  add_node_obstacles(node, map, output)
}

///|
fn NativeCarEnvironment::process_turn_impl(
  self : NativeCarEnvironment,
  turn : @profile_api.ExtractionTurn,
) -> Unit raise {
  let turn_bias = if turn.is_left_hand_driving { 1.0 / 1.075 } else { 1.075 }
  let obstacles = self.state.obstacle_map.get(turn.from, turn.via) catch {
    @base.Exception::Exception(message) => {
      @base.UnbufferedLog::new(@base.LogError).write(message).flush()
      raise @base.exception("Lua error (see stderr for traceback)")
    }
  }
  for obstacle in obstacles {
    if obstacle.kind == @osm_ext.Type::StopMinor &&
      turn.target_speed <= turn.source_speed &&
      !turn.roads_on_the_right.any(road => road.speed > turn.source_speed) &&
      !turn.roads_on_the_left.any(road => road.speed > turn.source_speed) {
      continue
    }
    if turn.number_of_roads == 2 &&
      obstacle.kind == @osm_ext.Type::Stop &&
      obstacle.direction == @osm_ext.Direction::None &&
      turn.source_road.distance < 20.0 &&
      turn.target_road.distance > 20.0 {
      continue
    }
    turn.duration += obstacle.duration.to_double()
  }
  if turn.number_of_roads > 2 ||
    turn.source_mode != turn.target_mode ||
    turn.is_u_turn {
    if turn.angle >= 0.0 {
      turn.duration += 7.5 /
        (
          1.0 +
          @math.exp(-(13.0 / turn_bias * turn.angle / 180.0 - 6.5 * turn_bias))
        )
    } else {
      turn.duration += 7.5 /
        (
          1.0 +
          @math.exp(-(13.0 * turn_bias * -turn.angle / 180.0 - 6.5 / turn_bias))
        )
    }
    let crosses_oncoming = if turn.is_left_hand_driving {
      turn.angle > 0.0
    } else {
      turn.angle < 0.0
    }
    if crosses_oncoming &&
      !turn.is_u_turn &&
      turn.number_of_roads > 2 &&
      !turn.source_is_roundabout &&
      !turn.target_is_roundabout {
      let sharpness = 1.0 /
        (1.0 + @math.exp(-(13.0 * turn.angle.abs() / 180.0 - 3.25)))
      turn.duration += 2.0 * sharpness
    }
    if turn.is_u_turn {
      turn.duration += self.properties.get_uturn_penalty()
    }
  }
  turn.weight = turn.duration
  if self.properties.get_weight_name() == "routability" &&
    !turn.source_restricted &&
    turn.target_restricted {
    turn.weight = self.properties.get_max_turn_weight()
  }
  let maximum = self.properties.get_max_turn_weight()
  if maximum < turn.weight {
    turn.weight = maximum
  }
  let lower_bound = -@base.from_alias(@base.maximal_turn_penalty)
    .to_int()
    .to_double() /
    10.0
  if turn.duration < lower_bound {
    turn.duration = lower_bound
  }
}

///|
pub fn NativeCarEnvironment::block_profile(
  self : NativeCarEnvironment,
) -> @extractor_main.BlockProfile {
  let properties = self.properties
  @extractor_main.BlockProfile::new(buffer => {
    let ways = []
    let obstacles = []
    for item in buffer.iter() {
      match item {
        Node(node) =>
          evaluate_node(node, self.state.obstacle_map, Some(obstacles))
        Way(way) =>
          ways.push(
            evaluate_way(
              way,
              properties,
              driving_side_index=self.driving_side_index,
            ),
          )
        _ => ()
      }
    }
    (ways, obstacles)
  })
}

///|
pub fn NativeCarEnvironment::process_elements(
  self : NativeCarEnvironment,
  results : @profile_api.ScriptingResults,
  restriction_parser : @profile_api.RestrictionParser,
  maneuver_override_parser : @profile_api.ManeuverOverrideRelationParser,
) -> Unit raise {
  guard results.osmium_buffer is Some(buffer) else {
    raise @base.exception("Scripting results require an input buffer")
  }
  let empty_node_result = @profile_api.ExtractionNode::new()
  for item in buffer.iter() {
    match item {
      Node(node) => {
        evaluate_node(node, self.state.obstacle_map, None)
        results.resulting_nodes.push((node, empty_node_result))
      }
      Way(way) =>
        results.resulting_ways.push(
          (
            way,
            evaluate_way(
              way,
              self.properties,
              driving_side_index=self.driving_side_index,
            ),
          ),
        )
      Relation(relation) => {
        let restrictions = restriction_parser.try_parse(relation)
        if !restrictions.is_empty() {
          results.resulting_restrictions.append(restrictions)
        } else if maneuver_override_parser.try_parse(relation) is Some(maneuver) {
          results.resulting_maneuver_overrides.push(maneuver)
        }
      }
      _ => ()
    }
  }
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn state(
  self,
) {
  self.state
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_profile_properties(
  self,
) {
  self.properties
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_class_names(
  _,
) {
  ["toll", "motorway", "ferry", "restricted", "tunnel"]
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_excludable_classes(
  _,
) {
  [["toll"], ["motorway"], ["ferry"]]
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_name_suffix_list(
  _,
) {
  [
    "N", "NE", "E", "SE", "S", "SW", "W", "NW", "North", "South", "West", "East",
    "Nor", "Sou", "We", "Ea",
  ]
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_restrictions(
  _,
) {
  ["motorcar", "motor_vehicle", "vehicle"]
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn get_relations(
  _,
) {
  ["route"]
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn process_turn(
  self,
  turn,
) {
  self.process_turn_impl(turn)
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn process_segment(
  _,
  _,
) {
  ()
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn process_relation(
  _,
  _,
) {
  ()
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn process_elements(
  self,
  results,
  restriction_parser,
  maneuver_override_parser,
) {
  self.process_elements(results, restriction_parser, maneuver_override_parser)
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn has_location_dependent_data(
  _,
) {
  false
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn needs_way_locations(
  self,
) {
  self.driving_side_index.needs_way_lookups()
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn observes_nodes_for_driving_side(
  self,
) {
  self.driving_side_index.observes_nodes()
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn observe_nodes_for_driving_side(
  self,
  buffer,
) {
  if self.driving_side_index.observes_nodes() {
    self.driving_side_index.observe_nodes(
      buffer
      .nodes()
      .map(node => {
        if node.location.valid() {
          Some(
            (
              node.location.lat_without_check(),
              node.location.lon_without_check(),
            ),
          )
        } else {
          None
        }
      }),
    )
  }
}

///|
pub impl @profile_api.ScriptingEnvironment for NativeCarEnvironment with fn turn_processing_is_pure(
  _,
) {
  true
}
