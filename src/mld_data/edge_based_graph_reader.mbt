// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/edge_based_graph_reader.hpp

///|
pub(open) trait EdgeBasedGraphReaderOutput {
  fn from_edge(@base.NodeID, @base.NodeID, @model.EdgeData) -> Self
}

///|
pub impl EdgeBasedGraphReaderOutput for @model.EdgeBasedEdge with fn from_edge(
  source,
  target,
  data,
) {
  @model.EdgeBasedEdge::with_data(
    source,
    target,
    @model.EdgeData::with_values(
      data.turn_id,
      data.weight,
      data.distance,
      data.duration,
      data.forward,
      data.backward,
    ),
  )
}

///|
pub impl EdgeBasedGraphReaderOutput for DynamicEdgeBasedGraphEdge with fn from_edge(
  source,
  target,
  data,
) {
  dynamic_edge_based_graph_edge(
    source,
    target,
    data=EdgeBasedGraphEdgeData::from_base(data),
  )
}

///|
pub fn split_bidirectional_edges(
  edges : ArrayView[@model.EdgeBasedEdge],
) -> Array[@model.EdgeBasedEdge] {
  let directed : Array[@model.EdgeBasedEdge] = []
  for edge in edges {
    if edge.data.weight == @base.invalid_edge_weight {
      continue
    }
    let weight = if @base.from_alias(edge.data.weight) < 1 {
      @base.to_alias(1)
    } else {
      edge.data.weight
    }
    directed.push(
      @model.EdgeBasedEdge::with_values(
        edge.source,
        edge.target,
        edge.data.turn_id,
        weight,
        edge.data.duration,
        edge.data.distance,
        edge.data.forward,
        edge.data.backward,
      ),
    )
    directed.push(
      @model.EdgeBasedEdge::with_values(
        edge.target,
        edge.source,
        edge.data.turn_id,
        weight,
        edge.data.duration,
        edge.data.distance,
        edge.data.backward,
        edge.data.forward,
      ),
    )
  }
  directed
}

///|
pub fn[OutputEdge : EdgeBasedGraphReaderOutput] prepare_edges_for_usage_in_graph(
  input_edges : ArrayView[@model.EdgeBasedEdge],
) -> Array[OutputEdge] {
  let edges = input_edges.map(edge => {
    @model.EdgeBasedEdge::with_values(
      edge.source,
      edge.target,
      edge.data.turn_id,
      edge.data.weight,
      edge.data.duration,
      edge.data.distance,
      edge.data.forward,
      edge.data.backward,
    )
  })
  edges.sort_by((left, right) => {
    if left.source != right.source {
      left.source.compare(right.source)
    } else if left.target != right.target {
      left.target.compare(right.target)
    } else if left.data.forward != right.data.forward {
      right.data.forward.compare(left.data.forward)
    } else {
      @base.from_alias(left.data.weight).compare(
        @base.from_alias(right.data.weight),
      )
    }
  })

  let output : Array[OutputEdge] = []
  let mut begin = 0
  while begin < edges.length() {
    let source = edges[begin].source
    let target = edges[begin].target
    let mut end = begin + 1
    while end < edges.length() &&
          edges[end].source == source &&
          edges[end].target == target {
      end += 1
    }

    if source != target {
      let mut first_backward = begin
      while first_backward < end && !edges[first_backward].data.backward {
        first_backward += 1
      }
      if first_backward == begin {
        output.push(
          OutputEdge::from_edge(source, target, edges[first_backward].data),
        )
      } else if first_backward == end {
        output.push(OutputEdge::from_edge(source, target, edges[begin].data))
      } else if edges[begin].data.weight == edges[first_backward].data.weight {
        let merged = @model.EdgeData::with_values(
          edges[begin].data.turn_id,
          edges[begin].data.weight,
          edges[begin].data.distance,
          edges[begin].data.duration,
          edges[begin].data.forward,
          true,
        )
        output.push(OutputEdge::from_edge(source, target, merged))
      } else {
        output.push(OutputEdge::from_edge(source, target, edges[begin].data))
        output.push(
          OutputEdge::from_edge(source, target, edges[first_backward].data),
        )
      }
    }
    begin = end
  }
  output
}

///|
pub fn graph_to_edges(
  edge_based_graph : DynamicEdgeBasedGraph,
) -> Array[@model.EdgeBasedEdge] {
  let mut max_turn_id = 0U
  for node in 0..<edge_based_graph.get_number_of_nodes() {
    let node_id = node.reinterpret_as_uint()
    let range = edge_based_graph.get_adjacent_edge_range(node_id)
    for edge in range.first..<range.last {
      let edge_id = edge.reinterpret_as_uint()
      let data = edge_based_graph.get_edge_data(edge_id)
      max_turn_id = max_turn_id.max(data.base.turn_id)
    }
  }

  let edges = Array::makei(max_turn_id.reinterpret_as_int() + 1, _ => {
    @model.EdgeBasedEdge::new()
  })
  for node in 0..<edge_based_graph.get_number_of_nodes() {
    let node_id = node.reinterpret_as_uint()
    let range = edge_based_graph.get_adjacent_edge_range(node_id)
    for edge in range.first..<range.last {
      let edge_id = edge.reinterpret_as_uint()
      let data = edge_based_graph.get_edge_data(edge_id)
      if data.base.forward {
        let target = edge_based_graph.get_target(edge_id)
        let edge_record = @model.EdgeBasedEdge::with_values(
          node_id,
          target,
          data.base.turn_id,
          data.base.weight,
          data.base.duration,
          data.base.distance,
          true,
          false,
        )
        edges[data.base.turn_id.reinterpret_as_int()] = edge_record
      }
    }
  }
  edges
}

///|
pub fn load_edge_based_graph(path : String) -> DynamicEdgeBasedGraph raise {
  let (number_of_nodes, edges, checksum) = @model.read_edge_based_graph(path)
  let directed = split_bidirectional_edges(edges[:])
  let prepared = prepare_edges_for_usage_in_graph(directed[:])
  DynamicEdgeBasedGraph::from_edges(
    number_of_nodes,
    prepared[:],
    connectivity_checksum=checksum,
  )
}
