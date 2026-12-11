// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/node_based_graph.hpp

///|
pub(all) struct NodeBasedEdgeData {
  mut weight : @base.EdgeWeight
  mut duration : @base.EdgeDuration
  mut distance : @base.EdgeDistance
  mut geometry_id : @base.GeometryID
  mut reversed : Bool
  mut flags : NodeBasedEdgeClassification
  mut annotation_data : @base.AnnotationID
}

///|
pub fn NodeBasedEdgeData::new() -> NodeBasedEdgeData {
  {
    weight: @base.invalid_edge_weight,
    duration: @base.invalid_edge_duration,
    distance: @base.invalid_edge_distance,
    geometry_id: @base.GeometryID::new(0, false),
    reversed: false,
    flags: NodeBasedEdgeClassification::new(),
    annotation_data: 0xffffffffU,
  }
}

///|
pub fn NodeBasedEdgeData::with_values(
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  geometry_id : @base.GeometryID,
  reversed : Bool,
  flags : NodeBasedEdgeClassification,
  annotation_data : @base.AnnotationID,
) -> NodeBasedEdgeData {
  {
    weight,
    duration,
    distance,
    geometry_id,
    reversed,
    flags: { ..flags, road_classification: { ..flags.road_classification, }, },
    annotation_data,
  }
}

///|
pub fn NodeBasedEdgeData::copy(self : NodeBasedEdgeData) -> NodeBasedEdgeData {
  NodeBasedEdgeData::with_values(
    self.weight,
    self.duration,
    self.distance,
    self.geometry_id,
    self.reversed,
    self.flags,
    self.annotation_data,
  )
}

///|
pub impl @ds.DynamicGraphDirection for NodeBasedEdgeData with fn is_reversed(
  self,
) {
  self.reversed
}

///|
pub fn can_be_compressed(
  lhs : NodeBasedEdgeData,
  rhs : NodeBasedEdgeData,
  node_data_container : EdgeBasedNodeDataContainer,
) -> Bool {
  if lhs.flags != rhs.flags {
    return false
  }
  let lhs_annotation = node_data_container.get_annotation(lhs.annotation_data)
  let rhs_annotation = node_data_container.get_annotation(rhs.annotation_data)
  if lhs_annotation.is_left_hand_driving != rhs_annotation.is_left_hand_driving {
    return false
  }
  if lhs_annotation.travel_mode != rhs_annotation.travel_mode {
    return false
  }
  lhs_annotation.classes == rhs_annotation.classes
}

///|
pub type NodeBasedDynamicGraph = @ds.DynamicGraph[NodeBasedEdgeData]

///|
pub fn new() -> NodeBasedDynamicGraph {
  @ds.DynamicGraph::new()
}

///|
pub fn with_nodes(nodes : @base.NodeID) -> NodeBasedDynamicGraph {
  @ds.DynamicGraph::with_nodes(nodes)
}

///|
/// Build from edges sorted by source and target, copying data for each slot.
pub fn from_edges(
  nodes : @base.NodeID,
  edges : ArrayView[@ds.InputEdge[NodeBasedEdgeData]],
) -> NodeBasedDynamicGraph {
  let graph = @ds.DynamicGraph::with_nodes(nodes)
  let slots = graph.edge_list
  slots.clear()
  for _ in edges {
    slots.push(empty_node_based_edge_slot())
  }
  let mut edge_index = 0
  for index, node in graph.node_array {
    let node_id = index.reinterpret_as_uint()
    node.first_edge = edge_index
    while edge_index < edges.length() && edges[edge_index].source == node_id {
      let edge = edges[edge_index]
      // The slot already exists and is empty, so this insertion cannot grow storage.
      ignore(try! graph.insert_edge(node_id, edge.target, edge.data.copy()))
      edge_index += 1
    }
  }
  graph
}

///|
pub fn copy(graph : NodeBasedDynamicGraph) -> NodeBasedDynamicGraph {
  // Filtering initializes independent node storage and keeps the edge count.
  let copied = graph.filter(_ => false)
  for index, node in graph.node_array {
    copied.node_array[index] = { ..node, }
  }
  for edge in graph.edge_list {
    copied.edge_list.push(copy_node_based_edge_slot(edge))
  }
  copied
}

///|
fn copy_node_based_edge_slot(
  edge : @ds.DynamicEdge[NodeBasedEdgeData],
) -> @ds.DynamicEdge[NodeBasedEdgeData] {
  { ..edge, data: edge.data.map(data => data.copy()), }
}

///|
pub fn get_number_of_nodes(graph : NodeBasedDynamicGraph) -> Int32 {
  graph.get_number_of_nodes()
}

///|
pub fn get_number_of_edges(graph : NodeBasedDynamicGraph) -> Int32 {
  graph.get_number_of_edges()
}

///|
pub fn get_edge_capacity(graph : NodeBasedDynamicGraph) -> Int32 {
  graph.get_edge_capacity()
}

///|
pub fn get_out_degree(
  graph : NodeBasedDynamicGraph,
  node : @base.NodeID,
) -> Int32 {
  graph.get_out_degree(node)
}

///|
pub fn get_directed_out_degree(
  graph : NodeBasedDynamicGraph,
  node : @base.NodeID,
) -> Int32 {
  graph.get_directed_out_degree(node)
}

///|
pub fn get_target(
  graph : NodeBasedDynamicGraph,
  edge : @ds.EdgeIterator,
) -> @base.NodeID {
  graph.get_target(edge)
}

