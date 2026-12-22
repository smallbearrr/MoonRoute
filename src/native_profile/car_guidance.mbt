// MoonRoute infrastructure, no OSRM source.

///|
fn positive_lane_count(value : String?) -> Double {
  guard value is Some(value) &&
    parse_car_number(value[:]) is Some(n) &&
    n > 0.0 &&
    n % 1.0 == 0.0 else {
    return 0.0
  }
  n
}

///|
fn lane_count_for_binding(count : Double) -> Int32 raise {
  if count >= 9223372036854775808.0 {
    raise @base.exception("Lua error (see stderr for traceback)")
  }
  if count > 2147483647.0 {
    raise @base.exception("Lua error (see stderr for traceback)")
  }
  count.to_int()
}

///|
fn classification_lanes(way : @osmium.Way) -> Byte raise {
  let total = car_tag(way.tags, "lanes")
  let count = if total is Some(_) {
    positive_lane_count(total)
  } else {
    positive_lane_count(car_tag(way.tags, "lanes:forward")) +
    positive_lane_count(car_tag(way.tags, "lanes:backward"))
  }
  lane_count_for_binding(count).to_byte()
}

///|
fn car_psv_lanes(
  way : @osmium.Way,
  forward : Bool,
  forward_oneway : Bool,
  reverse_oneway : Bool,
) -> Double {
  for
    key in [
      "lanes:psv", "lanes:taxi", "lanes:share_taxi", "lanes:minibus", "lanes:bus",
    ] {
    let value = directional_tag(
      way, key, forward, forward_oneway, reverse_oneway,
    )
    if value is Some(_) {
      return positive_lane_count(value)
    }
  }
  0.0
}

///|
fn process_car_lanes(
  lanes : String?,
  access : String?,
  first : Double,
  last : Double,
) -> String? raise {
  guard lanes is Some(lanes) else { return None }
  if access is Some(access) {
    Some(@profile_api.applyAccessTokens(lanes, access))
  } else if first != 0.0 || last != 0.0 {
    Some(
      @profile_api.trimLaneString(
        lanes,
        lane_count_for_binding(first),
        lane_count_for_binding(last),
      ),
    )
  } else {
    Some(lanes)
  }
}

///|
fn car_turn_lanes(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  forward_oneway : Bool,
  reverse_oneway : Bool,
) -> Unit raise {
  let psv_forward = car_psv_lanes(way, true, forward_oneway, reverse_oneway)
  let psv_backward = car_psv_lanes(way, false, forward_oneway, reverse_oneway)
  result.set_turn_lanes_forward(
    process_car_lanes(
      directional_tag(way, "turn:lanes", true, forward_oneway, reverse_oneway),
      directional_tag(
        way, "vehicle:lanes", true, forward_oneway, reverse_oneway,
      ),
      psv_backward,
      psv_forward,
    ),
  )
  result.set_turn_lanes_backward(
    process_car_lanes(
      directional_tag(way, "turn:lanes", false, forward_oneway, reverse_oneway),
      directional_tag(
        way, "vehicle:lanes", false, forward_oneway, reverse_oneway,
      ),
      psv_forward,
      psv_backward,
    ),
  )
}

///|
fn car_names(
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  highway : String,
) -> Unit {
  let name = car_tag(way.tags, "name")
  if name is Some(_) {
    result.set_name(name)
  } else if highway is ("footway" | "cycleway" | "path") &&
    (
      car_tag(way.tags, "footway") == Some("sidewalk") ||
      car_tag(way.tags, "cycleway") == Some("sidepath") ||
      car_tag(way.tags, "is_sidepath") == Some("yes")
    ) {
    result.set_name(
      first_value([
        car_tag(way.tags, "is_sidepath:of:name"),
        car_tag(way.tags, "street:name"),
      ]),
    )
  }
  if car_tag(way.tags, "ref") is Some(reference) {
    let reference = Some(@profile_api.canonicalizeStringList(reference, ";"))
    result.set_forward_ref(reference)
    result.set_backward_ref(reference)
  }
  result.set_pronunciation(car_tag(way.tags, "name:pronunciation"))
  result.set_exits(
    car_tag(way.tags, "junction:ref").map(value => {
      @profile_api.canonicalizeStringList(value, ";")
    }),
  )
}
