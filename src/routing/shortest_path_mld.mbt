// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/shortest_path_impl.hpp, include/engine/routing_algorithms/routing_base_mld.hpp

///|
priv trait ShortestPathSearchProbe {
  fn search(Self, Int32) -> Unit
  fn step(Self, Bool) -> Unit
  fn group_fallback(Self) -> Unit
  fn order_fallback(Self) -> Unit
  fn overflow_fallback(Self) -> Unit
  fn unpack(Self) -> Unit
  fn annotation(Self) -> Unit
  fn tie(Self) -> Unit
  fn recursive_search(Self) -> Unit
}

///|
impl ShortestPathSearchProbe for Unit with fn search(_, _) {

}

///|
impl ShortestPathSearchProbe for Unit with fn step(_, _) {

}

///|
impl ShortestPathSearchProbe for Unit with fn group_fallback(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn order_fallback(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn overflow_fallback(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn unpack(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn annotation(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn tie(_) {

}

///|
impl ShortestPathSearchProbe for Unit with fn recursive_search(_) {

}

///|
// Only package tests install an observer. Keep the production search
// specialized to Unit and install the observer around the public call.
let shortest_path_search_observation : @ref.Ref[&ShortestPathSearchProbe?] = @ref.Ref::new(
  None,
)

///|
priv struct MLDLegQuery {
  candidates : @engine_types.PhantomEndpointCandidates
  // Equal enabled source partitions give EndpointCandidates the same
  // query level at every node when the target phantom is fixed.
  source_partitions : (@base.PartitionID?, @base.PartitionID?)
  force_nodes : Array[@base.NodeID]
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] MLDLegQuery::new(
  facade : Facade,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
) -> MLDLegQuery {
  let partition = facade.get_multi_level_partition()
  let candidates : @engine_types.PhantomEndpointCandidates = {
    source_phantoms: [source],
    target_phantoms: [target],
  }
  {
    candidates,
    source_partitions: (
      if source.forward_segment_id.enabled {
        Some(partition.get_partition_id(source.forward_segment_id.id))
      } else {
        None
      },
      if source.reverse_segment_id.enabled {
        Some(partition.get_partition_id(source.reverse_segment_id.id))
      } else {
        None
      },
    ),
    force_nodes: get_force_step_nodes(candidates),
  }
}

///|
priv struct MLDRouteLeg {
  query : MLDLegQuery
  weight : @base.EdgeWeight
  mut packed : (@base.NodeID, PackedPath)?
  mut unpacked : UnpackedPath?
}

///|
priv struct MLDRouteState {
  source : @engine_types.PhantomNode
  weight : @base.EdgeWeight
  previous : (MLDRouteState, MLDRouteLeg)?
  mut unresolved_order : Bool
}

///|
priv struct MLDRouteSearch {
  engine : @engine_types.MLDSearchEngineData
  forward : @engine_types.MLDQueryHeap
  reverse : @engine_types.MLDQueryHeap
  mut inconsistent_weight : Bool
}

///|
fn shortest_path_checked_weight_sum(
  left : @base.EdgeWeight,
  right : @base.EdgeWeight,
) -> @base.EdgeWeight? {
  let value = left.value().to_int64() + right.value().to_int64()
  if left == @base.invalid_edge_weight ||
    right == @base.invalid_edge_weight ||
    value < -2147483648L ||
    value >= 2147483647L {
    None
  } else {
    Some(@base.to_alias(value.to_int()))
  }
}

///|
priv struct MLDWeightedTrace {
  roots : Map[@base.NodeID, Int32]
  equal_roots : Map[@base.NodeID, Bool]
  mut requires_pairwise : Bool
}

///|
fn[Data : HeapParent] MLDWeightedTrace::origin(
  self : MLDWeightedTrace,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  node : @base.NodeID,
) -> (@base.NodeID, Bool) {
  for current = node, ambiguous = false {
    let ambiguous = ambiguous || self.equal_roots.contains(current)
    let parent = HeapParent::parent(heap.get_data(current))
    if parent == current {
      break (current, ambiguous)
    }
    continue parent, ambiguous
  }
}

///|
fn[Data : MLDHeapData] MLDWeightedTrace::arc(
  self : MLDWeightedTrace,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  from : @base.NodeID,
  to : @base.NodeID,
  slot : Int32,
  weight : Int32,
  cost : Int64,
  forward : Bool,
  from_clique_arc : Bool,
) -> Unit {
  let total = weight.to_int64() + cost
  if cost <= 0L || total >= 2147483647L {
    self.requires_pairwise = true
    return
  }
  if forward && slot != @ds.INVALID_HANDLE {
    let old = heap.weight_at(slot).value().to_int64()
    if total < old {
      self.equal_roots.remove(to)
    } else if total == old {
      let different_entry = from_clique_arc !=
        MLDHeapData::from_clique_arc(heap.data_at(slot))
      if !different_entry && self.equal_roots.contains(to) {
        return
      }
      let (source, ambiguous) = self.origin(heap, from)
      let (incumbent, incumbent_ambiguous) = self.origin(heap, to)
      if ambiguous ||
        incumbent_ambiguous ||
        self.roots[source] != self.roots[incumbent] {
        if different_entry {
          // A clique arrival suppresses the next clique relaxation. Its
          // parent chain cannot carry the other source along that suffix.
          self.requires_pairwise = true
        } else {
          self.equal_roots[to] = true
        }
      }
    }
  }
}

///|
priv struct MLDWeightedMeeting {
  mut weight : Int64
  mut node : @base.NodeID
  mut root : @base.NodeID
  mut ambiguous : Bool
}

///|
fn MLDWeightedMeeting::consider(
  self : MLDWeightedMeeting,
  trace : MLDWeightedTrace,
  node : @base.NodeID,
  forward : @engine_types.MLDQueryHeap,
  reverse : @engine_types.MLDQueryHeap,
  current_weight : Int32,
  direction : Bool,
) -> Unit {
  let opposite = if direction { reverse } else { forward }
  let slot = opposite.index_if_was_inserted(node)
  if slot == @ds.INVALID_HANDLE {
    return
  }
  let weight = current_weight.to_int64() +
    opposite.weight_at(slot).value().to_int64()
  if weight < 2147483647L && weight <= self.weight {
    let (root, ambiguous) = trace.origin(forward, node)
    if weight < self.weight {
      self.weight = weight
      self.node = node
      self.root = root
      self.ambiguous = ambiguous
    } else if ambiguous || trace.roots[root] != trace.roots[self.root] {
      self.ambiguous = true
    }
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::run_weighted(
  self : MLDRouteSearch,
  facade : Facade,
  query : MLDQuery,
  trace : MLDWeightedTrace,
  probe : Probe,
) -> (Int64, @base.NodeID)? {
  let forward = self.forward
  let reverse = self.reverse
  let meeting : MLDWeightedMeeting = {
    weight: 2147483647L,
    node: @base.SPECIAL_NODEID,
    root: @base.SPECIAL_NODEID,
    ambiguous: false,
  }
  let mut forward_min = forward.min_key().value().to_int64()
  let mut reverse_min = reverse.min_key().value().to_int64()
  // Inspect equal-cost meetings as well as strict improvements.
  while (!forward.empty() || !reverse.empty()) &&
        forward_min + reverse_min <= meeting.weight &&
        !trace.requires_pairwise {
    for direction in [FORWARD_DIRECTION, REVERSE_DIRECTION] {
      let heap = if direction { forward } else { reverse }
      if heap.empty() {
        continue
      }
      probe.step(direction)
      let slot = heap.delete_min_index()
      let node = heap.node_at(slot)
      let weight = heap.weight_at(slot).value()
      meeting.consider(trace, node, forward, reverse, weight, direction)
      relax_mld_node(
        facade,
        heap,
        node,
        weight,
        heap.data_at(slot),
        query,
        direction~,
        weighted_trace=Some(trace),
      )
      if trace.requires_pairwise {
        break
      }
      if !heap.empty() {
        let min = heap.min_key().value().to_int64()
        if direction {
          forward_min = min
        } else {
          reverse_min = min
        }
      }
    }
  }
  if trace.requires_pairwise ||
    meeting.ambiguous ||
    meeting.node == @base.SPECIAL_NODEID {
    return None
  }
  // An opposite label can be inserted after this node was already popped.
  // Check such intersections before accepting a unique root.
  let settled_weight = meeting.weight
  let direction = forward.occupancy() <= reverse.occupancy()
  let smaller = if direction { forward } else { reverse }
  for slot in 0..<smaller.occupancy() {
    meeting.consider(
      trace,
      smaller.node_at(slot),
      forward,
      reverse,
      smaller.weight_at(slot).value(),
      direction,
    )
    if meeting.ambiguous || meeting.weight < settled_weight {
      return None
    }
  }
  let (root, ambiguous) = trace.origin(forward, meeting.node)
  let weight = forward.get_key(meeting.node).value().to_int64() +
    reverse.get_key(meeting.node).value().to_int64()
  if ambiguous ||
    trace.roots[root] != trace.roots[meeting.root] ||
    weight != meeting.weight {
    None
  } else {
    Some((weight, root))
  }
}

///|
fn seed_weighted_source(
  forward : @engine_types.MLDQueryHeap,
  trace : MLDWeightedTrace,
  target : @base.NodeID,
  node : @base.NodeID,
  prefix : @base.EdgeWeight,
  offset : @base.EdgeWeight,
  index : Int32,
) -> Bool {
  guard node != target &&
    shortest_path_checked_weight_sum(prefix, offset) is Some(weight) else {
    return false
  }
  let slot = forward.index_if_was_inserted(node)
  if slot == @ds.INVALID_HANDLE || weight < forward.weight_at(slot) {
    insert_or_update(
      forward,
      node,
      weight,
      @engine_types.MultiLayerDijkstraHeapData::new_from_parent(node),
    )
    trace.roots[node] = index
    trace.equal_roots.remove(node)
  } else if weight == forward.weight_at(slot) && trace.roots[node] != index {
    trace.equal_roots[node] = true
  }
  true
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::search_weighted(
  self : MLDRouteSearch,
  facade : Facade,
  states : ArrayView[MLDRouteState],
  group : ArrayView[(Int32, MLDLegQuery)],
  target : @engine_types.PhantomNode,
  probe : Probe,
) -> (Int32, @base.EdgeWeight, MLDRouteLeg)? {
  if group.length() < 2 || !group[0].1.force_nodes.is_empty() {
    return None
  }
  let forward = self.forward
  let reverse = self.reverse
  forward.clear()
  reverse.clear()
  insert_target_in_reverse_heap(reverse, target)
  if reverse.min_key() == @base.invalid_edge_weight {
    return None
  }
  let target_node = if target.is_valid_forward_target() {
    target.forward_segment_id.id
  } else {
    target.reverse_segment_id.id
  }
  if @engine_datafacade.BaseDataFacade::exclude_node(facade, target_node) {
    return None
  }
  let trace : MLDWeightedTrace = {
    roots: Map([]),
    equal_roots: Map([]),
    requires_pairwise: false,
  }
  for (index, _) in group {
    let state = states[index]
    let source = state.source
    if source.is_valid_forward_source() &&
      (
        @engine_datafacade.BaseDataFacade::exclude_node(
          facade,
          source.forward_segment_id.id,
        ) ||
        !seed_weighted_source(
          forward,
          trace,
          target_node,
          source.forward_segment_id.id,
          state.weight,
          source.get_forward_weight_as_source(),
          index,
        )
      ) {
      return None
    }
    if source.is_valid_reverse_source() &&
      (
        @engine_datafacade.BaseDataFacade::exclude_node(
          facade,
          source.reverse_segment_id.id,
        ) ||
        !seed_weighted_source(
          forward,
          trace,
          target_node,
          source.reverse_segment_id.id,
          state.weight,
          source.get_reverse_weight_as_source(),
          index,
        )
      ) {
      return None
    }
  }
  probe.search(group.length())
  let context = group[0].1
  // The group has one query level function and one profile metric.
  // Within an overlay cell, consecutive clique arcs can be represented
  // by the clique's direct metric entry. A cheaper label can therefore
  // replace a dearer label even when they entered the node differently.
  guard self.run_weighted(
      facade,
      EndpointCandidates(context.candidates),
      trace,
      probe,
    )
    is Some((total, root)) else {
    return None
  }
  let index = trace.roots[root]
  let leg_weight = total - states[index].weight.value().to_int64()
  if leg_weight < 0L || leg_weight >= 2147483647L {
    return None
  }
  for (candidate, context) in group {
    if index == candidate {
      // A different settling order may choose another equal path from the
      // same root. Replay that root only if the leg is needed for ranking or
      // for the final route.
      return Some(
        (
          index,
          @base.to_alias(total.to_int()),
          {
            query: context,
            weight: @base.to_alias(leg_weight.to_int()),
            packed: None,
            unpacked: None,
          },
        ),
      )
    }
  }
  None
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::search_packed(
  self : MLDRouteSearch,
  facade : Facade,
  query : MLDLegQuery,
  probe : Probe,
) -> MLDRouteLeg? {
  self.forward.clear()
  self.reverse.clear()
  insert_candidate_nodes_in_heaps(self.forward, self.reverse, query.candidates)
  probe.search(1)
  guard run_search_mld_observed(
      facade,
      self.forward,
      self.reverse,
      query.force_nodes[:],
      @base.invalid_edge_weight,
      EndpointCandidates(query.candidates),
      direction => probe.step(direction),
    )
    is Some((middle, weight)) else {
    return None
  }
  Some({
    query,
    weight,
    packed: Some(
      (
        middle,
        retrieve_packed_path_from_heap_mld(self.forward, self.reverse, middle),
      ),
    ),
    unpacked: None,
  })
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::unpack(
  self : MLDRouteSearch,
  facade : Facade,
  leg : MLDRouteLeg,
  probe : Probe,
) -> UnpackedPath {
  if leg.unpacked is Some(path) {
    return path
  }
  if leg.packed is None {
    if self.search_packed(facade, leg.query, probe) is Some(exact) &&
      exact.weight == leg.weight {
      leg.packed = exact.packed
    } else {
      self.inconsistent_weight = true
      return { weight: @base.invalid_edge_weight, nodes: [], edges: [], }
    }
  }
  let (middle, packed) = leg.packed.unwrap()
  probe.unpack()
  let path = unpack_packed_path_mld(
    self.engine,
    facade,
    self.forward,
    self.reverse,
    leg.query.force_nodes[:],
    EndpointCandidates(leg.query.candidates),
    middle,
    leg.weight,
    packed,
    on_recursive_search=() => probe.recursive_search(),
  )
  leg.unpacked = Some(path)
  path
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::count_nodes(
  self : MLDRouteSearch,
  facade : Facade,
  state : MLDRouteState,
  probe : Probe,
) -> Int32 {
  let mut count = 0
  let mut entry = state
  while entry.previous is Some((previous, leg)) {
    count += self.unpack(facade, leg, probe).nodes.length()
    entry = previous
  }
  count
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::prefer(
  self : MLDRouteSearch,
  facade : Facade,
  candidate : MLDRouteState,
  current : MLDRouteState,
  probe : Probe,
) -> Bool {
  if candidate.weight == current.weight {
    probe.tie()
    let count = self.count_nodes(facade, candidate, probe)
    let current_count = self.count_nodes(facade, current, probe)
    if count == current_count {
      // Grouping can skip the first reachable source of a target. Keep track
      // of a full tie and run the original ordering only if it wins.
      current.unresolved_order = true
    }
    count < current_count
  } else {
    candidate.weight < current.weight
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] MLDRouteSearch::to_target(
  self : MLDRouteSearch,
  facade : Facade,
  states : ArrayView[MLDRouteState],
  target : @engine_types.PhantomNode,
  next_source : @engine_types.PhantomNode,
  probe : Probe,
) -> (Bool, MLDRouteState?) {
  let target_weight = if target.is_valid_forward_target() {
    target.get_forward_weight_as_target()
  } else {
    target.get_reverse_weight_as_target()
  }
  if target_weight == @base.invalid_edge_weight {
    return (false, None)
  }
  let groups : Array[Array[(Int32, MLDLegQuery)]] = []
  for index, state in states {
    if !state.source.is_valid_forward_source() &&
      !state.source.is_valid_reverse_source() {
      continue
    }
    let query = MLDLegQuery::new(facade, state.source, target)
    let mut compatible = None
    for group in groups {
      let first = group[0].1
      if first.source_partitions == query.source_partitions &&
        first.force_nodes == query.force_nodes {
        compatible = Some(group)
        break
      }
    }
    match compatible {
      Some(group) => group.push((index, query))
      None => groups.push([(index, query)])
    }
  }
  let results : Array[(@base.EdgeWeight, MLDRouteLeg)?] = Array::make(
    states.length(),
    None,
  )
  for group in groups {
    if self.search_weighted(facade, states, group[:], target, probe)
      is Some((index, weight, leg)) {
      results[index] = Some((weight, leg))
      continue
    }
    if group.length() > 1 {
      probe.group_fallback()
    }
    for (index, query) in group {
      if self.search_packed(facade, query, probe) is Some(leg) {
        guard shortest_path_checked_weight_sum(states[index].weight, leg.weight)
          is Some(total) else {
          return (false, None)
        }
        results[index] = Some((total, leg))
      }
    }
  }
  let mut lowest_weight = @base.invalid_edge_weight
  for result in results {
    if result is Some((weight, _)) {
      if weight < lowest_weight {
        lowest_weight = weight
      }
    }
  }
  let mut best = None
  for index, result in results {
    if result is Some((weight, leg)) && weight == lowest_weight {
      let candidate : MLDRouteState = {
        source: next_source,
        weight,
        previous: Some((states[index], leg)),
        unresolved_order: states[index].unresolved_order,
      }
      if best is Some(current) {
        if self.prefer(facade, candidate, current, probe) {
          best = Some(candidate)
        }
      } else {
        best = Some(candidate)
      }
    }
  }
  (true, best)
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] shortest_path_search_mld_continue(
  engine : @engine_types.MLDSearchEngineData,
  facade : Facade,
  waypoints : ArrayView[@engine_types.PhantomNodeCandidates],
  probe : Probe,
) -> @engine_types.InternalRouteResult? raise @base.Exception {
  let nodes = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).reinterpret_as_int()
  let boundary = (facade.get_max_border_node_id() + 1).reinterpret_as_int()
  engine.initialize_or_clear_first_thread_local_storage(nodes, boundary)
  engine.initialize_unpacking_cache(
    nodes,
    @engine_datafacade.AlgorithmDataFacade::get_number_of_edges(facade).reinterpret_as_int(),
  )
  let search : MLDRouteSearch = {
    engine,
    forward: engine.forward_heap_1.unwrap(),
    reverse: engine.reverse_heap_1.unwrap(),
    inconsistent_weight: false,
  }
  let mut states : Array[MLDRouteState] = [
    for source in waypoints[0] if source.is_valid_forward_source() ||
    source.is_valid_reverse_source() => {
      {
        source,
        weight: @base.to_alias(0),
        previous: None,
        unresolved_order: false,
      }
    }
  ]
  for candidates in waypoints[1:] {
    let next = []
    for phantom in candidates {
      for reverse in [false, true] {
        let target = phantom_for_target_direction(phantom, reverse)
        if !target.is_valid_forward_target() &&
          !target.is_valid_reverse_target() {
          continue
        }
        let (valid, state) = search.to_target(
          facade,
          states[:],
          target,
          phantom_for_source_direction(phantom, reverse),
          probe,
        )
        if !valid || search.inconsistent_weight {
          probe.overflow_fallback()
          return None
        }
        if state is Some(state) {
          next.push(state)
        }
      }
    }
    if next.is_empty() {
      return Some(@engine_types.InternalRouteResult::new())
    }
    states = next
  }
  let mut minimum = @base.invalid_edge_weight
  for state in states {
    if state.weight < minimum {
      minimum = state.weight
    }
  }
  let mut best = None
  for state in states {
    if state.weight == minimum {
      if best is Some(current) {
        if search.prefer(facade, state, current, probe) {
          best = Some(state)
        }
      } else {
        best = Some(state)
      }
    }
  }
  let legs = []
  let mut entry = best.unwrap()
  if search.inconsistent_weight {
    probe.overflow_fallback()
    return None
  }
  if entry.unresolved_order {
    probe.order_fallback()
    return None
  }
  while entry.previous is Some((previous, leg)) {
    legs.push(leg)
    entry = previous
  }
  let result = @engine_types.InternalRouteResult::new()
  result.shortest_path_weight = @base.to_alias(0)
  for offset in 0..<legs.length() {
    let leg = legs[legs.length() - offset - 1]
    let path = search.unpack(facade, leg, probe)
    if search.inconsistent_weight {
      probe.overflow_fallback()
      return None
    }
    probe.annotation()
    append_shortest_path_leg(
      result,
      extract_route_mld(
        facade,
        leg.weight,
        leg.query.candidates,
        path.nodes[:],
        path.edges[:],
      ),
    )
  }
  Some(result)
}
