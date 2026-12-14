// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/graph_contractor_adaptors.hpp

///|
fn adaptor_input_edge(
  source : UInt32,
  target : UInt32,
  weight : Int32,
  duration : Int32,
  distance : Float,
) -> @contract.ContractorEdge {
  {
    source,
    target,
    data: @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(duration),
      @base.to_alias(distance),
      1,
      7,
      false,
      true,
      false,
    ),
  }
}

///|
test "parallel contractor edges keep independent directional minima" {
  let graph = @contract.to_contractor_graph(4, [
    adaptor_input_edge(0, 1, 5, 9, 3.0),
    adaptor_input_edge(0, 1, 6, 2, 5.0),
    adaptor_input_edge(1, 0, 5, 13, 4.0),
    adaptor_input_edge(0, 2, 0, 6, 2.0),
    adaptor_input_edge(2, 0, 4, 8, 1.0),
    adaptor_input_edge(1, 1, 2, 1, 1.0),
    adaptor_input_edge(3, 0, @base.invalid_edge_weight.value(), 1, 1.0),
  ])
  assert_eq(graph.get_number_of_nodes(), 4)
  assert_eq(graph.get_number_of_edges(), 6)
  assert_eq(graph.get_out_degree(1), 1)
  assert_eq(graph.get_out_degree(3), 0)

  let edges : Array[@ch_data.QueryEdge] = @contract.to_edges(graph)
  assert_eq(edges.map(edge => (edge.source, edge.target)), [
    (0U, 1U),
    (0U, 2U),
    (0U, 2U),
    (1U, 0U),
    (2U, 0U),
    (2U, 0U),
  ])
  let forward = edges[0].data
  assert_eq(forward.weight.value(), 5)
  assert_eq(forward.duration, 2)
  assert_eq(forward.distance.value(), (3.0 : Float))
  assert_eq((forward.forward, forward.backward), (1U, 1U))
  let reverse = edges[3].data
  assert_eq(reverse.duration, 13)
  assert_eq(reverse.distance.value(), (4.0 : Float))
  let separate = [edges[1].data, edges[2].data]
  assert_true(
    separate.any(data => {
      data.weight.value() == 1 && data.forward == 1 && data.backward == 0
    }),
  )
  assert_true(
    separate.any(data => {
      data.weight.value() == 4 && data.forward == 0 && data.backward == 1
    }),
  )
}

///|
priv struct LoggedGraph {
  graph : @contract.ContractorGraph
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn node_count(self) {
  self.graph.get_number_of_nodes()
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn edge_count(self) {
  self.graph.get_number_of_edges()
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn begin_edges(
  self,
  node,
) {
  @base.Log::new(LogInfo).write("Reading adjacency for node \{node}").flush()
  self.graph.begin_edges(node)
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn end_edges(self, node) {
  self.graph.end_edges(node)
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn edge_target(
  self,
  edge,
) {
  self.graph.get_target(edge)
}

///|
impl @contract.ContractorGraphView for LoggedGraph with fn contractor_edge_data(
  self,
  edge,
) {
  self.graph.get_edge_data(edge)
}

///|
test "contractor conversion with progress and adjacency logs" {
  let policy = @base.get_instance()
  let was_muted = policy.is_mute()
  let level = policy.get_level()
  defer {
    policy.set_level(level)
    if was_muted {
      policy.mute()
    }
  }
  policy.unmute()
  policy.set_level(LogInfo)
  let edge = adaptor_input_edge(0, 1, 5, 9, 3.0)
  let graph = @contract.to_contractor_graph(2, [edge, edge])
  let edges : Array[@ch_data.QueryEdge] = @contract.to_edges(LoggedGraph::{
    graph,
  })
  assert_eq(edges.map(edge => (edge.source, edge.target, edge.data.turn_id)), [
    (0U, 1U, 7U),
    (1U, 0U, 7U),
  ])
}

///|
#derive(Eq, Compare, Debug)
priv struct TargetOrderedEdge {
  target : UInt32
  source : UInt32
  turn_id : UInt32
  weight : Int32
  duration : Int32
  distance : Float
  shortcut : Bool
  forward : Bool
  backward : Bool
}

///|
impl @contract.ContractorOutputEdge for TargetOrderedEdge with fn byte_width() {
  28
}

///|
impl @contract.ContractorOutputEdge for TargetOrderedEdge with fn default_edge() {
  {
    target: 0,
    source: 0,
    turn_id: 0,
    weight: 0,
    duration: 0,
    distance: 0.0,
    shortcut: false,
    forward: false,
    backward: false,
  }
}

///|
impl @contract.ContractorOutputEdge for TargetOrderedEdge with fn from_contractor_edge(
  source,
  target,
  data,
) {
  {
    target,
    source,
    turn_id: data.id,
    weight: data.weight.value(),
    duration: data.duration.value(),
    distance: data.distance.value(),
    shortcut: data.shortcut,
    forward: data.forward,
    backward: data.backward,
  }
}

///|
test "contractor conversion respects the caller's output edge type and order" {
  let data = @contract.ContractorEdgeData::new(
    @base.to_alias(5),
    @base.to_alias(1 << 29),
    @base.to_alias(3.5),
    2,
    0x80000007U,
    true,
    false,
    true,
  )
  let input_edges : Array[@ds.InputEdge[@contract.ContractorEdgeData]] = [
    { source: 0, target: 1, data, },
    { source: 1, target: 0, data, },
  ]
  let graph : @contract.ContractorGraph = @contract.ContractorGraph::from_edges(
    2,
    input_edges[:],
  )
  let edges : Array[TargetOrderedEdge] = @contract.to_edges(graph)
  let first : TargetOrderedEdge = {
    target: 0,
    source: 1,
    turn_id: 0x80000007U,
    weight: 5,
    duration: 1 << 29,
    distance: 3.5,
    shortcut: true,
    forward: false,
    backward: true,
  }
  assert_eq(edges, [first, { ..first, target: 1, source: 0, }])

  let query_edges : Array[@ch_data.QueryEdge] = @contract.to_edges(graph)
  assert_eq(query_edges.map(edge => edge.data.turn_id), [
    0x80000007U, 0x80000007U,
  ])
  assert_eq(query_edges.map(edge => edge.data.duration), [1 << 29, 1 << 29])
}
