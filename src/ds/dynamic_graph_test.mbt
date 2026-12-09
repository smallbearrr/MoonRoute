// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/dynamic_graph.cpp

///|
#derive(Eq, Debug)
pub(all) struct TestData {
  id : @base.EdgeID
}

///|
fn simple_graph() -> @ds.DynamicGraph[TestData] {
  let edges = [
    @ds.InputEdge::{ source: 0, target: 1, data: TestData::{ id: 1, }, },
    @ds.InputEdge::{ source: 3, target: 0, data: TestData::{ id: 2, }, },
    @ds.InputEdge::{ source: 3, target: 0, data: TestData::{ id: 5, }, },
    @ds.InputEdge::{ source: 3, target: 4, data: TestData::{ id: 3, }, },
    @ds.InputEdge::{ source: 4, target: 3, data: TestData::{ id: 4, }, },
  ]
  @ds.DynamicGraph::from_edges(5, edges)
}

///|
test "unit_tests/util/dynamic_graph.cpp::dynamic_graph/find_test" {
  let graph = simple_graph()
  let mut edge = graph.find_edge(0, 1)
  assert_eq(graph.get_edge_data(edge).id, 1)

  edge = graph.find_edge(1, 0)
  assert_eq(edge, @base.SPECIAL_EDGEID)

  edge = graph.find_edge_in_either_direction(1, 0)
  assert_eq(graph.get_edge_data(edge).id, 1)

  let (reverse_edge, is_reverse) = graph.find_edge_indicate_if_reverse(1, 0)
  assert_eq(graph.get_edge_data(reverse_edge).id, 1)
  assert_true(is_reverse)

  assert_eq(graph.find_edge(3, 1), @base.SPECIAL_EDGEID)
  assert_eq(graph.find_edge(0, 4), @base.SPECIAL_EDGEID)

  edge = graph.find_edge(3, 4)
  assert_eq(graph.get_edge_data(edge).id, 3)
  edge = graph.find_edge_in_either_direction(3, 4)
  assert_eq(graph.get_edge_data(edge).id, 3)

  edge = graph.find_edge(3, 0)
  assert_eq(graph.get_edge_data(edge).id, 2)
}

///|
test "unit_tests/util/dynamic_graph.cpp::dynamic_graph/renumber_test" {
  let graph = simple_graph()
  graph.renumber([1, 3, 4, 0, 2])

  let mut edge = graph.find_edge(1, 3)
  assert_true(edge != @base.SPECIAL_EDGEID)
  assert_eq(graph.get_edge_data(edge).id, 1)

  assert_eq(graph.find_edge(3, 1), @base.SPECIAL_EDGEID)
  edge = graph.find_edge_in_either_direction(3, 1)
  assert_eq(graph.get_edge_data(edge).id, 1)

  let (reverse_edge, is_reverse) = graph.find_edge_indicate_if_reverse(3, 1)
  assert_eq(graph.get_edge_data(reverse_edge).id, 1)
  assert_true(is_reverse)

  assert_eq(graph.find_edge(0, 3), @base.SPECIAL_EDGEID)
  assert_eq(graph.find_edge(1, 2), @base.SPECIAL_EDGEID)

  edge = graph.find_edge(0, 2)
  assert_eq(graph.get_edge_data(edge).id, 3)
  edge = graph.find_edge_in_either_direction(0, 2)
  assert_eq(graph.get_edge_data(edge).id, 3)

  edge = graph.find_edge(0, 1)
  assert_eq(graph.get_edge_data(edge).id, 2)
}

///|
test "unit_tests/util/dynamic_graph.cpp::dynamic_graph/filter_test" {
  let edges = [
    @ds.InputEdge::{ source: 0, target: 1, data: TestData::{ id: 1, }, },
    @ds.InputEdge::{ source: 3, target: 0, data: TestData::{ id: 2, }, },
    @ds.InputEdge::{ source: 3, target: 0, data: TestData::{ id: 5, }, },
    @ds.InputEdge::{ source: 3, target: 4, data: TestData::{ id: 3, }, },
    @ds.InputEdge::{ source: 4, target: 1, data: TestData::{ id: 1, }, },
    @ds.InputEdge::{ source: 4, target: 3, data: TestData::{ id: 4, }, },
  ]
  let graph = @ds.DynamicGraph::from_edges(5, edges)
  let filtered = graph.filter(node => node == 0 || node == 1 || node == 4)

  assert_eq(filtered.get_adjacent_edge_range(0).size(), 1)
  assert_eq(
    filtered.get_adjacent_edge_range(0).front(),
    filtered.find_edge(0, 1).to_int(),
  )
  assert_eq(filtered.get_adjacent_edge_range(1).size(), 0)
  assert_eq(filtered.get_adjacent_edge_range(2).size(), 0)
  assert_eq(filtered.get_adjacent_edge_range(3).size(), 0)
  assert_eq(filtered.get_adjacent_edge_range(4).size(), 1)
  assert_eq(
    filtered.get_adjacent_edge_range(4).front(),
    filtered.find_edge(4, 1).to_int(),
  )
}

///|
test "unit_tests/util/dynamic_graph.cpp::dynamic_graph/edge_list_limit_test" {
  let empty : @ds.DynamicGraph[TestData] = @ds.DynamicGraph::new()
  assert_eq(empty.get_number_of_nodes(), 0)
  assert_eq(empty.get_number_of_edges(), 0)

  let graph : @ds.DynamicGraph[TestData] = @ds.DynamicGraph::new_with_edge_limit(
    2, 65535,
  )
  let mut threw = false
  for id in 0..<65535 {
    let _ = graph.insert_edge(0, 1, TestData::{ id: id.to_uint(), }) catch {
      @base.Exception::Exception(_) => {
        threw = true
        break
      }
    }
  }
  assert_true(threw)
  assert_true(graph.get_edge_capacity() < 65535)
  assert_true(graph.get_number_of_edges() < graph.get_edge_capacity())
}
