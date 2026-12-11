// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/json_factory.hpp, src/engine/api/json_factory.cpp

///|
fn coordinate_to_lon_lat(coordinate : @geo.Coordinate) -> @json.Value {
  let floating = @geo.FloatCoordinate::from_coordinate(coordinate)
  @json.Value::Array({
    values: [
      @json.Value::Number({ value: floating.lon.0, }),
      @json.Value::Number({ value: floating.lat.0, }),
    ],
  })
}

///|
fn round_half_away_from_zero(value : Double) -> Double {
  let magnitude = value.abs()
  let whole = @math.floor(magnitude)
  let rounded = if magnitude - whole >= 0.5 { whole + 1.0 } else { whole }
  if value < 0.0 {
    -rounded
  } else if value == 0.0 {
    value
  } else {
    rounded
  }
}

///|
fn round_and_clamp_bearing(bearing : Double) -> Double {
  round_half_away_from_zero(bearing) % 360.0
}

///|
fn has_valid_lanes(
  intersection : @engine_guidance.IntermediateIntersection,
) -> Bool {
  intersection.lanes.lanes_in_turn > 0
}

///|
fn is_valid_modifier(maneuver : @engine_guidance.StepManeuver) -> Bool {
  maneuver.waypoint_type == @engine_guidance.WaypointType::None ||
  maneuver.instruction.direction_modifier_value() != @model.UTurn
}

///|
pub fn make_geojson_geometry(
  coordinates : ArrayView[@geo.Coordinate],
) -> @json.Object {
  let output_coordinates : Array[@json.Value] = []
  if coordinates.length() > 1 {
    for coordinate in coordinates {
      output_coordinates.push(coordinate_to_lon_lat(coordinate))
    }
  } else if coordinates.length() > 0 {
    let location = coordinate_to_lon_lat(coordinates[0])
    output_coordinates.push(location)
    output_coordinates.push(location.deep_copy())
  }
  let values = Map([], capacity=2)
  values.set("type", @json.Value::String({ value: "LineString", }))
  values.set("coordinates", @json.Value::Array({ values: output_coordinates, }))
  { values, }
}

///|
pub fn make_polyline(
  coordinates : ArrayView[@geo.Coordinate],
  precision~ : UInt32 = 100000U,
) -> @json.JsonString {
  let scale = precision.to_double() / @geo.COORDINATE_PRECISION
  let encoded = Ref("")
  let mut previous_latitude = 0
  let mut previous_longitude = 0
  for coordinate in coordinates {
    let latitude = round_half_away_from_zero(
      coordinate.lat.0.to_double() * scale,
    ).to_int()
    let longitude = round_half_away_from_zero(
      coordinate.lon.0.to_double() * scale,
    ).to_int()
    @engine_types.encode(latitude - previous_latitude, encoded)
    @engine_types.encode(longitude - previous_longitude, encoded)
    previous_latitude = latitude
    previous_longitude = longitude
  }
  { value: encoded.val, }
}

///|
pub fn make_step_maneuver(
  maneuver : @engine_guidance.StepManeuver,
) -> @json.Object {
  let maneuver_type = match maneuver.waypoint_type {
    None => @model.instructionTypeToString(maneuver.instruction.turn_type())
    Arrive => "arrive"
    Depart => "depart"
    MaxWaypointType => "invalid"
  }
  let values = Map([], capacity=5)
  values.set("type", @json.Value::String({ value: maneuver_type, }))
  if is_valid_modifier(maneuver) {
    values.set(
      "modifier",
      @json.Value::String({
        value: @model.instructionModifierToString(
          maneuver.instruction.direction_modifier_value(),
        ),
      }),
    )
  }
  values.set("location", coordinate_to_lon_lat(maneuver.location))
  values.set(
    "bearing_before",
    @json.Value::Number({
      value: round_and_clamp_bearing(maneuver.bearing_before.to_double()),
    }),
  )
  values.set(
    "bearing_after",
    @json.Value::Number({
      value: round_and_clamp_bearing(maneuver.bearing_after.to_double()),
    }),
  )
  if maneuver.exit != 0U {
    values.set(
      "exit",
      @json.Value::Number({ value: maneuver.exit.to_double(), }),
    )
  }
  { values, }
}

