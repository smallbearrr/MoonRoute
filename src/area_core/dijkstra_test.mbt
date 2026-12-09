// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/dijkstra.cpp, include/extractor/area/dijkstra.hpp

///|
#derive(Compare, Eq)
struct TestNode {
  id : Int32
  x : Double
  y : Double
}

///|
fn test_node_distance(a : TestNode, b : TestNode) -> Double {
  let dx = b.x - a.x
  let dy = b.y - a.y
  (dx * dx + dy * dy).sqrt()
}

///|
fn add_test_node_edge(
  dijkstra : @area_core.Dijkstra[TestNode],
  a : TestNode,
  b : TestNode,
) -> Unit {
  dijkstra.add_edge(a, b, test_node_distance(a, b))
}

///|
fn assert_close_percent(
  actual : Double,
  expected : Double,
  percent : Double,
) -> Unit raise {
  let tolerance = percent / 100.0 * actual.abs()
  assert_true((actual - expected).abs() <= tolerance)
}

///|
test "unit_tests/extractor/area/dijkstra.cpp::area_util_test/area_dijkstra_test" {
  let u = TestNode::{ id: 0, x: 0.0, y: 0.0, }
  let v = TestNode::{ id: 1, x: 0.0, y: 1.0, }
  let w = TestNode::{ id: 2, x: 1.0, y: 1.0, }
  let x = TestNode::{ id: 3, x: 2.0, y: 1.0, }
  let y = TestNode::{ id: 4, x: 3.0, y: 1.0, }
  let z = TestNode::{ id: 5, x: 4.0, y: 1.0, }
  let dijkstra = @area_core.Dijkstra::new()
  add_test_node_edge(dijkstra, u, v)
  add_test_node_edge(dijkstra, v, w)
  add_test_node_edge(dijkstra, w, x)
  add_test_node_edge(dijkstra, x, y)
  add_test_node_edge(dijkstra, y, z)
  assert_eq(dijkstra.num_edges(), 5)
  assert_eq(dijkstra.num_vertices(), 6)
  dijkstra.run(dijkstra.index_of(u))
  assert_eq(dijkstra.get_predecessors(), [0, 0, 1, 2, 3, 4])

  add_test_node_edge(dijkstra, u, w)
  assert_eq(dijkstra.num_edges(), 6)
  assert_eq(dijkstra.num_vertices(), 6)
  dijkstra.run(dijkstra.index_of(u))
  assert_eq(dijkstra.get_predecessors(), [0, 0, 0, 2, 3, 4])

  add_test_node_edge(dijkstra, u, x)
  add_test_node_edge(dijkstra, u, y)
  add_test_node_edge(dijkstra, u, z)
  assert_eq(dijkstra.num_edges(), 9)
  assert_eq(dijkstra.num_vertices(), 6)
  dijkstra.run(dijkstra.index_of(u))
  assert_eq(dijkstra.get_predecessors(), [0, 0, 0, 0, 0, 0])
}

///|
test "unit_tests/extractor/area/dijkstra.cpp::area_util_test/area_dijkstra_stable_tie_break_test" {
  let build = (z_first : Bool) => {
    let dijkstra = @area_core.Dijkstra::new()
    dijkstra.add_edge(0, 1, 1.0)
    dijkstra.add_edge(5, 6, 1.0)
    dijkstra.add_edge(7, 8, 1.0)
    if z_first {
      dijkstra.add_edge(1, 3, 1.0)
      dijkstra.add_edge(1, 2, 1.0)
      dijkstra.add_edge(1, 4, 1.0)
    } else {
      dijkstra.add_edge(1, 2, 1.0)
      dijkstra.add_edge(1, 4, 1.0)
      dijkstra.add_edge(1, 3, 1.0)
    }
    dijkstra.add_edge(2, 5, 1.0)
    dijkstra.add_edge(3, 5, 1.0)
    dijkstra.add_edge(4, 7, 2.0)
    dijkstra.add_edge(3, 7, 2.0)
    dijkstra
  }
  let first = build(false)
  let second = build(true)
  first.run(first.index_of(0))
  second.run(second.index_of(0))
  let predecessors_first = first.get_predecessors()
  let predecessors_second = second.get_predecessors()
  assert_eq(predecessors_first[first.index_of(5)], first.index_of(2))
  assert_eq(predecessors_first[first.index_of(7)], first.index_of(3))
  assert_eq(predecessors_second[second.index_of(5)], second.index_of(2))
  assert_eq(predecessors_second[second.index_of(7)], second.index_of(3))
}

///|
test "unit_tests/extractor/area/dijkstra.cpp::area_util_test/area_dijkstra_equal_distance_tie_break_test" {
  let dijkstra : @area_core.Dijkstra[Int32] = @area_core.Dijkstra::new()
  dijkstra.add_edge(0, 2, 1.0)
  dijkstra.add_edge(0, 1, 1.0)
  dijkstra.add_edge(1, 3, 1.0)
  dijkstra.add_edge(2, 3, 1.0)
  dijkstra.run(dijkstra.index_of(0))
  assert_eq(dijkstra.get_predecessors(), [0, 0, 0, 2])
}

///|
test "unit_tests/extractor/area/dijkstra.cpp::area_util_test/area_dijkstra_leaves_no_cycle_in_the_predecessors" {
  let dijkstra : @area_core.Dijkstra[Int32] = @area_core.Dijkstra::new()
  dijkstra.add_edge(10, 3, 1.0)
  dijkstra.add_edge(10, 2, 1.0)
  dijkstra.add_edge(3, 2, 0.0)
  let source = dijkstra.index_of(10)
  dijkstra.run(source)
  let predecessors = dijkstra.get_predecessors()
  for start in 0..<dijkstra.num_vertices() {
    let mut vertex = start
    let mut steps = 0
    while vertex != source && vertex != predecessors[vertex] {
      vertex = predecessors[vertex]
      steps += 1
      assert_true(steps <= dijkstra.num_vertices())
    }
  }
  assert_close_percent(
    dijkstra.get_distances()[dijkstra.index_of(3)],
    1.0,
    0.000000001,
  )
  assert_close_percent(
    dijkstra.get_distances()[dijkstra.index_of(2)],
    1.0,
    0.000000001,
  )
  assert_eq(predecessors[dijkstra.index_of(3)], source)
  assert_eq(predecessors[dijkstra.index_of(2)], dijkstra.index_of(3))
}
