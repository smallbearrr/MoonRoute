// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_mld.hpp, src/engine/routing_algorithms/routing_base_mld.cpp
// Original copyright notice retained below.

///|
pub type PackedEdge = (@base.NodeID, @base.NodeID, Bool)

///|
pub type PackedPath = Array[PackedEdge]

///|
pub type UnpackedNodes = Array[@base.NodeID]

///|
pub type UnpackedEdges = Array[@base.EdgeID]

///|
pub(all) struct UnpackedPath {
  weight : @base.EdgeWeight
  nodes : UnpackedNodes
  edges : UnpackedEdges
}

///|
/// Selects the search level from endpoints or fixes it within a parent cell.
pub(all) enum MLDQuery {
  Endpoints(@engine_types.PhantomEndpoints)
  CandidatesToTarget(@engine_types.PhantomCandidatesToTarget)
  EndpointCandidates(@engine_types.PhantomEndpointCandidates)
  Restricted(@base.LevelID, @base.CellID)
  Candidates(ArrayView[@engine_types.PhantomNode])
  IndexedCandidates(
    ArrayView[@engine_types.PhantomNodeCandidates],
    Int32,
    ArrayView[Int32],
  )
}

///|
fn get_endpoint_query_level(
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  level : (@base.SegmentID, @base.SegmentID) -> @base.LevelID,
) -> @base.LevelID {
  level(source.forward_segment_id, target.forward_segment_id)
  .min(level(source.forward_segment_id, target.reverse_segment_id))
  .min(level(source.reverse_segment_id, target.forward_segment_id))
  .min(level(source.reverse_segment_id, target.reverse_segment_id))
}

///|
fn lowest_different_level(
  phantoms : ArrayView[@engine_types.PhantomNode],
  highest_different_level : (@base.NodeID) -> @base.LevelID,
  stop_at_zero~ : Bool,
) -> @base.LevelID {
  let mut level = @base.INVALID_LEVEL_ID
  for phantom in phantoms {
    if phantom.forward_segment_id.enabled {
      level = level.min(highest_different_level(phantom.forward_segment_id.id))
    }
    if phantom.reverse_segment_id.enabled {
      level = level.min(highest_different_level(phantom.reverse_segment_id.id))
    }
    if stop_at_zero && level == 0 {
      break
    }
  }
  level
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] get_node_query_level(
  facade : Facade,
  node : @base.NodeID,
  query : MLDQuery,
) -> @base.LevelID {
  let partition = facade.get_multi_level_partition()
  let highest_different_level = segment => {
    partition.get_highest_different_level(segment, node)
  }
  let endpoint_level = fn(source : @base.SegmentID, target : @base.SegmentID) {
    if source.enabled && target.enabled {
      partition.get_query_level(source.id, target.id, node)
    } else {
      @base.INVALID_LEVEL_ID
    }
  }
  match query {
    Endpoints({ source_phantom, target_phantom, }) =>
      get_endpoint_query_level(source_phantom, target_phantom, endpoint_level)
    CandidatesToTarget({ source_phantoms, target_phantom, }) => {
      let mut level = @base.INVALID_LEVEL_ID
      for source in source_phantoms {
        level = level.min(
          get_endpoint_query_level(source, target_phantom, endpoint_level),
        )
      }
      level
    }
    EndpointCandidates({ source_phantoms, target_phantoms, }) =>
      lowest_different_level(
        source_phantoms[:],
        highest_different_level,
        stop_at_zero=true,
      ).min(
        lowest_different_level(
          target_phantoms[:],
          highest_different_level,
          stop_at_zero=true,
        ),
      )
    Restricted(level, _) => level
    Candidates(candidates) =>
      lowest_different_level(
        candidates,
        highest_different_level,
        stop_at_zero=false,
      )
    IndexedCandidates(candidates, index, indices) => {
      let candidate_level = index => {
        lowest_different_level(
          candidates[index][:],
          highest_different_level,
          stop_at_zero=false,
        )
      }
      let mut level = candidate_level(index)
      for other in indices {
        level = level.min(candidate_level(other))
      }
      level
    }
  }
}

///|
fn check_parent_cell_restriction(cell : @base.CellID, query : MLDQuery) -> Bool {
  match query {
    Restricted(_, parent) => cell == parent
    _ => true
  }
}

