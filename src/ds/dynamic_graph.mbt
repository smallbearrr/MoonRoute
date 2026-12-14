// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/dynamic_graph.hpp

///|
pub(all) struct DynamicNode {
  mut first_edge : Int32
  mut edges : Int32
}

///|
pub(all) struct DynamicEdge[EdgeData] {
  mut target : @base.NodeID
  mut data : EdgeData?
}

///|
pub(all) struct InputEdge[EdgeData] {
  source : @base.NodeID
  target : @base.NodeID
  data : EdgeData
}

///|
pub type EdgeIterator = UInt32

///|
pub type NodeIterator = @base.NodeID

///|
pub type EdgeRange = @base.IntegerRange

///|
pub type Node = DynamicNode

///|
pub type Edge[Data] = DynamicEdge[Data]

///|
pub(open) trait DynamicGraphWeight {
  fn distance(Self) -> @base.EdgeWeight
}

///|
pub(open) trait DynamicGraphDirection {
  fn is_reversed(Self) -> Bool
}

///|
pub struct DynamicGraph[EdgeData] {
  pub mut number_of_nodes : Int32
  pub mut number_of_edges : Int32
  edge_index_limit : Int32
  pub mut node_array : Array[DynamicNode]
  pub mut edge_list : Array[DynamicEdge[EdgeData]]
}

///|
pub fn[EdgeData] DynamicGraph::new() -> DynamicGraph[EdgeData] {
  DynamicGraph::with_nodes(0)
}

///|
pub fn[EdgeData] DynamicGraph::with_nodes(
  nodes : @base.NodeID,
) -> DynamicGraph[EdgeData] {
  DynamicGraph::new_with_edge_limit(nodes, @int.MAX_VALUE)
}

///|
pub fn[EdgeData] DynamicGraph::new_with_edge_limit(
  nodes : @base.NodeID,
  edge_index_limit : Int32,
) -> DynamicGraph[EdgeData] {
  let count = nodes.to_int()
  let node_array = Array::makei(count, _ => DynamicNode::{
    first_edge: 0,
    edges: 0,
  })
  let edge_list : Array[DynamicEdge[EdgeData]] = []
  for _ in 0..<count {
    edge_list.push({ target: @base.SPECIAL_NODEID, data: None, })
  }
  {
    number_of_nodes: count,
    number_of_edges: 0,
    edge_index_limit,
    node_array,
    edge_list,
  }
}

///|
pub fn[EdgeData] DynamicGraph::from_edges(
  nodes : @base.NodeID,
  input_edges : ArrayView[InputEdge[EdgeData]],
) -> DynamicGraph[EdgeData] {
  let number_of_nodes = nodes.reinterpret_as_int()
  let next_edge = FixedArray::make(number_of_nodes.max(0), 0)
  let source_limit = next_edge.length().reinterpret_as_uint()
  for input_edge in input_edges {
    if input_edge.source < source_limit {
      next_edge[input_edge.source.reinterpret_as_int()] += 1
    }
  }

  let node_array : Array[DynamicNode] = Array(capacity=next_edge.length())
  let mut number_of_edges = 0
  for source in 0..<next_edge.length() {
    let edges = next_edge[source]
    node_array.push({ first_edge: number_of_edges, edges, })
    // Reuse the count as the next write position for this source.
    next_edge[source] = number_of_edges
    number_of_edges += edges
  }

  // Every slot is replaced in input order within its source's range.
  let edge_list : Array[DynamicEdge[EdgeData]] = Array::make(number_of_edges, {
    target: @base.SPECIAL_NODEID,
    data: None,
  })
  for input_edge in input_edges {
    if input_edge.source < source_limit {
      let source = input_edge.source.reinterpret_as_int()
      let index = next_edge[source]
      edge_list[index] = {
        target: input_edge.target,
        data: Some(input_edge.data),
      }
      next_edge[source] = index + 1
    }
  }
  {
    number_of_nodes,
    number_of_edges,
    edge_index_limit: @int.MAX_VALUE,
    node_array,
    edge_list,
  }
}

///|
pub fn[EdgeData] DynamicGraph::get_number_of_nodes(
  self : DynamicGraph[EdgeData],
) -> Int32 {
  self.number_of_nodes
}

///|
pub fn[EdgeData] DynamicGraph::get_number_of_edges(
  self : DynamicGraph[EdgeData],
) -> Int32 {
  self.number_of_edges
}

///|
pub fn[EdgeData] DynamicGraph::get_edge_capacity(
  self : DynamicGraph[EdgeData],
) -> Int32 {
  self.edge_list.length()
}

///|
pub fn[EdgeData] DynamicGraph::get_out_degree(
  self : DynamicGraph[EdgeData],
  node : @base.NodeID,
) -> Int32 {
  self.node_array[node.to_int()].edges
}

