// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/static_graph.cpp

///|
struct StaticGraphTestData {
  id : @base.EdgeID
}

///|
struct StaticGraphTestRng {
  state : Array[UInt32]
  mut index : Int32
}

///|
fn StaticGraphTestRng::new() -> StaticGraphTestRng {
  let state = Array::make(624, 0U)
  state[0] = 0xdeadbeefU
  for index in 1..<624 {
    let previous = state[index - 1]
    state[index] = 1812433253U * (previous ^ (previous >> 30)) + index.to_uint()
  }
  { state, index: 624, }
}

///|
fn StaticGraphTestRng::next(self : StaticGraphTestRng) -> UInt32 {
  if self.index == 624 {
    for index in 0..<227 {
      let value = (self.state[index] & 0x80000000U) |
        (self.state[index + 1] & 0x7fffffffU)
      self.state[index] = self.state[index + 397] ^
        (value >> 1) ^
        (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    }
    for index in 227..<623 {
      let value = (self.state[index] & 0x80000000U) |
        (self.state[index + 1] & 0x7fffffffU)
      self.state[index] = self.state[index - 227] ^
        (value >> 1) ^
        (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    }
    let value = (self.state[623] & 0x80000000U) | (self.state[0] & 0x7fffffffU)
    self.state[623] = self.state[396] ^
      (value >> 1) ^
      (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    self.index = 0
  }
  let mut value = self.state[self.index]
  self.index += 1
  value = value ^ (value >> 11)
  value = value ^ ((value << 7) & 0x9d2c5680U)
  value = value ^ ((value << 15) & 0xefc60000U)
  value ^ (value >> 18)
}

///|
fn StaticGraphTestRng::next_below(
  self : StaticGraphTestRng,
  bound : UInt32,
) -> UInt32 {
  let threshold = (0U - bound) % bound
  for ;; {
    let product = self.next().to_uint64() * bound.to_uint64()
    if product.to_uint() >= threshold {
      return (product >> 32).to_uint()
    }
  }
}

///|
fn static_graph_test_graph() -> StaticGraph[StaticGraphTestData] {
  let edges = [
    SortableEdgeWithData::{
      source: 0,
      target: 1,
      data: StaticGraphTestData::{ id: 1, },
    },
    SortableEdgeWithData::{
      source: 3,
      target: 0,
      data: StaticGraphTestData::{ id: 2, },
    },
    SortableEdgeWithData::{
      source: 3,
      target: 0,
      data: StaticGraphTestData::{ id: 5, },
    },
    SortableEdgeWithData::{
      source: 3,
      target: 4,
      data: StaticGraphTestData::{ id: 3, },
    },
    SortableEdgeWithData::{
      source: 4,
      target: 3,
      data: StaticGraphTestData::{ id: 4, },
    },
  ]
  StaticGraph::new(5, edges)
}

///|
test "unit_tests/util/static_graph.cpp::static_graph/array_test" {
  let nodes : Array[NodeArrayEntry] = []
  let edges : Array[EdgeArrayEntry[StaticGraphTestData]] = []
  let rng = StaticGraphTestRng::new()
  let offsets : Array[UInt32] = Array(capacity=101)
  for _ in 0..<100 {
    offsets.push(rng.next_below(500U))
  }
  offsets.sort()
  offsets.push(500U)
  for offset in offsets {
    nodes.push({ first_edge: offset, })
  }
  for _ in 0..<500 {
    edges.push({
      target: rng.next_below(100U),
      data: { id: edges.length().to_uint(), },
    })
  }
  let graph = StaticGraph::from_arrays(nodes, edges)
  assert_eq(graph.get_number_of_nodes(), 100)
  assert_eq(graph.get_number_of_edges(), 500)
  for node in 0..<100 {
    assert_eq(graph.begin_edges(node.to_uint()), nodes[node].first_edge)
    assert_eq(graph.end_edges(node.to_uint()), nodes[node + 1].first_edge)
    assert_eq(
      graph.get_out_degree(node.to_uint()),
      (nodes[node + 1].first_edge - nodes[node].first_edge).reinterpret_as_int(),
    )
  }
}

///|
test "unit_tests/util/static_graph.cpp::static_graph/find_test" {
  let graph = static_graph_test_graph()
  let mut edge = graph.find_edge(0, 1)
  assert_eq(graph.get_edge_data(edge).id, 1U)
  assert_eq(graph.find_edge(1, 0), @base.SPECIAL_EDGEID)
  edge = graph.find_edge_in_either_direction(1, 0)
  assert_eq(graph.get_edge_data(edge).id, 1U)
  let (reverse_edge, reverse) = graph.find_edge_indicate_if_reverse(1, 0)
  assert_eq(graph.get_edge_data(reverse_edge).id, 1U)
  assert_true(reverse)
  assert_eq(graph.find_edge(3, 1), @base.SPECIAL_EDGEID)
  assert_eq(graph.find_edge(0, 4), @base.SPECIAL_EDGEID)
  assert_eq(graph.get_edge_data(graph.find_edge(3, 4)).id, 3U)
  assert_eq(
    graph.get_edge_data(graph.find_edge_in_either_direction(3, 4)).id,
    3U,
  )
  assert_eq(graph.get_edge_data(graph.find_edge(3, 0)).id, 2U)
}

///|
test "unit_tests/util/static_graph.cpp::static_graph/renumber_test" {
  let graph = static_graph_test_graph()
  graph.renumber([1U, 3U, 4U, 0U, 2U])
  let edge = graph.find_edge(1, 3)
  assert_true(edge != @base.SPECIAL_EDGEID)
  assert_eq(graph.get_edge_data(edge).id, 1U)
  assert_eq(graph.find_edge(3, 1), @base.SPECIAL_EDGEID)
  let (reverse_edge, reverse) = graph.find_edge_indicate_if_reverse(3, 1)
  assert_eq(graph.get_edge_data(reverse_edge).id, 1U)
  assert_true(reverse)
  assert_eq(graph.find_edge(0, 3), @base.SPECIAL_EDGEID)
  assert_eq(graph.find_edge(1, 2), @base.SPECIAL_EDGEID)
  assert_eq(
    graph.get_edge_data(graph.find_edge_in_either_direction(0, 2)).id,
    3U,
  )
  assert_eq(graph.get_edge_data(graph.find_edge(0, 2)).id, 3U)
  assert_eq(graph.get_edge_data(graph.find_edge(0, 1)).id, 2U)
}

///|
test "unit_tests/util/static_graph.cpp::static_graph/target_test" {
  let graph = StaticGraph::new(4, [
    SortableEdgeWithData::{
      source: 0,
      target: 1,
      data: StaticGraphTestData::{ id: 1, },
    },
    SortableEdgeWithData::{
      source: 3,
      target: 0,
      data: StaticGraphTestData::{ id: 2, },
    },
  ])
  assert_eq(graph.get_target(graph.find_edge(3, 0)), 0U)
}