///|
fn[Data] trace_mld_heap_parents(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  middle : @base.NodeID,
  direction : Bool,
  parent_edge : (Data) -> (@base.NodeID, Bool),
  visit : (PackedEdge) -> Unit raise?,
) -> Unit raise? {
  for current = middle {
    let (parent, from_clique_arc) = parent_edge(heap.get_data(current))
    if parent == current {
      break
    }
    if direction == FORWARD_DIRECTION {
      visit((parent, current, from_clique_arc))
    } else {
      visit((current, parent, from_clique_arc))
    }
    continue parent
  }
}

///|
/// Visits packed edges starting at the meeting node in the given heap.
pub fn retrieve_packed_path_from_single_heap_mld_with_callback(
  heap : @engine_types.MLDQueryHeap,
  middle : @base.NodeID,
  visit : (PackedEdge) -> Unit raise?,
  direction~ : Bool,
) -> Unit raise? {
  trace_mld_heap_parents(
    heap,
    middle,
    direction,
    data => (data.parent, data.from_clique_arc),
    visit,
  )
}

///|
pub fn retrieve_packed_path_from_single_heap_mld(
  heap : @engine_types.MLDQueryHeap,
  middle : @base.NodeID,
  direction~ : Bool,
) -> PackedPath {
  let path = []
  retrieve_packed_path_from_single_heap_mld_with_callback(
    heap,
    middle,
    edge => path.push(edge),
    direction~,
  )
  path
}

///|
pub fn retrieve_packed_path_from_single_many_to_many_heap_mld_with_callback(
  heap : @engine_types.ManyToManyMLDQueryHeap,
  middle : @base.NodeID,
  visit : (PackedEdge) -> Unit raise?,
  direction~ : Bool,
) -> Unit raise? {
  trace_mld_heap_parents(
    heap,
    middle,
    direction,
    data => (data.parent, data.from_clique_arc),
    visit,
  )
}

///|
pub fn retrieve_packed_path_from_single_many_to_many_heap_mld(
  heap : @engine_types.ManyToManyMLDQueryHeap,
  middle : @base.NodeID,
  direction~ : Bool,
) -> PackedPath {
  let path = []
  retrieve_packed_path_from_single_many_to_many_heap_mld_with_callback(
    heap,
    middle,
    edge => path.push(edge),
    direction~,
  )
  path
}

///|
/// Reconstructs packed edges in travel order through the meeting node.
pub fn retrieve_packed_path_from_heap_mld(
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  middle : @base.NodeID,
) -> PackedPath {
  let path = retrieve_packed_path_from_single_heap_mld(
    forward_heap,
    middle,
    direction=FORWARD_DIRECTION,
  )
  path.rev_in_place()
  retrieve_packed_path_from_single_heap_mld_with_callback(
    reverse_heap,
    middle,
    edge => path.push(edge),
    direction=REVERSE_DIRECTION,
  )
  path
}

///|
pub fn[Data] insert_or_update(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  data : Data,
) -> Unit {
  match heap.get_heap_node_if_was_inserted(node) {
    None => heap.insert(node, weight, data)
    Some(entry) if !entry.was_removed() && weight < entry.weight => {
      entry.data = data
      entry.weight = weight
      heap.decrease_key_heap_node(entry)
    }
    Some(_) => ()
  }
}

///|
/// Supplies clique-arc metadata and, for map matching, accumulated distance.
pub(open) trait MLDHeapData: HeapParent {
  fn from_clique_arc(Self) -> Bool
  fn distance(Self) -> @base.EdgeDistance?
  fn from_arc(@base.NodeID, Bool, @base.EdgeDistance) -> Self
}

///|
pub impl MLDHeapData for @engine_types.MultiLayerDijkstraHeapData with fn from_clique_arc(
  self,
) {
  self.from_clique_arc
}

///|
pub impl MLDHeapData for @engine_types.MultiLayerDijkstraHeapData with fn distance(
  _self,
) {
  None
}

///|
pub impl MLDHeapData for @engine_types.MultiLayerDijkstraHeapData with fn from_arc(
  parent,
  from_clique_arc,
  _distance,
) {
  { parent, from_clique_arc, }
}

///|
pub impl MLDHeapData for @engine_types.MapMatchingMultiLayerDijkstraHeapData with fn from_clique_arc(
  self,
) {
  self.from_clique_arc
}

///|
pub impl MLDHeapData for @engine_types.MapMatchingMultiLayerDijkstraHeapData with fn distance(
  self,
) {
  Some(self.distance)
}