///|
pub fn[EdgeData : DynamicGraphDirection] DynamicGraph::get_directed_out_degree(
  self : DynamicGraph[EdgeData],
  node : @base.NodeID,
) -> Int32 {
  let range = self.get_adjacent_edge_range(node)
  let mut degree = 0
  for edge in range.first..<range.last {
    if !DynamicGraphDirection::is_reversed(
        self.edge_list[edge.to_int()].data.unwrap(),
      ) {
      degree += 1
    }
  }
  degree
}

///|
pub fn[EdgeData] DynamicGraph::get_target(
  self : DynamicGraph[EdgeData],
  edge : EdgeIterator,
) -> @base.NodeID {
  self.edge_list[edge.to_int()].target
}

///|
pub fn[EdgeData] DynamicGraph::set_target(
  self : DynamicGraph[EdgeData],
  edge : EdgeIterator,
  node : @base.NodeID,
) -> Unit {
  self.edge_list[edge.to_int()].target = node
}

///|
pub fn[EdgeData] DynamicGraph::get_edge_data(
  self : DynamicGraph[EdgeData],
  edge : EdgeIterator,
) -> EdgeData {
  self.edge_list[edge.to_int()].data.unwrap()
}

///|
pub fn[EdgeData] DynamicGraph::begin_edges(
  self : DynamicGraph[EdgeData],
  node : @base.NodeID,
) -> Int32 {
  self.node_array[node.to_int()].first_edge
}

///|
pub fn[EdgeData] DynamicGraph::end_edges(
  self : DynamicGraph[EdgeData],
  node : @base.NodeID,
) -> Int32 {
  let entry = self.node_array[node.to_int()]
  entry.first_edge + entry.edges
}

///|
pub fn[EdgeData] DynamicGraph::get_adjacent_edge_range(
  self : DynamicGraph[EdgeData],
  node : @base.NodeID,
) -> @base.IntegerRange {
  @base.irange(self.begin_edges(node), self.end_edges(node))
}

///|
pub fn[EdgeData] DynamicGraph::insert_node(
  self : DynamicGraph[EdgeData],
) -> @base.NodeID {
  let first_edge = self.node_array.last().map(n => n.first_edge).unwrap_or(0)
  self.node_array.push({ first_edge, edges: 0, })
  self.number_of_nodes += 1
  self.number_of_nodes.to_uint()
}

///|
pub fn[EdgeData] DynamicGraph::is_dummy(
  self : DynamicGraph[EdgeData],
  edge : Int32,
) -> Bool {
  self.edge_list[edge].target == @base.SPECIAL_NODEID
}

///|
pub fn[EdgeData] DynamicGraph::make_dummy(
  self : DynamicGraph[EdgeData],
  edge : Int32,
) -> Unit {
  self.edge_list[edge].target = @base.SPECIAL_NODEID
  self.edge_list[edge].data = None
}

///|
pub fn[EdgeData] DynamicGraph::insert_edge(
  self : DynamicGraph[EdgeData],
  from : @base.NodeID,
  to : @base.NodeID,
  data : EdgeData,
) -> EdgeIterator raise @base.Exception {
  let node = self.node_array[from.to_int()]
  let end = node.first_edge + node.edges
  if end == self.edge_list.length() || !self.is_dummy(end) {
    if node.first_edge > 0 && self.is_dummy(node.first_edge - 1) {
      node.first_edge -= 1
      self.edge_list[node.first_edge] = self.edge_list[node.first_edge +
        node.edges]
    } else {
      let new_size = (node.edges.to_double() * 1.1).to_int64().to_int() + 2
      if self.edge_list.length() + new_size >= self.edge_index_limit - 1 {
        if self.number_of_edges == self.edge_list.length() &&
          self.edge_list.length() < self.edge_index_limit - 1 {
          self.edge_list.push({ target: @base.SPECIAL_NODEID, data: None, })
        }
        raise @base.exception(
          "There are too many edges, maximum edge index capacity reached.",
        )
      }
      let new_first_edge = self.edge_list.length()
      for _ in 0..<new_size {
        self.edge_list.push({ target: @base.SPECIAL_NODEID, data: None, })
      }
      for offset in 0..<node.edges {
        self.edge_list[new_first_edge + offset] = self.edge_list[node.first_edge +
          offset]
        self.make_dummy(node.first_edge + offset)
      }
      for offset in (node.edges + 1)..<new_size {
        self.make_dummy(new_first_edge + offset)
      }
      node.first_edge = new_first_edge
    }
  }
  let edge = node.first_edge + node.edges
  self.edge_list[edge] = { target: to, data: Some(data), }
  node.edges += 1
  self.number_of_edges += 1
  (edge + 1).to_uint()
}

///|
pub fn[EdgeData] DynamicGraph::delete_edge(
  self : DynamicGraph[EdgeData],
  source : @base.NodeID,
  edge : Int32,
) -> Unit {
  let node = self.node_array[source.to_int()]
  node.edges -= 1
  self.number_of_edges -= 1
  let last = node.first_edge + node.edges
  self.edge_list[edge] = self.edge_list[last]
  self.make_dummy(last)
}

