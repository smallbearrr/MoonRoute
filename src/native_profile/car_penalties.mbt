// MoonRoute infrastructure, no OSRM source.

///|
fn car_penalties(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  oneway : String?,
) -> Unit {
  let lanes = car_tag(way.tags, "lanes").bind(value => {
    parse_car_number(value[:leading_digits(value[:])])
  })
  let bidirectional = result.forward_travel_mode !=
    @model.TRAVEL_MODE_INACCESSIBLE &&
    result.backward_travel_mode != @model.TRAVEL_MODE_INACCESSIBLE
  let mut service_penalty = 1.0
  match car_tag(way.tags, "service") {
    Some(
      "alley"
      | "parking"
      | "parking_aisle"
      | "driveway"
      | "drive-through"
      | "drive-thru",
    ) => service_penalty = 0.5
    _ => ()
  }
  let mut width_penalty = 1.0
  if bidirectional {
    if car_tag(way.tags, "lane_markings") == Some("no") {
      width_penalty = width_penalty.min(0.75)
    }
    match car_tag(way.tags, "width").bind(parse_meters) {
      Some(width) if width <= 3.0 => width_penalty = 0.5
      Some(width) if width < 4.0 => width_penalty = 0.6
      Some(width) if width < 5.0 => width_penalty = 0.75
      Some(width) if width < 6.0 => width_penalty = 0.8
      _ => ()
    }
    if lanes is Some(count) && count <= 1.0 {
      width_penalty = width_penalty.min(0.5)
    }
  }
  let side_road_penalty = if car_tag(way.tags, "side_road")
    is Some("yes" | "rotary") {
    0.8
  } else {
    1.0
  }
  let alternating_penalty = if oneway == Some("alternating") {
    0.4
  } else {
    1.0
  }
  let priority = car_tag(way.tags, "priority")
  let forward_priority_penalty = if priority == Some("backward") {
    0.7
  } else {
    1.0
  }
  let backward_priority_penalty = if priority == Some("forward") {
    0.7
  } else {
    1.0
  }
  let forward_penalty = service_penalty
    .min(width_penalty)
    .min(side_road_penalty)
    .min(alternating_penalty)
    .min(forward_priority_penalty)
  let backward_penalty = service_penalty
    .min(width_penalty)
    .min(side_road_penalty)
    .min(alternating_penalty)
    .min(backward_priority_penalty)
  if result.forward_speed > 0.0 {
    result.forward_rate = result.forward_speed * forward_penalty / 3.6
  }
  if result.backward_speed > 0.0 {
    result.backward_rate = result.backward_speed * backward_penalty / 3.6
  }
  if result.duration > 0.0 && forward_penalty == backward_penalty {
    result.weight = result.duration / forward_penalty
  }
}
