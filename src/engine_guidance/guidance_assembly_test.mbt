// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/guidance_assembly.cpp, src/engine/guidance/post_processing.cpp
// Original copyright notice retained below.

///|
fn guidance_assembly_fixture() -> (
  @engine_guidance.RouteSteps,
  @engine_guidance.LegGeometry,
) {
  let intersection1 : @engine_guidance.IntermediateIntersection = {
    location: @geo.Coordinate::new(
      @geo.FixedLongitude(-73981154),
      @geo.FixedLatitude(40767762),
    ),
    bearings: [302],
    entry: [true],
    in_index: @engine_guidance.NO_INDEX,
    out: 0,
    lanes: @model.LaneTuple::with_values(0, 255),
    lane_description: [],
    classes: [],
  }
  let first = @geo.Coordinate::new(
    @geo.FixedLongitude(-73981492),
    @geo.FixedLatitude(40768258),
  )
  let last = @geo.Coordinate::new(
    @geo.FixedLongitude(-73981495),
    @geo.FixedLatitude(40768275),
  )
  let intersection2 : @engine_guidance.IntermediateIntersection = {
    location: last,
    bearings: [180],
    entry: [true],
    in_index: 0,
    out: @engine_guidance.NO_INDEX,
    lanes: @model.LaneTuple::with_values(0, 255),
    lane_description: [],
    classes: [],
  }
  let depart : @engine_guidance.RouteStep = {
    from_id: 0,
    name_id: 324,
    is_segregated: false,
    name: "Central Park West",
    ref: "",
    pronunciation: "",
    destinations: "",
    exits: "",
    rotary_name: "",
    rotary_pronunciation: "",
    duration: 0.2,
    distance: 1.9076601161280742,
    weight: 0.2,
    mode: @model.TRAVEL_MODE_DRIVING,
    maneuver: {
      location: first,
      bearing_before: 329,
      bearing_after: 348,
      instruction: @model.TurnInstruction::new(
        @model.ExitRotary,
        @model.Straight,
      ),
      waypoint_type: Depart,
      exit: 0,
    },
    geometry_begin: 0,
    geometry_end: 3,
    intersections: [intersection1],
    is_left_hand_driving: false,
  }
  let arrive : @engine_guidance.RouteStep = {
    ..depart,
    duration: 0.0,
    distance: 0.0,
    weight: 0.0,
    maneuver: {
      location: last,
      bearing_before: 0,
      bearing_after: 0,
      instruction: @model.TurnInstruction::new(@model.NoTurn, @model.UTurn),
      waypoint_type: Arrive,
      exit: 0,
    },
    geometry_begin: 2,
    geometry_end: 3,
    intersections: [intersection2],
  }
  let steps = [depart, arrive]
  let geometry : @engine_guidance.LegGeometry = {
    locations: [first, last, last],
    segment_offsets: [0, 2],
    segment_distances: [1.9076601161280742],
    node_ids: [0, 1, 2],
    annotations: [
      {
        distance: 1.9076601161280742,
        duration: 0.2,
        weight: 0.2,
        datasource: 0,
      },
      { distance: 0.0, duration: 0.0, weight: 0.0, datasource: 0, },
    ],
  }

  (steps, geometry)
}

///|
test "unit_tests/engine/guidance_assembly.cpp::guidance_assembly/trim_short_segments" {
  let (steps, geometry) = guidance_assembly_fixture()
  @engine_guidance.trim_short_segments(steps, geometry)

  assert_eq(geometry.segment_distances.length(), 1)
  assert_eq(geometry.segment_offsets.length(), 2)
  assert_eq(geometry.segment_offsets[geometry.segment_offsets.length() - 1], 1)
  assert_eq(geometry.annotations.length(), 1)
  assert_eq(geometry.locations.length(), 2)
  assert_eq(geometry.node_ids.length(), 2)
}

