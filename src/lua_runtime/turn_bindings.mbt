// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/scripting_environment_lua.cpp

///|
fn bind_turn(
  state : @lua.State,
  api_version : Int32,
) -> @lua.UserType[@ref.Ref[@profile_api.ExtractionTurn]] {
  let turn : @lua.UserType[@ref.Ref[@profile_api.ExtractionTurn]] = @lua.UserType::new(
    state, "ExtractionTurn",
  )
  turn.read_only("angle", x => x.val.angle)
  turn.read_only("has_traffic_light", x => x.val.has_traffic_light)
  turn.read_only("source_restricted", x => x.val.source_restricted)
  turn.read_only("target_restricted", x => x.val.target_restricted)
  turn.read_only("is_left_hand_driving", x => x.val.is_left_hand_driving)
  turn.property("weight", x => x.val.weight, setter=(x, v) => x.val.weight = v)
  turn.property("duration", x => x.val.duration, setter=(x, v) => {
    x.val.duration = v
  })
  if api_version == 4 {
    let leg = bind_turn_leg(state)
    let roads : @lua.UserType[Array[@profile_api.ExtractionTurnLeg]] = @lua.UserType::new(
      state, "ExtractionTurnLegs",
    )
    roads.sequence(items => items.length(), (items, index) => {
      leg.wrap(items[index])
    })
    roads.method("size", (items, _) => [@lua.ToLua::to_lua(items.length())])
    turn.read_only("number_of_roads", x => x.val.number_of_roads)
    turn.read_only("is_u_turn", x => x.val.is_u_turn)
    turn.read_only("source_mode", x => x.val.source_mode.to_int())
    turn.read_only("source_is_motorway", x => x.val.source_is_motorway)
    turn.read_only("source_is_link", x => x.val.source_is_link)
    turn.read_only("source_is_roundabout", x => x.val.source_is_roundabout)
    turn.read_only("source_number_of_lanes", x => x.val.source_number_of_lanes)
    turn.read_only("source_highway_turn_classification", x => {
      x.val.source_highway_turn_classification
    })
    turn.read_only("source_access_turn_classification", x => {
      x.val.source_access_turn_classification
    })
    turn.read_only("source_speed", x => x.val.source_speed)
    turn.read_only("source_priority_class", x => {
      x.val.source_priority_class.to_int()
    })
    turn.read_only("target_mode", x => x.val.target_mode.to_int())
    turn.read_only("target_is_motorway", x => x.val.target_is_motorway)
    turn.read_only("target_is_link", x => x.val.target_is_link)
    turn.read_only("target_is_roundabout", x => x.val.target_is_roundabout)
    turn.read_only("target_number_of_lanes", x => x.val.target_number_of_lanes)
    turn.read_only("target_highway_turn_classification", x => {
      x.val.target_highway_turn_classification
    })
    turn.read_only("target_access_turn_classification", x => {
      x.val.target_access_turn_classification
    })
    turn.read_only("target_speed", x => x.val.target_speed)
    turn.read_only("target_priority_class", x => {
      x.val.target_priority_class.to_int()
    })
    turn.read_only("from", x => x.val.from.to_int64())
    turn.read_only("via", x => x.val.via.to_int64())
    turn.read_only("to", x => x.val.to.to_int64())
    turn.read_only("source_road", x => leg.wrap(x.val.source_road))
    turn.read_only("target_road", x => leg.wrap(x.val.target_road))
    turn.read_only("roads_on_the_right", x => {
      roads.wrap(x.val.roads_on_the_right)
    })
    turn.read_only("roads_on_the_left", x => roads.wrap(x.val.roads_on_the_left))
  } else {
    turn.read_only("turn_type", x => {
      if x.val.number_of_roads > 2 ||
        x.val.source_mode != x.val.target_mode ||
        x.val.is_u_turn {
        @model.Turn.to_int()
      } else {
        @model.NoTurn.to_int()
      }
    })
    turn.read_only("direction_modifier", x => {
      if x.val.is_u_turn {
        @model.UTurn.to_int()
      } else {
        @model.Straight.to_int()
      }
    })
    bind_legacy_turn_enums(state)
  }
  turn
}

