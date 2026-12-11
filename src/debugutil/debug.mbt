// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/debug.hpp

///|
pub fn debug_coordinate(coordinate : @geo.Coordinate) -> String {
  "{" +
  @vm.format_double(
    @geo.to_floating_longitude(coordinate.lon).0,
    'g',
    12,
    false,
  ) +
  ", " +
  @vm.format_double(@geo.to_floating_latitude(coordinate.lat).0, 'g', 12, false) +
  "}"
}

///|
pub fn debug_route_step(step : @engine_guidance.RouteStep) -> String {
  let output = StringBuilder()
  output.write_string("RouteStep {")
  output.write_string(
    step.maneuver.instruction.turn_type().to_int().to_string(),
  )
  output.write_string(" ")
  output.write_string(
    step.maneuver.instruction.direction_modifier_value().to_int().to_string(),
  )
  output.write_string("  ")
  output.write_string(
    waypoint_type_value(step.maneuver.waypoint_type).to_string(),
  )
  output.write_string(" ")
  output.write_string(debug_coordinate(step.maneuver.location))
  // The coordinate also sets the precision for subsequent numbers in the step.
  output.write_string("  Duration: ")
  output.write_string(@vm.format_double(step.duration, 'g', 12, false))
  output.write_string(" Distance: ")
  output.write_string(@vm.format_double(step.distance, 'g', 12, false))
  output.write_string(" Geometry: ")
  output.write_string(step.geometry_begin.to_string())
  output.write_string(" ")
  output.write_string(step.geometry_end.to_string())
  output.write_string(" Exit: ")
  output.write_string(step.maneuver.exit.to_string())
  output.write_string(" Mode: ")
  output.write_string(step.mode.to_int().to_string())
  output.write_string("\n\tIntersections: ")
  output.write_string(step.intersections.length().to_string())
  output.write_string(" [")
  for intersection in step.intersections {
    output.write_string("(Lanes: ")
    output.write_string(intersection.lanes.lanes_in_turn.to_int().to_string())
    output.write_string(" ")
    output.write_string(
      intersection.lanes.first_lane_from_the_right.to_int().to_string(),
    )
    output.write_string(" [")
    output.write_string(intersection.in_index.to_string())
    output.write_string(",")
    output.write_string(intersection.out.to_string())
    output.write_string("] bearings:")
    for bearing in intersection.bearings {
      output.write_string(" ")
      output.write_string(bearing.to_string())
    }
    output.write_string(", entry: ")
    for entry in intersection.entry {
      output.write_string(" ")
      output.write_string(if entry { "true" } else { "false" })
    }
    output.write_string(")")
  }
  output.write_string("] name[")
  output.write_string(step.name_id.to_string())
  output.write_string("]: ")
  output.write_string(step.name)
  output.write_string(" Ref: ")
  output.write_string(step.ref)
  output.write_string(" Pronunciation: ")
  output.write_string(step.pronunciation)
  output.write_string("Destination: ")
  output.write_string(step.destinations)
  output.write_string("Exits: ")
  output.write_string(step.exits)
  output.write_string("}")
  output.to_string()
}

///|
pub fn debug_connected_road(road : @model.ConnectedRoad) -> String {
  "ConnectedRoad {" +
  road.eid.to_string() +
  " allows entry: " +
  (if road.entry_allowed { "1" } else { "0" }) +
  " angle: " +
  @vm.format_double(road.angle, 'g', 6, false) +
  " bearing: " +
  @vm.format_double(road.perceived_bearing, 'g', 6, false) +
  " instruction: " +
  road.instruction.turn_type().to_int().to_string() +
  " " +
  road.instruction.direction_modifier_value().to_int().to_string() +
  " " +
  road.lane_data_id.to_int().to_string() +
  "}"
}

///|
pub fn debug_intersection_edge_geometry(
  geometry : @model.IntersectionEdgeGeometry,
) -> String {
  "IntersectionEdgeGeometry { " +
  geometry.eid.to_string() +
  " bearing: " +
  @vm.format_double(geometry.perceived_bearing, 'g', 6, false) +
  "}"
}

///|
pub fn debug_intersection_view_data(
  view : @model.IntersectionViewData,
) -> String {
  "IntersectionViewData {" +
  view.eid.to_string() +
  " allows entry: " +
  (if view.entry_allowed { "1" } else { "0" }) +
  " angle: " +
  @vm.format_double(view.angle, 'g', 6, false) +
  " bearing: " +
  @vm.format_double(view.perceived_bearing, 'g', 6, false) +
  "}"
}

///|
pub fn debug_turn_lane_mask(lane_type : @model.Mask) -> String {
  if lane_type == 0 {
    return "none"
  }
  let output = StringBuilder()
  let mut first = true
  for index in 0..<@model.NUM_TYPES {
    let bit = (1U << index).to_uint16()
    if (lane_type & bit) != 0 {
      if !first {
        output.write_string(";")
      }
      output.write_string(@model.laneTypeToName(index))
      first = false
    }
  }
  output.to_string()
}

///|
pub fn debug_route_steps(
  steps : ArrayView[@engine_guidance.RouteStep],
) -> String {
  let output = StringBuilder()
  output.write_string("{")
  for index, step in steps {
    if index > 0 {
      output.write_string(", ")
    }
    output.write_string(debug_route_step(step))
  }
  output.write_string("}")
  output.to_string()
}

///|
pub fn debug_intersection(
  intersection : ArrayView[@model.ConnectedRoad],
) -> String {
  let output = StringBuilder()
  output.write_string("Intersection {")
  for index, road in intersection {
    if index > 0 {
      output.write_string(", ")
    }
    output.write_string(debug_connected_road(road))
  }
  output.write_string("}")
  output.to_string()
}

///|
pub fn debug_lane_data_vector(
  turn_lane_data : ArrayView[@model.TurnLaneData],
) -> String {
  let output = StringBuilder()
  output.write_string(" LaneDataVector {")
  for index, entry in turn_lane_data {
    if index > 0 {
      output.write_string(", ")
    }
    let tag = debug_turn_lane_mask(entry.tag)
    output.write_string(tag)
    output.write_string("(")
    output.write_string(tag)
    output.write_string(") from: ")
    output.write_string(entry.from.to_int().to_string())
    output.write_string(" to: ")
    output.write_string(entry.to.to_int().to_string())
  }
  output.write_string("}")
  output.to_string()
}

///|
pub fn debug_edge_based_edge(edge : @model.EdgeBasedEdge) -> String {
  " EdgeBasedEdge {" +
  " source " +
  edge.source.to_string() +
  ", target: " +
  edge.target.to_string() +
  " EdgeBasedEdgeData data {" +
  " turn_id: " +
  edge.data.turn_id.to_string() +
  ", weight: " +
  @base.from_alias(edge.data.weight).to_string() +
  " distance: " +
  @vm.format_double(
    @base.from_alias(edge.data.distance).to_double(),
    'g',
    6,
    false,
  ) +
  ", duration: " +
  @base.from_alias(edge.data.duration).to_string() +
  " forward: " +
  (if edge.data.forward { "true" } else { "false" }) +
  ", backward: " +
  (if edge.data.backward { "true" } else { "false" }) +
  " }" +
  "}"
}

///|
fn waypoint_type_value(waypoint_type : @engine_guidance.WaypointType) -> Int32 {
  match waypoint_type {
    None => 0
    Arrive => 1
    Depart => 2
    MaxWaypointType => 3
  }
}