///|
pub impl MLDHeapData for @engine_types.MapMatchingMultiLayerDijkstraHeapData with fn from_arc(
  parent,
  from_clique_arc,
  distance,
) {
  { parent, from_clique_arc, distance, }
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] relax_outgoing_edges_mld(
  facade : Facade,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  heap_node : @ds.HeapNode[@base.NodeID, @base.EdgeWeight, Data],
  query : MLDQuery,
  direction~ : Bool,
) -> Unit {
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let cells = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_storage(
    facade,
  )
  let metric = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_metric(
    facade,
  )
  let node = heap_node.node
  let level = get_node_query_level(facade, node, query)
  let distance = MLDHeapData::distance(heap_node.data)
  let zero_distance : @base.EdgeDistance = @base.to_alias(0.0)

  if level >= 1 && !MLDHeapData::from_clique_arc(heap_node.data) {
    let cell = cells.get_cell(metric, level, partition.get_cell(level, node))
    let (boundary, weights) = if direction == FORWARD_DIRECTION {
      (cell.get_destination_nodes(), cell.get_out_weight(node))
    } else {
      (cell.get_source_nodes(), cell.get_in_weight(node))
    }
    let distances = match distance {
      None => None
      Some(base) => {
        let values = if direction == FORWARD_DIRECTION {
          cell.get_out_distance(node)
        } else {
          cell.get_in_distance(node)
        }
        Some((base, values))
      }
    }
    for i in 0..<weights.length() {
      let to = boundary[i]
      let shortcut_weight = weights[i]
      if shortcut_weight != @base.invalid_edge_weight && node != to {
        let to_weight = heap_node.weight + shortcut_weight
        let to_distance = match distances {
          None => zero_distance
          Some((base, values)) => base + values[i]
        }
        insert_or_update(
          heap,
          to,
          to_weight,
          MLDHeapData::from_arc(node, true, to_distance),
        )
      }
    }
  }

  let border = @engine_datafacade.MLDAlgorithmDataFacade::get_border_edge_range(
    facade, level, node,
  )
  let end = border.end().value()
  for it = border.begin(); it.value() != end; it = it.next() {
    let edge = it.value().reinterpret_as_uint()
    let edge_data = @engine_datafacade.MLDAlgorithmDataFacade::get_edge_data(
      facade, edge,
    )
    let traversable = if direction == FORWARD_DIRECTION {
      @engine_datafacade.MLDAlgorithmDataFacade::is_forward_edge(facade, edge)
    } else {
      @engine_datafacade.MLDAlgorithmDataFacade::is_backward_edge(facade, edge)
    }
    if !traversable {
      continue
    }
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    if @engine_datafacade.BaseDataFacade::exclude_node(facade, to) ||
      !check_parent_cell_restriction(
        partition.get_cell((level.to_int() + 1).to_byte(), to),
        query,
      ) {
      continue
    }
    let weighted_node = if direction == FORWARD_DIRECTION { node } else { to }
    let node_weight = @engine_datafacade.MLDAlgorithmDataFacade::get_node_weight(
      facade, weighted_node,
    )
    let turn_penalty : @base.EdgeWeight = @base.to_alias(
      @engine_datafacade.BaseDataFacade::get_weight_penalty_for_edge_id(
        facade,
        edge_data.base.turn_id,
      )
      .value()
      .to_int(),
    )
    let to_weight = heap_node.weight + node_weight + turn_penalty
    let to_distance = match distance {
      None => zero_distance
      Some(base) =>
        base +
        @engine_datafacade.MLDAlgorithmDataFacade::get_node_distance(
          facade, weighted_node,
        )
    }
    insert_or_update(
      heap,
      to,
      to_weight,
      MLDHeapData::from_arc(node, false, to_distance),
    )
  }
}