///|
pub fn[EdgeData] DynamicGraph::delete_edges_to(
  self : DynamicGraph[EdgeData],
  source : @base.NodeID,
  target : @base.NodeID,
) -> Int32 {
  let node = self.node_array[source.to_int()]
  let first = node.first_edge
  let last = first + node.edges
  let mut deleted = 0
  let mut edge = first
  while edge < last - deleted {
    if self.edge_list[edge].target == target {
      deleted += 1
      self.edge_list[edge] = self.edge_list[last - deleted]
      self.make_dummy(last - deleted)
    } else {
      edge += 1
    }
  }
  node.edges -= deleted
  self.number_of_edges -= deleted
  deleted
}

///|
pub fn[EdgeData] DynamicGraph::find_edge(
  self : DynamicGraph[EdgeData],
  from : @base.NodeID,
  to : @base.NodeID,
) -> EdgeIterator {
  for edge in self.begin_edges(from)..<self.end_edges(from) {
    if self.edge_list[edge].target == to {
      return edge.to_uint()
    }
  }
  @base.SPECIAL_EDGEID
}

///|
pub fn[EdgeData : DynamicGraphWeight] DynamicGraph::find_smallest_edge(
  self : DynamicGraph[EdgeData],
  from : @base.NodeID,
  to : @base.NodeID,
) -> EdgeIterator {
  let mut smallest = @base.SPECIAL_EDGEID
  let mut smallest_weight = @base.invalid_edge_weight
  for edge in self.begin_edges(from)..<self.end_edges(from) {
    if self.edge_list[edge].target == to {
      let weight = DynamicGraphWeight::distance(
        self.edge_list[edge].data.unwrap(),
      )
      if weight < smallest_weight {
        smallest = edge.to_uint()
        smallest_weight = weight
      }
    }
  }
  smallest
}

///|
pub fn[EdgeData] DynamicGraph::find_edge_in_either_direction(
  self : DynamicGraph[EdgeData],
  from : @base.NodeID,
  to : @base.NodeID,
) -> EdgeIterator {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    edge
  } else {
    self.find_edge(to, from)
  }
}

///|
pub fn[EdgeData] DynamicGraph::find_edge_indicate_if_reverse(
  self : DynamicGraph[EdgeData],
  from : @base.NodeID,
  to : @base.NodeID,
) -> (EdgeIterator, Bool) {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    (edge, false)
  } else {
    let reverse = self.find_edge(to, from)
    (reverse, reverse != @base.SPECIAL_EDGEID)
  }
}

///|
pub fn[EdgeData] DynamicGraph::filter(
  self : DynamicGraph[EdgeData],
  keep_node : (@base.NodeID) -> Bool,
) -> DynamicGraph[EdgeData] {
  let filtered = DynamicGraph::with_nodes(self.number_of_nodes.to_uint())
  filtered.edge_list.clear()
  for node in 0..<self.number_of_nodes {
    let source = self.node_array[node]
    let output = filtered.node_array[node]
    output.first_edge = filtered.edge_list.length()
    if keep_node(node.to_uint()) {
      for edge in source.first_edge..<(source.first_edge + source.edges) {
        if keep_node(self.edge_list[edge].target) {
          filtered.edge_list.push(self.edge_list[edge])
          output.edges += 1
          filtered.number_of_edges += 1
        }
      }
    }
  }
  filtered.number_of_edges = self.number_of_edges
  filtered
}

///|
pub fn[EdgeData] DynamicGraph::renumber(
  self : DynamicGraph[EdgeData],
  old_to_new_node : ArrayView[@base.NodeID],
) -> Unit raise @base.Exception {
  if self.edge_list.length() >= self.edge_index_limit {
    raise @base.exception(
      "There are too many edges, maximum edge index capacity reached.",
    )
  }
  if old_to_new_node.length() > 0 {
    let reordered : Array[DynamicNode?] = Array::make(
      self.number_of_nodes,
      None,
    )
    for old_node in 0..<self.number_of_nodes {
      reordered[old_to_new_node[old_node].to_int()] = Some(
        self.node_array[old_node],
      )
    }
    let new_nodes = Array::makei(self.number_of_nodes, i => {
      reordered[i].unwrap()
    })
    self.node_array = new_nodes
  }
  let old_edges = self.edge_list
  let compact : Array[DynamicEdge[EdgeData]] = []
  for node in 0..<self.number_of_nodes {
    let entry = self.node_array[node]
    let old_first = entry.first_edge
    entry.first_edge = compact.length()
    for edge in old_first..<(old_first + entry.edges) {
      let item = old_edges[edge]
      if old_to_new_node.length() > 0 {
        item.target = old_to_new_node[item.target.to_int()]
      }
      compact.push(item)
    }
  }
  self.edge_list = compact
  self.number_of_edges = compact.length()
}