///|
pub fn make_route_step(
  step : @engine_guidance.RouteStep,
  geometry : @json.Value,
) -> @json.Object {
  let values = Map([], capacity=15)
  values.set(
    "distance",
    @json.Value::Number({
      value: round_half_away_from_zero(step.distance * 10.0) / 10.0,
    }),
  )
  values.set("duration", @json.Value::Number({ value: step.duration, }))
  values.set("weight", @json.Value::Number({ value: step.weight, }))
  values.set("name", @json.Value::String({ value: step.name, }))
  if step.ref != "" {
    values.set("ref", @json.Value::String({ value: step.ref, }))
  }
  if step.pronunciation != "" {
    values.set(
      "pronunciation",
      @json.Value::String({ value: step.pronunciation, }),
    )
  }
  if step.destinations != "" {
    values.set(
      "destinations",
      @json.Value::String({ value: step.destinations, }),
    )
  }
  if step.exits != "" {
    values.set("exits", @json.Value::String({ value: step.exits, }))
  }
  if step.rotary_name != "" {
    values.set("rotary_name", @json.Value::String({ value: step.rotary_name, }))
    if step.rotary_pronunciation != "" {
      values.set(
        "rotary_pronunciation",
        @json.Value::String({ value: step.rotary_pronunciation, }),
      )
    }
  }
  values.set(
    "mode",
    @json.Value::String({ value: @model.travelModeToString(step.mode), }),
  )
  values.set("maneuver", @json.Value::Object(make_step_maneuver(step.maneuver)))
  values.set("geometry", geometry.deep_copy())
  values.set(
    "driving_side",
    @json.Value::String({
      value: if step.is_left_hand_driving {
        "left"
      } else {
        "right"
      },
    }),
  )
  let intersections : Array[@json.Value] = []
  for intersection in step.intersections {
    intersections.push(@json.Value::Object(make_intersection(intersection)))
  }
  values.set("intersections", @json.Value::Array({ values: intersections, }))
  { values, }
}

///|
fn make_intersection(
  intersection : @engine_guidance.IntermediateIntersection,
) -> @json.Object {
  let values = Map([], capacity=7)
  let bearings : Array[@json.Value] = []
  for bearing in intersection.bearings {
    bearings.push(
      @json.Value::Number({
        value: round_and_clamp_bearing(bearing.to_double()),
      }),
    )
  }
  let entry : Array[@json.Value] = []
  for has_entry in intersection.entry {
    entry.push(
      if has_entry {
        @json.Value::True(@json.True::{ })
      } else {
        @json.Value::False(@json.False::{ })
      },
    )
  }
  values.set("location", coordinate_to_lon_lat(intersection.location))
  values.set("bearings", @json.Value::Array({ values: bearings, }))
  values.set("entry", @json.Value::Array({ values: entry, }))
  if intersection.in_index != @engine_guidance.NO_INDEX {
    values.set(
      "in",
      @json.Value::Number({ value: intersection.in_index.to_double(), }),
    )
  }
  if intersection.out != @engine_guidance.NO_INDEX {
    values.set(
      "out",
      @json.Value::Number({ value: intersection.out.to_double(), }),
    )
  }
  if has_valid_lanes(intersection) {
    let lanes : Array[@json.Value] = []
    let first_valid = intersection.lanes.first_lane_from_the_right.to_int()
    let end_valid = first_valid + intersection.lanes.lanes_in_turn.to_int()
    let mut lane_id = intersection.lane_description.length().to_byte()
    for description in intersection.lane_description {
      lane_id -= 1
      let lane_values = Map([], capacity=2)
      let indications : Array[@json.Value] = []
      for index in 0..<@model.NUM_TYPES {
        if (description.to_uint() & (1U << index)) != 0U {
          indications.push(
            @json.Value::String({ value: @model.laneTypeToName(index), }),
          )
        }
      }
      lane_values.set(
        "indications",
        @json.Value::Array({ values: indications, }),
      )
      lane_values.set(
        "valid",
        if lane_id.to_int() >= first_valid && lane_id.to_int() < end_valid {
          @json.Value::True(@json.True::{ })
        } else {
          @json.Value::False(@json.False::{ })
        },
      )
      lanes.push(@json.Value::Object({ values: lane_values, }))
    }
    values.set("lanes", @json.Value::Array({ values: lanes, }))
  }
  if !intersection.classes.is_empty() {
    let classes : Array[@json.Value] = []
    for class_name in intersection.classes {
      classes.push(@json.Value::String({ value: class_name, }))
    }
    values.set("classes", @json.Value::Array({ values: classes, }))
  }
  { values, }
}

