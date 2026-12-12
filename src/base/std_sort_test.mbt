// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/alternative_path_mld.cpp

///|
test "std_sort matches the equal-weight via order" {
  let vias = [ for i in 1..<=17 => (2 * i, 100) ]
  vias.push((35, 90))
  std_sort(vias, (lhs, rhs) => lhs.1 < rhs.1)
  assert_eq(vias.map(via => via.0), [
    35, 20, 34, 32, 30, 28, 26, 24, 22, 2, 18, 16, 14, 12, 10, 8, 6, 4,
  ])
}

///|
test "std_sort matches the repeated via node order" {
  let vias = [ for i in 0..<15 => (9 + 2 * i, 170) ]
  vias.push((2, 166))
  vias.push((3, 131))
  vias.push((2, 148))
  std_sort(vias, (lhs, rhs) => lhs.0 < rhs.0)
  assert_eq(vias, [
    (2, 148),
    (2, 166),
    (3, 131),
    (9, 170),
    (11, 170),
    (13, 170),
    (15, 170),
    (17, 170),
    (19, 170),
    (21, 170),
    (23, 170),
    (25, 170),
    (27, 170),
    (29, 170),
    (31, 170),
    (33, 170),
    (35, 170),
    (37, 170),
  ])
}

///|
test "std_sort orders random data with repeated keys" {
  let mut state = 0x9E3779B9U
  let keys = Array::makei(1024, _ => {
    state = state * 1664525U + 1013904223U
    (state >> 16) % 31U
  })
  std_sort(keys, (lhs, rhs) => lhs < rhs)
  for index in 1..<keys.length() {
    assert_true(keys[index - 1] <= keys[index])
  }
}
