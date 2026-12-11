// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/scripting_environment_lua.cpp

///|
fn obstacle_type_number(kind : @osm_ext.Type) -> Int32 {
  match kind {
    None => 0x0000
    Barrier => 0x0001
    TrafficSignals => 0x0002
    Stop => 0x0004
    GiveWay => 0x0008
    Crossing => 0x0010
    TrafficCalming => 0x0020
    MiniRoundabout => 0x0040
    TurningLoop => 0x0080
    TurningCircle => 0x0100
    StopMinor => 0x0200
    Gate => 0x0400
    Turning => 0x01C0
    Incompressible => 0x01C1
    All => 0xFFFF
    Combined(bits) => bits.to_int()
  }
}

///|
fn obstacle_type_from_number(number : Int32) -> @osm_ext.Type {
  for (_, kind) in @osm_ext.enum_type_initializer_list {
    if obstacle_type_number(kind) == number {
      return kind
    }
  }
  match number {
    0x01C0 => Turning
    0x01C1 => Incompressible
    0xFFFF => All
    _ => Combined(number.to_uint16())
  }
}

///|
fn direction_number(direction : @osm_ext.Direction) -> Int32 {
  match direction {
    None => 0
    Forward => 1
    Backward => 2
    Both => 3
  }
}

///|
fn direction_from_number(number : Int64) -> @osm_ext.Direction? {
  match number {
    0L => Some(@osm_ext.Direction::None)
    1L => Some(Forward)
    2L => Some(Backward)
    3L => Some(Both)
    _ => None
  }
}

///|
fn make_obstacle(
  _ : Unit,
  args : @lua.Args,
) -> @osm_ext.Obstacle raise @lua.LuaError {
  let direction = args.opt_int64(2).unwrap_or(0L)
  guard direction_from_number(direction) is Some(direction) else {
    raise @lua.LuaError::LuaError(
      @lua.Value::str("invalid obstacle direction"),
      "",
    )
  }
  @osm_ext.Obstacle::new(
    obstacle_type_from_number(args.int(1)),
    direction~,
    duration=Float::from_double(args.opt_number(3).unwrap_or(0.0)),
    weight=Float::from_double(args.opt_number(4).unwrap_or(0.0)),
  )
}

///|
fn bind_obstacles(
  state : @lua.State,
  node : @lua.UserType[@osmium.Node],
) -> @lua.UserType[@osm_ext.ObstacleMap] {
  let obstacle : @lua.UserType[@osm_ext.Obstacle] = @lua.UserType::new(
    state, "Obstacle",
  )
  obstacle.read_only("type", x => obstacle_type_number(x.kind))
  obstacle.read_only("direction", x => direction_number(x.direction))
  obstacle.read_only("duration", x => x.duration.to_double())
  obstacle.read_only("weight", x => x.weight.to_double())
  let integer = @lua.Parameter::int()
  obstacle.constructors([
    @lua.Overload::new([integer], make_obstacle),
    @lua.Overload::new([integer, integer], make_obstacle),
    @lua.Overload::new(
      [integer, integer, @lua.Parameter::number(), @lua.Parameter::number()],
      make_obstacle,
    ),
  ])
  let obstacles : @lua.UserType[Array[@osm_ext.Obstacle]] = @lua.UserType::new(
    state, "ObstacleList",
  )
  obstacles.sequence(items => items.length(), (items, index) => {
    obstacle.wrap(items[index])
  })
  obstacles.method("size", (items, _) => [@lua.ToLua::to_lua(items.length())])
  let map : @lua.UserType[@osm_ext.ObstacleMap] = @lua.UserType::new(
    state, "ObstacleMap",
  )
  map.method("add", (x, args) => {
    let from = node.unwrap(args.value(1))
    x.emplace_osm(
      @base.to_alias(from.id.reinterpret_as_uint64()),
      obstacle.unwrap(args.value(2)),
    )
    []
  })
  let signatures = [
    [@lua.Parameter::int64()],
    [@lua.Parameter::int64(), @lua.Parameter::int64()],
    [@lua.Parameter::int64(), @lua.Parameter::int64(), integer],
  ]
  map.overload(
    "get",
    signatures.map(signature => {
      @lua.Overload::new(signature, (x, args) => {
        let (from, to, kind) = obstacle_lookup_args(args)
        let values = x.get(from, to, type_filter=kind) catch {
          error => raise host_error(error)
        }
        [obstacles.wrap(values)]
      })
    }),
  )
  map.overload(
    "any",
    signatures.map(signature => {
      @lua.Overload::new(signature, (x, args) => {
        let (from, to, kind) = obstacle_lookup_args(args)
        let found = try {
          if args.count() == 1 {
            x.any(to)
          } else {
            x.any_for(from, to, type_filter=kind)
          }
        } catch {
          error => raise host_error(error)
        }
        [Boolean(found)]
      })
    }),
  )
  map
}

///|
fn obstacle_lookup_args(
  args : @lua.Args,
) -> (UInt32, UInt32, @osm_ext.Type) raise @lua.LuaError {
  let first = args.int64(1).to_uint()
  if args.count() == 1 {
    (@base.SPECIAL_NODEID, first, All)
  } else {
    let second = args.int64(2).to_uint()
    let kind = args.opt_int(3).map(obstacle_type_from_number).unwrap_or(All)
    (first, second, kind)
  }
}
