// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/restriction_graph.hpp, src/extractor/restriction_graph.cpp

///|
pub type EdgeRange = ArrayView[RestrictionEdge]

///|
pub type RestrictionRange = ArrayView[@model.TurnRestriction]

///|
pub type EdgeKey = (@base.NodeID, @base.NodeID)

///|
#derive(Eq, Compare, Hash)
pub(all) struct RestrictionEdge {
  node_based_to : @base.NodeID
  target : @base.RestrictionID
  is_transfer : Bool
}

///|
pub(all) struct RestrictionNode {
  restrictions_begin_idx : Int32
  num_restrictions : Int32
  edges_begin_idx : Int32
  num_edges : Int32
}

///|
pub(all) struct RestrictionGraph {
  pub start_edge_to_node : Map[EdgeKey, @base.RestrictionID]
  pub via_edge_to_node : Map[EdgeKey, Array[@base.RestrictionID]]
  pub nodes : Array[RestrictionNode]
  pub edges : Array[RestrictionEdge]
  pub restrictions : Array[@model.TurnRestriction]
  mut num_via_nodes : Int32
}

///|
fn node_index(id : @base.RestrictionID) -> Int32 {
  id.to_int()
}

///|
pub fn RestrictionGraph::get_restrictions(
  self : RestrictionGraph,
  id : @base.RestrictionID,
) -> RestrictionRange {
  let node = self.nodes[node_index(id)]
  self.restrictions[node.restrictions_begin_idx:node.restrictions_begin_idx +
  node.num_restrictions]
}

///|
pub fn RestrictionGraph::get_edges(
  self : RestrictionGraph,
  id : @base.RestrictionID,
) -> EdgeRange {
  let node = self.nodes[node_index(id)]
  self.edges[node.edges_begin_idx:node.edges_begin_idx + node.num_edges]
}

///|
fn insert_edge(
  graph : RestrictionGraph,
  id : @base.RestrictionID,
  edge : RestrictionEdge,
) -> Unit {
  let index = node_index(id)
  let node = graph.nodes[index]
  let old_edges = graph.get_edges(id)
  if node.edges_begin_idx + old_edges.length() != graph.edges.length() {
    graph.nodes[index] = { ..node, edges_begin_idx: graph.edges.length(), }
    for old_edge in old_edges {
      graph.edges.push(old_edge)
    }
  }
  graph.edges.push(edge)
  let updated = graph.nodes[index]
  graph.nodes[index] = { ..updated, num_edges: updated.num_edges + 1, }
}

///|
fn insert_restriction(
  graph : RestrictionGraph,
  id : @base.RestrictionID,
  restriction : @model.TurnRestriction,
) -> Unit {
  let index = node_index(id)
  let node = graph.nodes[index]
  let old_restrictions = graph.get_restrictions(id)
  if node.restrictions_begin_idx + old_restrictions.length() !=
    graph.restrictions.length() {
    graph.nodes[index] = {
      ..node,
      restrictions_begin_idx: graph.restrictions.length(),
    }
    for old_restriction in old_restrictions {
      graph.restrictions.push(old_restriction)
    }
  }
  graph.restrictions.push(restriction)
  let updated = graph.nodes[index]
  graph.nodes[index] = {
    ..updated,
    num_restrictions: updated.num_restrictions + 1,
  }
}