///|
pub fn make_route(
  route : @engine_guidance.Route,
  legs : @json.JsonArray,
  geometry : @json.Value?,
  weight_name : String,
) -> @json.Object {
  let values = Map([], capacity=6)
  values.set("distance", @json.Value::Number({ value: route.distance, }))
  values.set("duration", @json.Value::Number({ value: route.duration, }))
  values.set("weight", @json.Value::Number({ value: route.weight, }))
  values.set("weight_name", @json.Value::String({ value: weight_name, }))
  values.set("legs", @json.Value::Array(legs).deep_copy())
  match geometry {
    Some(value) => values.set("geometry", value.deep_copy())
    None => ()
  }
  { values, }
}

///|
pub fn make_waypoint(
  location : @geo.Coordinate,
  distance : Double,
  name : String,
) -> @json.Object {
  let values = Map([], capacity=3)
  values.set("location", coordinate_to_lon_lat(location))
  values.set("name", @json.Value::String({ value: name, }))
  values.set("distance", @json.Value::Number({ value: distance, }))
  { values, }
}

///|
pub fn make_waypoint_with_hint(
  location : @geo.Coordinate,
  distance : Double,
  name : String,
  hint : @engine_datafacade.Hint,
) -> @json.Object {
  let waypoint = make_waypoint(location, distance, name)
  waypoint.values.set("hint", @json.Value::String({ value: hint.to_base64(), }))
  waypoint
}

///|
pub fn make_route_legs(
  legs : Array[@engine_guidance.RouteLeg],
  leg_geometries : Array[@json.Value],
  step_geometries : Array[@json.Value],
  annotations : Array[@json.Object],
) -> @json.JsonArray {
  let output : Array[@json.Value] = []
  let mut geometry_index = 0
  for index, leg in legs {
    let steps : Array[@json.Value] = []
    for step in leg.steps {
      steps.push(
        @json.Value::Object(
          make_route_step(step, step_geometries[geometry_index]),
        ),
      )
      geometry_index += 1
    }
    let values = Map([], capacity=7)
    values.set("distance", @json.Value::Number({ value: leg.distance, }))
    values.set("duration", @json.Value::Number({ value: leg.duration, }))
    values.set("weight", @json.Value::Number({ value: leg.weight, }))
    values.set("summary", @json.Value::String({ value: leg.summary, }))
    values.set("steps", @json.Value::Array({ values: steps, }))
    if leg_geometries.length() > 0 {
      values.set("geometry", leg_geometries[index].deep_copy())
    }
    if annotations.length() > 0 {
      values.set(
        "annotation",
        @json.Value::Object(annotations[index]).deep_copy(),
      )
    }
    output.push(@json.Value::Object({ values, }))
  }
  { values: output, }
}