///|
fn bind_turn_leg(
  state : @lua.State,
) -> @lua.UserType[@profile_api.ExtractionTurnLeg] {
  let leg : @lua.UserType[@profile_api.ExtractionTurnLeg] = @lua.UserType::new(
    state, "ExtractionTurnLeg",
  )
  leg.property("is_restricted", x => x.is_restricted, setter=(x, v) => {
    x.is_restricted = v
  })
  leg.property("is_motorway", x => x.is_motorway, setter=(x, v) => {
    x.is_motorway = v
  })
  leg.property("is_link", x => x.is_link, setter=(x, v) => x.is_link = v)
  leg.property("number_of_lanes", x => x.number_of_lanes, setter=(x, v) => {
    x.number_of_lanes = v
  })
  leg.property(
    "highway_turn_classification",
    x => x.highway_turn_classification,
    setter=(x, v) => x.highway_turn_classification = v,
  )
  leg.property(
    "access_turn_classification",
    x => x.access_turn_classification,
    setter=(x, v) => x.access_turn_classification = v,
  )
  leg.property("speed", x => x.speed, setter=(x, v) => x.speed = v)
  leg.property("distance", x => x.distance, setter=(x, v) => x.distance = v)
  leg.property("priority_class", x => x.priority_class.to_int(), setter=(x, v) => {
    x.priority_class = v.to_byte()
  })
  leg.property("is_incoming", x => x.is_incoming, setter=(x, v) => {
    x.is_incoming = v
  })
  leg.property("is_outgoing", x => x.is_outgoing, setter=(x, v) => {
    x.is_outgoing = v
  })
  leg
}

///|
fn bind_legacy_turn_enums(state : @lua.State) -> Unit {
  state.register_enum("turn_type", [
    ("invalid", @model.Invalid.to_int()),
    ("new_name", @model.NewName.to_int()),
    ("continue", @model.Continue.to_int()),
    ("turn", @model.Turn.to_int()),
    ("merge", @model.Merge.to_int()),
    ("on_ramp", @model.OnRamp.to_int()),
    ("off_ramp", @model.OffRamp.to_int()),
    ("fork", @model.Fork.to_int()),
    ("end_of_road", @model.EndOfRoad.to_int()),
    ("notification", @model.Notification.to_int()),
    ("enter_roundabout", @model.EnterRoundabout.to_int()),
    ("enter_and_exit_roundabout", @model.EnterAndExitRoundabout.to_int()),
    ("enter_rotary", @model.EnterRotary.to_int()),
    ("enter_and_exit_rotary", @model.EnterAndExitRotary.to_int()),
    (
      "enter_roundabout_intersection",
      @model.EnterRoundaboutIntersection.to_int(),
    ),
    (
      "enter_and_exit_roundabout_intersection",
      @model.EnterAndExitRoundaboutIntersection.to_int(),
    ),
    ("use_lane", @model.Suppressed.to_int()),
    ("no_turn", @model.NoTurn.to_int()),
    ("suppressed", @model.Suppressed.to_int()),
    ("enter_roundabout_at_exit", @model.EnterRoundaboutAtExit.to_int()),
    ("exit_roundabout", @model.ExitRoundabout.to_int()),
    ("enter_rotary_at_exit", @model.EnterRotaryAtExit.to_int()),
    ("exit_rotary", @model.ExitRotary.to_int()),
    (
      "enter_roundabout_intersection_at_exit",
      @model.EnterRoundaboutIntersectionAtExit.to_int(),
    ),
    ("exit_roundabout_intersection", @model.ExitRoundaboutIntersection.to_int()),
    ("stay_on_roundabout", @model.StayOnRoundabout.to_int()),
    ("sliproad", @model.Sliproad.to_int()),
  ])
  state.register_enum("direction_modifier", [
    ("u_turn", @model.UTurn.to_int()),
    ("sharp_right", @model.SharpRight.to_int()),
    ("right", @model.Right.to_int()),
    ("slight_right", @model.SlightRight.to_int()),
    ("straight", @model.Straight.to_int()),
    ("slight_left", @model.SlightLeft.to_int()),
    ("left", @model.Left.to_int()),
    ("sharp_left", @model.SharpLeft.to_int()),
  ])
}