///|
test "short departure shifts all covered coordinates and promotes the next step" {
  let (endpoints, geometry) = guidance_assembly_fixture()
  let first = endpoints[0]
  let last = endpoints[1]
  let short : @engine_guidance.RouteStep = {
    ..first,
    distance: 0.5,
    duration: 0.5,
  }
  let next : @engine_guidance.RouteStep = {
    ..first,
    maneuver: {
      ..first.maneuver,
      waypoint_type: None,
      instruction: @model.TurnInstruction::new(@model.Turn, @model.Right),
    },
    geometry_begin: 2,
    geometry_end: 4,
  }
  short.geometry_end = 3
  last.geometry_begin = 3
  last.geometry_end = 4
  let steps = [short, next, last]
  let start = geometry.locations[0]
  let end = geometry.locations[1]
  let annotation = geometry.annotations[0]
  geometry.locations = [start, start, start, end]
  geometry.node_ids = [0, 1, 2, 3]
  geometry.annotations = [
    { ..annotation, distance: 0.25, },
    { ..annotation, distance: 0.25, },
    annotation,
  ]
  geometry.segment_offsets = [0, 2, 3]
  geometry.segment_distances = [0.5, next.distance]

  @engine_guidance.trim_short_segments(steps, geometry)

  assert_eq(steps.length(), 2)
  assert_true(steps[0].maneuver.waypoint_type == Depart)
  assert_eq(steps[0].maneuver.instruction, @model.TurnInstruction::no_turn())
  assert_eq(steps[0].duration, 0.7)
  assert_eq(steps[0].geometry_begin, 0)
  assert_eq(steps[0].geometry_end, 2)
  assert_eq(geometry.locations, [start, end])
  assert_eq(geometry.node_ids, [2, 3])
  assert_eq(geometry.annotations.length(), 1)
  assert_eq(geometry.annotations[0].distance, annotation.distance)
  assert_eq(geometry.segment_offsets, [0, 1])
  assert_eq(geometry.segment_distances, [next.distance])
}

///|
test "an adjacent roundabout starts counting exits again" {
  let (endpoints, _) = guidance_assembly_fixture()
  let depart = endpoints[0]
  let arrive = endpoints[1]
  depart.maneuver.instruction = @model.TurnInstruction::no_turn()
  depart.geometry_end = 2
  arrive.geometry_begin = 5
  arrive.geometry_end = 6

  let turn = (index : Int32, turn_type : @model.TurnTypeEnum, name : String) => {
    let intersection : @engine_guidance.IntermediateIntersection = {
      ..depart.intersections[0],
      bearings: [180, 90],
      entry: [false, true],
      in_index: 0,
      out: 1,
    }
    let step : @engine_guidance.RouteStep = {
      ..depart,
      name,
      geometry_begin: index,
      geometry_end: index + 2,
      maneuver: {
        ..depart.maneuver,
        waypoint_type: None,
        instruction: @model.TurnInstruction::new(turn_type, @model.Straight),
      },
      intersections: [intersection],
    }
    step
  }
  let stay = turn(1, @model.StayOnRoundabout, "")
  let first_exit = turn(2, @model.ExitRoundabout, "First exit")
  let enter = turn(3, @model.EnterRoundaboutIntersection, "")
  let second_exit = turn(4, @model.ExitRoundaboutIntersection, "Second exit")
  let steps = @engine_guidance.handle_roundabouts(
    [depart, stay, first_exit, enter, second_exit, arrive][:],
  )

  assert_eq(steps.length(), 4)
  assert_eq(steps[0].geometry_end, 3)
  assert_eq(steps[0].intersections.length(), 2)
  assert_eq(steps[1].maneuver.exit, 2)
  assert_eq(steps[2].maneuver.exit, 1)
  assert_eq(
    steps[2].maneuver.instruction.type_,
    @model.EnterRoundaboutIntersection,
  )
  assert_eq(steps[2].maneuver.instruction.direction_modifier, @model.Right)
  assert_eq(steps[2].name, "Second exit")
  assert_eq(steps[2].geometry_end, 6)
  assert_true(steps[3].maneuver.waypoint_type == Arrive)
  assert_eq(stay.maneuver.instruction.type_, @model.StayOnRoundabout)
  assert_eq(enter.maneuver.exit, 0)
}

