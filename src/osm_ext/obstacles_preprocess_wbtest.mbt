// MoonRoute infrastructure, no OSRM source.

///|
test "preprocess preserves obstacle order and directional neighbors" {
  let node_ids : Array[UInt64] = [
    10, 20, 30, // first way
     20, 40, 30, // shared nodes at both ends
     50, 20, 60, 20, 70, // repeated node within a way
     80, 20, // shared node at the end
     40, // single-node way
  ]
  let way_node_offsets = [0, 3, 6, 11, 13, 14]
  let tail_backward = Obstacle::new(Stop, direction=Backward)
  let shared_forward = Obstacle::new(
    TrafficSignals,
    direction=Forward,
    duration=1.25,
    weight=2.5,
  )
  let head_backward = Obstacle::new(Gate, direction=Backward)
  let shared_backward = Obstacle::new(GiveWay, direction=Backward)
  let tail_forward = Obstacle::new(Crossing, direction=Forward)
  let head_forward = Obstacle::new(Stop, direction=Forward)
  let both_directions = Obstacle::new(Barrier, direction=Both)
  let absent = Obstacle::new(Stop, direction=Forward)
  let first_entries : Array[(UInt64, Obstacle)] = [
    (30, tail_backward),
    (20, shared_forward),
    (10, head_backward),
    (20, shared_backward),
    (30, tail_forward),
    (10, head_forward),
    (40, both_directions),
    (90, absent),
  ]
  let map = ObstacleMap::new()
  let expected : Array[(UInt64, UInt64, Obstacle)] = []
  for (to, obstacle) in first_entries {
    map.emplace_osm(@base.to_alias(to), obstacle)
    expected.push((@base.special_osm_nodeid.value(), to, obstacle))
  }
  // The baseline emits one entry per occurrence and uses the first
  // eligible neighbor in that way for repeated occurrences.
  for
    entry in [
      (10UL, 20UL, shared_forward),
      (50UL, 20UL, shared_forward),
      (50UL, 20UL, shared_forward),
      (80UL, 20UL, shared_forward),
      (20UL, 10UL, head_backward),
      (30UL, 20UL, shared_backward),
      (40UL, 20UL, shared_backward),
      (60UL, 20UL, shared_backward),
      (60UL, 20UL, shared_backward),
      (20UL, 30UL, tail_forward),
      (40UL, 30UL, tail_forward),
    ] {
    expected.push(entry)
  }

  map.preProcess(node_ids.map(@base.to_alias), way_node_offsets)

  assert_eq(map.osm_obstacles.length(), expected.length())
  for index, entry in map.osm_obstacles {
    let (from, to, obstacle) = expected[index]
    assert_eq(entry.from.value(), from)
    assert_eq(entry.to.value(), to)
    assert_eq(entry.obstacle.kind, obstacle.kind)
    assert_eq(entry.obstacle.direction, obstacle.direction)
    assert_eq(
      entry.obstacle.duration.reinterpret_as_uint(),
      obstacle.duration.reinterpret_as_uint(),
    )
    assert_eq(
      entry.obstacle.weight.reinterpret_as_uint(),
      obstacle.weight.reinterpret_as_uint(),
    )
  }
}