///|
fn get_or_insert_start_node(
  graph : RestrictionGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @base.RestrictionID {
  let key : EdgeKey = (from, to)
  match graph.start_edge_to_node.get(key) {
    Some(id) => id
    None => {
      let id : @base.RestrictionID = graph.nodes.length().to_uint64()
      graph.nodes.push({
        restrictions_begin_idx: graph.restrictions.length(),
        num_restrictions: 0,
        edges_begin_idx: graph.edges.length(),
        num_edges: 0,
      })
      graph.start_edge_to_node[key] = id
      id
    }
  }
}

///|
fn insert_via_node(
  graph : RestrictionGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @base.RestrictionID {
  let id : @base.RestrictionID = graph.nodes.length().to_uint64()
  graph.nodes.push({
    restrictions_begin_idx: graph.restrictions.length(),
    num_restrictions: 0,
    edges_begin_idx: graph.edges.length(),
    num_edges: 0,
  })
  let key : EdgeKey = (from, to)
  match graph.via_edge_to_node.get(key) {
    Some(ids) => ids.push(id)
    None => graph.via_edge_to_node[key] = [id]
  }
  id
}

///|
fn build_path(
  graph : RestrictionGraph,
  restriction : @model.TurnRestriction,
) -> Unit {
  let path = restriction.turn_path
  let mut current = get_or_insert_start_node(
    graph,
    path.from(),
    path.first_via(),
  )
  if path.path_type() == @model.VIA_WAY_TURN_PATH {
    let via = path.as_via_way_path().via
    for i in 0..<(via.length() - 1) {
      let from = via[i]
      let to = via[i + 1]
      let edges = graph.get_edges(current)
      let mut found : @base.RestrictionID? = None
      for edge in edges {
        if edge.node_based_to == to {
          found = Some(edge.target)
          break
        }
      }
      current = match found {
        Some(id) => id
        None => {
          let next = insert_via_node(graph, from, to)
          insert_edge(graph, current, {
            node_based_to: to,
            target: next,
            is_transfer: false,
          })
          next
        }
      }
    }
  }
  insert_restriction(graph, current, restriction)
}

///|
fn update_suffixes(
  graph : RestrictionGraph,
  suffix_nodes : Array[@base.RestrictionID],
  from : @base.NodeID,
  to : @base.NodeID,
) -> Unit {
  let mut write = 0
  for suffix_node in suffix_nodes {
    let mut target : @base.RestrictionID? = None
    for edge in graph.get_edges(suffix_node) {
      if edge.node_based_to == to && !edge.is_transfer {
        target = Some(edge.target)
        break
      }
    }
    match target {
      Some(id) => {
        suffix_nodes[write] = id
        write += 1
      }
      None => ()
    }
  }
  suffix_nodes.resize(write, @base.SPECIAL_RESTRICTIONID)
  match graph.start_edge_to_node.get((from, to)) {
    Some(id) => suffix_nodes.push(id)
    None => ()
  }
}

///|
fn add_suffix_transfer(
  graph : RestrictionGraph,
  current : @base.RestrictionID,
  suffix_node : @base.RestrictionID,
) -> Unit {
  for suffix_edge in graph.get_edges(suffix_node) {
    if suffix_edge.is_transfer {
      continue
    }
    let mut restricted = false
    for restriction in graph.get_restrictions(current) {
      if restriction.is_turn_restricted(suffix_edge.node_based_to) &&
        restriction.is_unconditional() {
        restricted = true
        break
      }
    }
    if restricted {
      continue
    }
    let mut already_next = false
    for edge in graph.get_edges(current) {
      if edge.node_based_to == suffix_edge.node_based_to {
        already_next = true
        break
      }
    }
    if !already_next {
      insert_edge(graph, current, {
        node_based_to: suffix_edge.node_based_to,
        target: suffix_edge.target,
        is_transfer: true,
      })
    }
  }
}

///|
fn build_transfers(
  graph : RestrictionGraph,
  restriction : @model.TurnRestriction,
) -> Unit {
  let path = restriction.turn_path
  let mut current = get_or_insert_start_node(
    graph,
    path.from(),
    path.first_via(),
  )
  let suffix_nodes : Array[@base.RestrictionID] = []
  if path.path_type() == @model.VIA_WAY_TURN_PATH {
    let via = path.as_via_way_path().via
    for i in 0..<(via.length() - 1) {
      let from = via[i]
      let to = via[i + 1]
      let mut next : @base.RestrictionID? = None
      for edge in graph.get_edges(current) {
        if edge.node_based_to == to {
          next = Some(edge.target)
          break
        }
      }
      current = match next {
        Some(id) => id
        None => abort("restriction path edge missing")
      }
      update_suffixes(graph, suffix_nodes, from, to)
      for suffix_node in suffix_nodes {
        add_suffix_transfer(graph, current, suffix_node)
      }
      for suffix_node in suffix_nodes {
        for nested in graph.get_restrictions(suffix_node) {
          insert_restriction(graph, current, nested)
        }
      }
    }
  }
}

///|
pub fn construct_restriction_graph(
  turn_restrictions : Array[@model.TurnRestriction],
) -> RestrictionGraph {
  let graph : RestrictionGraph = {
    start_edge_to_node: {},
    via_edge_to_node: {},
    nodes: [],
    edges: [],
    restrictions: [],
    num_via_nodes: 0,
  }
  for restriction in turn_restrictions {
    build_path(graph, restriction)
  }
  for restriction in turn_restrictions {
    build_transfers(graph, restriction)
  }

  let is_via : Array[Bool] = Array::make(graph.nodes.length(), false)
  for ids in graph.via_edge_to_node.values() {
    for id in ids {
      is_via[node_index(id)] = true
    }
  }
  let ordering : Array[Int32] = Array::makei(graph.nodes.length(), i => i)
  let mut via_write = 0
  for i in 0..<ordering.length() {
    if is_via[i] {
      let value = ordering[i]
      ordering[i] = ordering[via_write]
      ordering[via_write] = value
      via_write += 1
    }
  }
  let permutation : Array[Int32] = Array::make(ordering.length(), 0)
  for new_index in 0..<ordering.length() {
    permutation[ordering[new_index]] = new_index
  }
  let old_nodes = graph.nodes.copy()
  for new_index in 0..<ordering.length() {
    graph.nodes[new_index] = old_nodes[ordering[new_index]]
  }
  for i in 0..<graph.edges.length() {
    let edge = graph.edges[i]
    graph.edges[i] = {
      ..edge,
      target: permutation[node_index(edge.target)].to_uint64(),
    }
  }
  graph.num_via_nodes = via_write
  for ids in graph.via_edge_to_node.values() {
    for i in 0..<ids.length() {
      ids[i] = permutation[node_index(ids[i])].to_uint64()
    }
  }
  for key in graph.start_edge_to_node.keys() {
    graph.start_edge_to_node[key] = permutation[node_index(
      graph.start_edge_to_node[key],
    )].to_uint64()
  }
  graph
}
