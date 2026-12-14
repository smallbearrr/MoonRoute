// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/graph_contractor_adaptors.hpp

///|
pub(open) trait ContractorInputEdge {
  fn as_contractor_edge(Self) -> ContractorEdge
}

///|
pub impl ContractorInputEdge for ContractorEdge with fn as_contractor_edge(self) {
  self
}

///|
fn merge_direction(
  best : ContractorEdgeData,
  edge : ContractorEdgeData,
) -> ContractorEdgeData {
  {
    ..best,
    weight: @base.to_alias(best.weight.value().min(edge.weight.value())),
    duration: @base.to_alias(best.duration.value().min(edge.duration.value())),
    distance: if best.distance.value() < edge.distance.value() {
      best.distance
    } else {
      edge.distance
    },
  }
}

///|
pub fn[Input : ContractorInputEdge] to_contractor_graph(
  number_of_nodes : @base.NodeID,
  input_edges : ArrayView[Input],
) -> ContractorGraph {
  let edges : Array[ContractorEdge] = Array(capacity=input_edges.length() * 2)
  for input in input_edges {
    let { source, target, data, } = input.as_contractor_edge()
    if data.weight == @base.invalid_edge_weight {
      continue
    }
    let weight = data.weight.value().max(1)
    if weight > 24 * 60 * 60 * 10 {
      @base.Log::new(LogWarning)
      .write("Edge weight large -> \{weight} : \{source} -> \{target}")
      .flush()
    }
    let forward = {
      ..data,
      weight: @base.to_alias(weight),
      original_edges: 1,
      shortcut: false,
    }
    edges.push({ source, target, data: forward, })
    let reverse = { ..forward, forward: data.backward, backward: data.forward, }
    edges.push({ source: target, target: source, data: reverse, })
  }
  edges.sort_by((left, right) => {
    if left.source == right.source {
      left.target.compare(right.target)
    } else {
      left.source.compare(right.source)
    }
  })

  let mut kept_count = 0
  let mut index = 0
  while index < edges.length() {
    let { source, target, data, } = edges[index]
    if source == target {
      index += 1
      continue
    }
    let mut forward = ContractorEdgeData::new(
      @base.invalid_edge_weight,
      @base.maximal_edge_duration,
      @base.maximal_edge_distance,
      1,
      data.id,
      false,
      true,
      false,
    )
    let mut reverse = { ..forward, forward: false, backward: true, }
    while index < edges.length() &&
          edges[index].source == source &&
          edges[index].target == target {
      let data = edges[index].data
      if data.forward {
        forward = merge_direction(forward, data)
      }
      if data.backward {
        reverse = merge_direction(reverse, data)
      }
      index += 1
    }
    if forward.weight == reverse.weight {
      if forward.weight != @base.invalid_edge_weight {
        let data = { ..forward, backward: true, }
        edges[kept_count] = { source, target, data, }
        kept_count += 1
      }
    } else {
      if forward.weight != @base.invalid_edge_weight {
        edges[kept_count] = { source, target, data: forward, }
        kept_count += 1
      }
      if reverse.weight != @base.invalid_edge_weight {
        edges[kept_count] = { source, target, data: reverse, }
        kept_count += 1
      }
    }
  }
  let merged_count = edges.length() - kept_count
  @base.Log::new(LogInfo)
  .write("merged \{merged_count} edges out of \{edges.length()}")
  .flush()
  ContractorGraph::from_edges(number_of_nodes, edges[:kept_count])
}

///|
pub(open) trait ContractorGraphView {
  fn node_count(Self) -> Int32
  fn edge_count(Self) -> Int32
  fn begin_edges(Self, @base.NodeID) -> Int32
  fn end_edges(Self, @base.NodeID) -> Int32
  fn edge_target(Self, @base.EdgeID) -> @base.NodeID
  fn contractor_edge_data(Self, @base.EdgeID) -> ContractorEdgeData
}

///|
pub impl ContractorGraphView for ContractorGraph with fn node_count(self) {
  self.get_number_of_nodes()
}

///|
pub impl ContractorGraphView for ContractorGraph with fn edge_count(self) {
  self.get_number_of_edges()
}

///|
pub impl ContractorGraphView for ContractorGraph with fn begin_edges(self, node) {
  self.begin_edges(node)
}

///|
pub impl ContractorGraphView for ContractorGraph with fn end_edges(self, node) {
  self.end_edges(node)
}

///|
pub impl ContractorGraphView for ContractorGraph with fn edge_target(self, edge) {
  self.get_target(edge)
}

///|
pub impl ContractorGraphView for ContractorGraph with fn contractor_edge_data(
  self,
  edge,
) {
  self.get_edge_data(edge)
}

///|
/// Defines the output edge representation and its sort order.
pub(open) trait ContractorOutputEdge: Compare {
  /// Size of one edge in the output representation, used for the conversion log.
  fn byte_width() -> Int32
  fn default_edge() -> Self
  fn from_contractor_edge(@base.NodeID, @base.NodeID, ContractorEdgeData) -> Self
}

///|
pub impl ContractorOutputEdge for @ch_data.QueryEdge with fn byte_width() {
  // Two node IDs and four 32-bit words of edge data.
  24
}

///|
pub impl ContractorOutputEdge for @ch_data.QueryEdge with fn default_edge() {
  @ch_data.QueryEdge::default()
}

///|
pub impl ContractorOutputEdge for @ch_data.QueryEdge with fn from_contractor_edge(
  source,
  target,
  data,
) {
  // The maximum signed 32-bit turn ID is reserved.
  let query_data = @ch_data.EdgeData::new(
    data.id,
    data.shortcut,
    data.weight,
    data.duration,
    data.distance,
    data.forward,
    data.backward,
  )
  @ch_data.QueryEdge::new(source, target, query_data)
}

///|
/// Converts the graph to edges sorted by the requested output type's `Compare`.
pub fn[Edge : ContractorOutputEdge, Graph : ContractorGraphView] to_edges(
  graph : Graph,
) -> Array[Edge] {
  let edge_count = graph.edge_count()
  let expected_bytes = edge_count.to_int64() * Edge::byte_width().to_int64()
  @base.Log::new(LogInfo)
  .write(
    "Converting contracted graph with \{edge_count} to edge list (\{expected_bytes} bytes)",
  )
  .flush()
  let edges = Array::makei(edge_count, _ => Edge::default_edge())

  let progress_log = @base.UnbufferedLog::new(LogInfo).write(
    "Getting edges of minimized graph ",
  )
  let node_count = graph.node_count()
  let progress = @base.Percent::new(
    progress_log.log,
    node_count.reinterpret_as_uint(),
    is_terminal=@sys.stdout_isatty,
  )
  let mut edge_index = 0
  for node in 0..<node_count {
    let source = node.reinterpret_as_uint()
    progress.print_status(source)
    for index in graph.begin_edges(source)..<graph.end_edges(source) {
      let edge = index.reinterpret_as_uint()
      let target = graph.edge_target(edge)
      let data = graph.contractor_edge_data(edge)
      // The target must be a valid node ID.
      edges[edge_index] = Edge::from_contractor_edge(source, target, data)
      edge_index += 1
    }
  }
  // The number of visited edges should equal the advertised count.
  // Flush at the end of the progress log statement, after traversal.
  progress_log.flush()
  edges.sort()
  edges
}