///|
/// Settles one node and returns the updated meeting node and upper bound.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] routing_step_mld(
  facade : Facade,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  opposite_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  middle : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  force_step_nodes : ArrayView[@base.NodeID],
  query : MLDQuery,
  direction~ : Bool,
) -> (@base.NodeID, @base.EdgeWeight) {
  let entry = heap.delete_min_get_heap_node()
  let mut meeting = middle
  let mut bound = upper_bound
  if opposite_heap.get_heap_node_if_was_inserted(entry.node) is Some(opposite) {
    let weight = entry.weight + opposite.weight
    if !should_force_step(force_step_nodes, entry, opposite) &&
      weight.value() >= 0 &&
      weight < bound {
      meeting = entry.node
      bound = weight
    }
  }
  relax_outgoing_edges_mld(facade, heap, entry, query, direction~)
  (meeting, bound)
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] run_search_mld(
  facade : Facade,
  forward_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  reverse_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound : @base.EdgeWeight,
  query : MLDQuery,
) -> (@base.NodeID, @base.EdgeWeight)? {
  if forward_heap.empty() || reverse_heap.empty() {
    return None
  }
  let mut middle = @base.SPECIAL_NODEID
  let mut weight = weight_upper_bound
  let mut forward_min = forward_heap.min_key()
  let mut reverse_min = reverse_heap.min_key()
  // Keep the last minimum for a direction whose heap becomes empty.
  while (!forward_heap.empty() || !reverse_heap.empty()) &&
        forward_min + reverse_min < weight {
    if !forward_heap.empty() {
      let (node, bound) = routing_step_mld(
        facade,
        forward_heap,
        reverse_heap,
        middle,
        weight,
        force_step_nodes,
        query,
        direction=FORWARD_DIRECTION,
      )
      middle = node
      weight = bound
      if !forward_heap.empty() {
        forward_min = forward_heap.min_key()
      }
    }
    if !reverse_heap.empty() {
      let (node, bound) = routing_step_mld(
        facade,
        reverse_heap,
        forward_heap,
        middle,
        weight,
        force_step_nodes,
        query,
        direction=REVERSE_DIRECTION,
      )
      middle = node
      weight = bound
      if !reverse_heap.empty() {
        reverse_min = reverse_heap.min_key()
      }
    }
  }
  if weight >= weight_upper_bound || middle == @base.SPECIAL_NODEID {
    None
  } else {
    Some((middle, weight))
  }
}

///|
/// Searches seeded heaps and expands clique arcs into edges of the base graph.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound : @base.EdgeWeight,
  query : MLDQuery,
) -> UnpackedPath {
  guard run_search_mld(
      facade, forward_heap, reverse_heap, force_step_nodes, weight_upper_bound, query,
    )
    is Some((middle, weight)) else {
    return { weight: @base.invalid_edge_weight, nodes: [], edges: [], }
  }
  let packed_path = retrieve_packed_path_from_heap_mld(
    forward_heap, reverse_heap, middle,
  )
  unpack_packed_path_mld(
    engine_working_data, facade, forward_heap, reverse_heap, force_step_nodes, query,
    middle, weight, packed_path,
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] unpack_packed_path_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  force_step_nodes : ArrayView[@base.NodeID],
  query : MLDQuery,
  middle : @base.NodeID,
  weight : @base.EdgeWeight,
  packed_path : PackedPath,
) -> UnpackedPath {
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let nodes = Array(capacity=packed_path.length())
  let edges = Array(capacity=packed_path.length())
  let source = match packed_path.get(0) {
    None => middle
    Some((source, _, _)) => source
  }
  nodes.push(source)
  let cache = engine_working_data.unpacking_cache
  for (source, target, from_clique_arc) in packed_path {
    if !from_clique_arc {
      nodes.push(target)
      edges.push(
        @engine_datafacade.MLDAlgorithmDataFacade::find_edge(
          facade, source, target,
        ),
      )
      continue
    }

    let level = get_node_query_level(facade, source, query)
    // Both endpoints of a clique arc are in the same cell at this level.
    let cell_id = partition.get_cell(level, source)
    let sublevel = (level.to_int() - 1).to_byte()
    let key : @engine_types.MLDUnpackingCacheKey = {
      source,
      target,
      level: sublevel,
      cell_id,
    }
    let cached = match cache {
      Some(cache) => cache.get(key)
      None => None
    }
    if cached is Some(path) {
      nodes.append(path.nodes[1:])
      edges.append(path.edges[:])
      continue
    }

    forward_heap.clear()
    reverse_heap.clear()
    forward_heap.insert(
      source,
      @base.to_alias(0),
      @engine_types.MultiLayerDijkstraHeapData::new_from_parent(source),
    )
    reverse_heap.insert(
      target,
      @base.to_alias(0),
      @engine_types.MultiLayerDijkstraHeapData::new_from_parent(target),
    )
    let subpath = search_mld(
      engine_working_data,
      facade,
      forward_heap,
      reverse_heap,
      force_step_nodes,
      @base.invalid_edge_weight,
      Restricted(sublevel, cell_id),
    )
    // The source is already present at the end of the accumulated path.
    nodes.append(subpath.nodes[1:])
    edges.append(subpath.edges[:])
    if cache is Some(cache) {
      cache.insert(key, { nodes: subpath.nodes, edges: subpath.edges, })
    }
  }
  { weight, nodes, edges, }
}