///|
pub fn set_target(
  graph : NodeBasedDynamicGraph,
  edge : @ds.EdgeIterator,
  node : @base.NodeID,
) -> Unit {
  graph.set_target(edge, node)
}

///|
pub fn get_edge_data(
  graph : NodeBasedDynamicGraph,
  edge : @ds.EdgeIterator,
) -> NodeBasedEdgeData {
  graph.get_edge_data(edge)
}

///|
pub fn begin_edges(graph : NodeBasedDynamicGraph, node : @base.NodeID) -> Int32 {
  graph.begin_edges(node)
}

///|
pub fn end_edges(graph : NodeBasedDynamicGraph, node : @base.NodeID) -> Int32 {
  graph.end_edges(node)
}

///|
pub fn get_adjacent_edge_range(
  graph : NodeBasedDynamicGraph,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  graph.get_adjacent_edge_range(node)
}

///|
pub fn insert_node(graph : NodeBasedDynamicGraph) -> @base.NodeID {
  graph.insert_node()
}

///|
fn empty_node_based_edge_slot() -> @ds.DynamicEdge[NodeBasedEdgeData] {
  { target: @base.SPECIAL_NODEID, data: None, }
}

///|
pub fn insert_edge(
  graph : NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
  data : NodeBasedEdgeData,
) -> @ds.EdgeIterator raise @base.Exception {
  let slots = graph.edge_list
  let node = graph.node_array[from.reinterpret_as_int()]
  let first = node.first_edge
  let end = first + node.edges
  let relocated = if (end == slots.length() || !graph.is_dummy(end)) &&
    (first == 0 || !graph.is_dummy(first - 1)) {
    // Keep each live slot before the insertion clears its old index.
    Array::makei(node.edges, offset => { ..slots[first + offset], })
  } else {
    []
  }
  let edge = graph.insert_edge(from, to, data.copy())
  for offset, slot in relocated {
    slots[node.first_edge + offset] = slot
  }
  edge
}

///|
pub fn delete_edge(
  graph : NodeBasedDynamicGraph,
  source : @base.NodeID,
  edge : Int32,
) -> Unit {
  let last = graph.end_edges(source) - 1
  if edge == last {
    graph.delete_edge(source, edge)
  } else {
    let slots = graph.edge_list
    // Keep the moved slot before the deletion clears its old index.
    let moved = { ..slots[last], }
    graph.delete_edge(source, edge)
    slots[edge] = moved
  }
}

///|
pub fn delete_edges_to(
  graph : NodeBasedDynamicGraph,
  source : @base.NodeID,
  target : @base.NodeID,
) -> Int32 {
  let mut deleted = 0
  let mut edge = graph.begin_edges(source)
  while edge < graph.end_edges(source) {
    if graph.get_target(edge.reinterpret_as_uint()) == target {
      delete_edge(graph, source, edge)
      deleted += 1
    } else {
      edge += 1
    }
  }
  deleted
}

///|
pub fn find_edge(
  graph : NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  graph.find_edge(from, to)
}

///|
pub fn find_edge_in_either_direction(
  graph : NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  graph.find_edge_in_either_direction(from, to)
}

///|
pub fn find_edge_indicate_if_reverse(
  graph : NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> (@ds.EdgeIterator, Bool) {
  graph.find_edge_indicate_if_reverse(from, to)
}

///|
pub fn filter(
  graph : NodeBasedDynamicGraph,
  keep_node : (@base.NodeID) -> Bool,
) -> NodeBasedDynamicGraph {
  let filtered = graph.filter(keep_node)
  for index, edge in filtered.edge_list {
    filtered.edge_list[index] = copy_node_based_edge_slot(edge)
  }
  filtered
}

///|
pub fn renumber(
  graph : NodeBasedDynamicGraph,
  old_to_new_node : ArrayView[@base.NodeID],
) -> Unit raise @base.Exception {
  graph.renumber(old_to_new_node)
}

///|
pub fn node_based_dynamic_graph_from_edges(
  number_of_nodes : @base.NodeID,
  input_edge_list : ArrayView[NodeBasedEdge],
) -> NodeBasedDynamicGraph {
  // Input edges are forward and connect distinct endpoints.
  let compressed : Array[@ds.CompressedEdge[NodeBasedEdge]] = input_edge_list.map(edge => {
      source: edge.source,
      target: edge.target,
      forward: edge.flags.forward,
      is_split: edge.flags.is_split,
      backward: edge.flags.backward,
      data: edge,
    },
  )
  let directed = @ds.directed_edges_from_compressed(compressed, edge => {
    edge.data
  })
  directed.sort_by((lhs, rhs) => {
    let order = lhs.source.compare(rhs.source)
    if order == 0 {
      lhs.target.compare(rhs.target)
    } else {
      order
    }
  })
  let edges : Array[@ds.InputEdge[NodeBasedEdgeData]] = directed.map(edge => {
    let input = edge.data
    // Weight and duration are positive, and distance is nonnegative.
    {
      source: edge.source,
      target: edge.target,
      data: {
        weight: input.weight,
        duration: input.duration,
        distance: input.distance,
        geometry_id: @base.GeometryID::new(0, false),
        reversed: edge.reversed,
        flags: input.flags,
        annotation_data: input.annotation_data,
      },
    }
  })
  from_edges(number_of_nodes, edges)
}