///|
fn roundabout_exit_step(
  depart : @engine_guidance.RouteStep,
  index : Int32,
) -> @engine_guidance.RouteStep {
  {
    ..depart,
    geometry_begin: index,
    geometry_end: index + 2,
    maneuver: {
      ..depart.maneuver,
      waypoint_type: None,
      instruction: @model.TurnInstruction::new(
        @model.ExitRoundaboutIntersection,
        @model.Right,
      ),
    },
    intersections: [
      {
        ..depart.intersections[0],
        bearings: [0, 90],
        entry: [true, false],
        in_index: 1,
        out: 0,
      },
    ],
  }
}

///|
test "departing on a roundabout intersection announces a standalone exit" {
  let (endpoints, _) = guidance_assembly_fixture()
  let depart = endpoints[0]
  let arrive = endpoints[1]
  depart.maneuver.instruction = @model.TurnInstruction::no_turn()
  depart.geometry_end = 2
  let exit = roundabout_exit_step(depart, 1)

  let steps = @engine_guidance.handle_roundabouts([depart, exit, arrive][:])

  assert_eq(steps.length(), 3)
  assert_true(steps[0].maneuver.waypoint_type == Depart)
  assert_eq(steps[1].maneuver.instruction.type_, @model.ExitRoundabout)
  assert_eq(steps[1].maneuver.instruction.direction_modifier, @model.Right)
  assert_eq(steps[1].maneuver.exit, 1)
  assert_true(steps[2].maneuver.waypoint_type == Arrive)
}

///|
test "changing travel mode at a roundabout exit keeps the entry and exit" {
  let (endpoints, _) = guidance_assembly_fixture()
  let depart = endpoints[0]
  let arrive = endpoints[1]
  depart.maneuver.instruction = @model.TurnInstruction::no_turn()
  depart.mode = @model.TRAVEL_MODE_CYCLING
  depart.geometry_end = 2
  arrive.mode = @model.TRAVEL_MODE_PUSHING_BIKE
  arrive.geometry_begin = 3
  arrive.geometry_end = 4
  let exit = roundabout_exit_step(depart, 2)
  exit.mode = arrive.mode
  let enter : @engine_guidance.RouteStep = {
    ..depart,
    geometry_begin: 1,
    geometry_end: 3,
    maneuver: {
      ..depart.maneuver,
      waypoint_type: None,
      instruction: @model.TurnInstruction::new(
        @model.EnterRoundaboutIntersection,
        @model.Left,
      ),
    },
    intersections: [
      {
        ..exit.intersections[0],
        bearings: [180, 270],
        entry: [false, true],
        in_index: 0,
        out: 1,
      },
    ],
  }

  let steps = @engine_guidance.handle_roundabouts(
    [depart, enter, exit, arrive][:],
  )

  assert_eq(steps.length(), 4)
  assert_true(steps[0].maneuver.waypoint_type == Depart)
  assert_eq(
    steps[1].maneuver.instruction.type_,
    @model.EnterRoundaboutIntersection,
  )
  assert_eq(steps[1].maneuver.instruction.direction_modifier, @model.Straight)
  assert_eq(steps[1].maneuver.exit, 1)
  assert_eq(steps[1].mode, @model.TRAVEL_MODE_CYCLING)
  assert_eq(steps[2].maneuver.instruction.type_, @model.ExitRoundabout)
  assert_eq(steps[2].maneuver.instruction.direction_modifier, @model.Right)
  assert_eq(steps[2].mode, @model.TRAVEL_MODE_PUSHING_BIKE)
  assert_true(steps[3].maneuver.waypoint_type == Arrive)
}
