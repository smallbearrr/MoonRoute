// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/obstacles.hpp, src/extractor/obstacles.cpp, unit_tests/extractor/obstacle_map_tests.cpp

///|
test "unit_tests/extractor/obstacle_map_tests.cpp::obstacle_map_tests/unsorted_emplace_query" {
  let map = ObstacleMap::new()
  map.emplace(0, 5, Obstacle::new(Type::Barrier))
  map.emplace(0, 3, Obstacle::new(Type::Gate))
  map.emplace(0, 4, Obstacle::new(Type::TrafficSignals))
  map.sort()
  let r3 = map.get_all(3)
  assert_eq(r3.length(), 1)
  assert_true(r3[0].kind == Type::Gate)
  let r4 = map.get_all(4)
  assert_eq(r4.length(), 1)
  assert_true(r4[0].kind == Type::TrafficSignals)
  let r5 = map.get_all(5)
  assert_eq(r5.length(), 1)
  assert_true(r5[0].kind == Type::Barrier)
}

///|
test "unit_tests/extractor/obstacle_map_tests.cpp::obstacle_map_tests/any_obstacle_unsorted_insert" {
  let map = ObstacleMap::new()
  map.emplace(0, 2, Obstacle::new(Type::Stop))
  map.emplace(0, 1, Obstacle::new(Type::Stop))
  map.sort()
  assert_true(map.any(2))
  assert_true(map.any(1))
  assert_true(!map.any(3))
}