///|
/// Returns the weight and node sequence for callers that annotate the path separately.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] search_mld_with_endpoints(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  force_step_nodes : ArrayView[@base.NodeID],
  query : MLDQuery,
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> (@base.EdgeWeight, UnpackedNodes) {
  let path = search_mld(
    engine_working_data, facade, forward_heap, reverse_heap, force_step_nodes, weight_upper_bound,
    query,
  )
  (path.weight, path.nodes)
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] search_distance_mld(
  _engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MapMatchingQueryHeap,
  reverse_heap : @engine_types.MapMatchingQueryHeap,
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound : @base.EdgeWeight,
  query : MLDQuery,
) -> @base.EdgeDistance {
  match
    run_search_mld(
      facade, forward_heap, reverse_heap, force_step_nodes, weight_upper_bound, query,
    ) {
    None => @base.invalid_edge_distance
    Some((middle, _)) =>
      forward_heap.get_data(middle).distance +
      reverse_heap.get_data(middle).distance
  }
}

///|
/// Annotates a base-graph node sequence with geometry and turn costs.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] unpack_path_mld(
  facade : Facade,
  packed_path : ArrayView[@base.NodeID],
  route_endpoints : @engine_types.PhantomEndpoints,
  unpacked_path : Array[@engine_types.PathData],
) -> Unit raise @base.Exception {
  let nodes : UnpackedNodes = Array(capacity=packed_path.length())
  let edges : UnpackedEdges = Array(capacity=packed_path.length())
  nodes.push(packed_path[0])
  for index in 1..<packed_path.length() {
    let target = packed_path[index]
    nodes.push(target)
    edges.push(
      @engine_datafacade.MLDAlgorithmDataFacade::find_edge(
        facade,
        packed_path[index - 1],
        target,
      ),
    )
  }
  annotate_path_mld(facade, route_endpoints, nodes[:], edges[:], unpacked_path)
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] get_network_distance_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> Double {
  forward_heap.clear()
  reverse_heap.clear()
  let endpoints : @engine_types.PhantomEndpoints = {
    source_phantom: source,
    target_phantom: target,
  }
  insert_nodes_in_heaps(forward_heap, reverse_heap, endpoints)
  let path = search_mld(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    [],
    weight_upper_bound,
    Endpoints(endpoints),
  )
  if path.weight == @base.invalid_edge_weight {
    return 1.7976931348623157e308
  }

  let mut distance : @base.EdgeDistance = @base.to_alias(0.0)
  let first = path.nodes[0]
  if source.forward_segment_id.id == first {
    distance = distance - source.get_forward_distance()
  } else if source.reverse_segment_id.id == first {
    distance = distance - source.get_reverse_distance()
  }
  let last_index = path.nodes.length() - 1
  for index in 0..<last_index {
    distance = distance +
      @engine_datafacade.MLDAlgorithmDataFacade::get_node_distance(
        facade,
        path.nodes[index],
      )
  }
  let last = path.nodes[last_index]
  if target.forward_segment_id.id == last {
    distance = distance + target.get_forward_distance()
  } else if target.reverse_segment_id.id == last {
    distance = distance + target.get_reverse_distance()
  }
  distance.value().to_double()
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] get_network_distance_mld_map_matching(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MapMatchingQueryHeap,
  reverse_heap : @engine_types.MapMatchingQueryHeap,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> Double {
  forward_heap.clear()
  reverse_heap.clear()
  if source.is_valid_forward_source() {
    let node = source.forward_segment_id.id
    forward_heap.insert(node, source.get_forward_weight_as_source(), {
      parent: node,
      from_clique_arc: false,
      distance: source.get_forward_distance_as_source(),
    })
  }
  if source.is_valid_reverse_source() {
    let node = source.reverse_segment_id.id
    forward_heap.insert(node, source.get_reverse_weight_as_source(), {
      parent: node,
      from_clique_arc: false,
      distance: source.get_reverse_distance_as_source(),
    })
  }
  if target.is_valid_forward_target() {
    let node = target.forward_segment_id.id
    reverse_heap.insert(node, target.get_forward_weight_as_target(), {
      parent: node,
      from_clique_arc: false,
      distance: target.get_forward_distance_as_target(),
    })
  }
  if target.is_valid_reverse_target() {
    let node = target.reverse_segment_id.id
    reverse_heap.insert(node, target.get_reverse_weight_as_target(), {
      parent: node,
      from_clique_arc: false,
      distance: target.get_reverse_distance_as_target(),
    })
  }
  let distance = search_distance_mld(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    [],
    weight_upper_bound,
    Endpoints({ source_phantom: source, target_phantom: target, }),
  )
  if distance == @base.invalid_edge_distance {
    1.7976931348623157e308
  } else {
    distance.value().to_double()
  }
}
