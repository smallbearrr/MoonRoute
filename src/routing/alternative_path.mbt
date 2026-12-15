// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/alternative_path.hpp, src/engine/routing_algorithms/alternative_path_ch.cpp, src/engine/routing_algorithms/alternative_path_mld.cpp

///|
priv struct AlternativePathParameters {
  k_search_space_overlap_factor : Double
  k_alternatives_to_unpack_factor : Double
  k_at_most_same_by : Double
  k_at_least_optimal_around_via_by : Double
  k_cells_at_most_same_by : Double
}

///|
fn default_alternative_path_parameters() -> AlternativePathParameters {
  {
    k_search_space_overlap_factor: 1.33,
    k_alternatives_to_unpack_factor: 2.0,
    k_at_most_same_by: 0.75,
    k_at_least_optimal_around_via_by: 0.1,
    k_cells_at_most_same_by: 0.95,
  }
}

///|
fn alternative_path_parameters_from_request(
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
) -> AlternativePathParameters {
  let distance = @geo.great_circle_distance(
    @engine_types.candidatesSnappedLocation(
      endpoint_candidates.source_phantoms[:],
    ),
    @engine_types.candidatesSnappedLocation(
      endpoint_candidates.target_phantoms[:],
    ),
  )
  let defaults = default_alternative_path_parameters()
  if distance < 10000.0 {
    {
      ..defaults,
      k_alternatives_to_unpack_factor: 10.0,
      k_cells_at_most_same_by: 1.0,
      k_at_least_optimal_around_via_by: 0.2,
      k_at_most_same_by: 0.50,
    }
  } else if distance < 20000.0 {
    {
      ..defaults,
      k_alternatives_to_unpack_factor: 8.0,
      k_cells_at_most_same_by: 1.0,
      k_at_least_optimal_around_via_by: 0.2,
      k_at_most_same_by: 0.60,
    }
  } else if distance < 50000.0 {
    {
      ..defaults,
      k_alternatives_to_unpack_factor: 6.0,
      k_cells_at_most_same_by: 0.95,
      k_at_most_same_by: 0.65,
    }
  } else if distance < 100000.0 {
    {
      ..defaults,
      k_alternatives_to_unpack_factor: 4.0,
      k_cells_at_most_same_by: 0.95,
      k_at_most_same_by: 0.70,
    }
  } else {
    defaults
  }
}

///|
// Use the builtin power operation to keep the routing package's imports unchanged.
#warnings("-deprecated")
fn get_longer_by_factor_based_on_duration(
  duration : @base.EdgeDuration,
) -> Double {
  let duration_value = @base.from_alias(duration).to_double()
  if duration < @base.to_alias(300) {
    return 1.0
  }
  if duration > @base.to_alias(36000) {
    return 0.20
  }
  let a = 1.91578463e-1
  let b = 1.35118442e3
  let c = 2.45437877e9
  let d = -2.07944571e3
  let shifted_duration = duration_value - d
  a + b / shifted_duration + c / shifted_duration.pow(3.0)
}

///|
priv struct RankedCandidateNode {
  node : @base.NodeID
  weight : @base.EdgeWeight
  sharing : @base.EdgeWeight
}

///|
priv struct WeightedViaNode {
  node : @base.NodeID
  weight : @base.EdgeWeight
}

///|
fn ranked_candidate_score(candidate : RankedCandidateNode) -> @base.EdgeWeight {
  @base.to_alias(2 * candidate.weight.value() + candidate.sharing.value())
}

///|
fn mld_candidate_passes_local_optimality(
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  candidate : WeightedViaNode,
  candidate_path : PackedPath,
  shortest_path : PackedPath,
  parameters : AlternativePathParameters,
) -> Bool {
  if candidate_path.is_empty() || shortest_path.is_empty() {
    return true
  }
  let has_plateaux_at_node = (
    node : @base.NodeID,
    fst : @engine_types.MLDQueryHeap,
    snd : @engine_types.MLDQueryHeap,
  ) => {
    if !fst.was_inserted(node) {
      return false
    }
    let parent = HeapParent::parent(fst.get_data(node))
    snd.was_inserted(parent) && HeapParent::parent(snd.get_data(parent)) == node
  }
  let plateaux_end = (
    start : @base.NodeID,
    fst : @engine_types.MLDQueryHeap,
    snd : @engine_types.MLDQueryHeap,
  ) => {
    let mut node = start
    while fst.was_inserted(node) &&
          node != HeapParent::parent(fst.get_data(node)) &&
          has_plateaux_at_node(node, fst, snd) {
      node = HeapParent::parent(fst.get_data(node))
    }
    node
  }
  let first_end = plateaux_end(candidate.node, forward_heap, reverse_heap)
  let last_end = plateaux_end(candidate.node, reverse_heap, forward_heap)
  let plateau_length = forward_heap.get_key(last_end) -
    forward_heap.get_key(first_end)
  let mut first_difference = -1
  for index in 0..<candidate_path.length().min(shortest_path.length()) {
    if candidate_path[index] != shortest_path[index] {
      first_difference = index
      break
    }
  }
  let mut last_difference = -1
  for offset in 0..<candidate_path.length().min(shortest_path.length()) {
    let candidate_index = candidate_path.length() - 1 - offset
    let shortest_index = shortest_path.length() - 1 - offset
    if candidate_path[candidate_index] != shortest_path[shortest_index] {
      last_difference = candidate_index
      break
    }
  }
  if first_difference < 0 || last_difference < 0 {
    return true
  }
  let a = candidate_path[first_difference].0
  let b = candidate_path[last_difference].1
  if !forward_heap.was_inserted(a) || !reverse_heap.was_inserted(b) {
    return true
  }
  let detour_length = forward_heap.get_key(candidate.node) -
    forward_heap.get_key(a) +
    reverse_heap.get_key(candidate.node) -
    reverse_heap.get_key(b)
  plateau_length.value().to_double() >=
  parameters.k_at_least_optimal_around_via_by *
  detour_length.value().to_double()
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] alternative_routing_step_ch(
  facade : Facade,
  forward_heap : @engine_types.QueryHeap,
  reverse_heap : @engine_types.QueryHeap,
  middle_node : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  candidate_nodes : Array[@base.NodeID],
  search_space : Array[(@base.NodeID, @base.NodeID)],
  min_edge_offset : @base.EdgeWeight,
  direction~ : Bool,
) -> SearchStepResult {
  let heap = if direction == FORWARD_DIRECTION {
    forward_heap
  } else {
    reverse_heap
  }
  let opposite_heap = if direction == FORWARD_DIRECTION {
    reverse_heap
  } else {
    forward_heap
  }
  let heap_node = heap.delete_min_get_heap_node()
  let scaled_weight = @base.to_alias(
    ((heap_node.weight + min_edge_offset).value().to_double() / 1.15).to_int(),
  )
  if upper_bound != @base.invalid_edge_weight && scaled_weight > upper_bound {
    heap.delete_all()
    return { node: middle_node, weight: upper_bound, }
  }
  search_space.push((HeapParent::parent(heap_node.data), heap_node.node))
  let mut best_middle = middle_node
  let mut best_bound = upper_bound
  if opposite_heap.get_heap_node_if_was_inserted(heap_node.node)
    is Some(opposite_node) {
    candidate_nodes.push(heap_node.node)
    let combined_weight = opposite_node.weight + heap_node.weight
    if combined_weight < best_bound && combined_weight.value() >= 0 {
      best_middle = heap_node.node
      best_bound = combined_weight
    } else if combined_weight < best_bound {
      let loop_weight = get_loop_weight(facade, heap_node.node)
      let looped_weight = combined_weight + loop_weight
      if loop_weight != @base.invalid_edge_weight && looped_weight <= best_bound {
        best_middle = heap_node.node
        best_bound = loop_weight
      }
    }
  }
  for it = facade.get_adjacent_edge_range(heap_node.node).begin()
      !it.is_end()
      it = it.next() {
    let edge = it.current().reinterpret_as_uint()
    let data = facade.get_edge_data(edge)
    let traversable = if direction == FORWARD_DIRECTION {
      data.forward != 0
    } else {
      data.backward != 0
    }
    if !traversable {
      continue
    }
    let target = @engine_datafacade.AlgorithmDataFacade::get_target(
      facade, edge,
    )
    let target_weight = heap_node.weight + data.weight
    match heap.get_heap_node_if_was_inserted(target) {
      None =>
        heap.insert(
          target,
          target_weight,
          @engine_types.HeapData::new(heap_node.node),
        )
      Some(existing) if target_weight < existing.weight => {
        existing.data = @engine_types.HeapData::new(heap_node.node)
        existing.weight = target_weight
        heap.decrease_key_heap_node(existing)
      }
      Some(_) => ()
    }
  }
  { node: best_middle, weight: best_bound, }
}

///|
priv struct CHViaPath {
  weight : @base.EdgeWeight
  first : Array[@base.NodeID]
  second : Array[@base.NodeID]
  first_middle : @base.NodeID
  second_middle : @base.NodeID
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] search_ch_via_half(
  facade : Facade,
  heap : @engine_types.QueryHeap,
  existing : @engine_types.QueryHeap,
  via : @base.NodeID,
  offset : @base.EdgeWeight,
  direction~ : Bool,
) -> (@base.NodeID, @base.EdgeWeight) {
  heap.insert(via, @base.to_alias(0), @engine_types.HeapData::new(via))
  let mut middle = @base.SPECIAL_NODEID
  let mut bound = @base.invalid_edge_weight
  while !heap.empty() {
    let meeting = routing_step_ch_value(
      facade,
      heap,
      existing,
      middle,
      bound,
      offset,
      [],
      direction~,
    )
    middle = meeting.node
    bound = meeting.weight
  }
  (middle, bound)
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] search_ch_via(
  engine : @engine_types.CHSearchEngineData,
  facade : Facade,
  via : @base.NodeID,
  offset : @base.EdgeWeight,
) -> CHViaPath? {
  let forward = engine.forward_heap_1.unwrap()
  let reverse = engine.reverse_heap_1.unwrap()
  let via_forward = engine.forward_heap_2.unwrap()
  let via_reverse = engine.reverse_heap_2.unwrap()
  via_forward.clear()
  via_reverse.clear()
  let (first_middle, first_weight) = search_ch_via_half(
    facade,
    via_reverse,
    forward,
    via,
    offset,
    direction=REVERSE_DIRECTION,
  )
  let (second_middle, second_weight) = search_ch_via_half(
    facade,
    via_forward,
    reverse,
    via,
    offset,
    direction=FORWARD_DIRECTION,
  )
  if first_middle == @base.SPECIAL_NODEID ||
    second_middle == @base.SPECIAL_NODEID {
    return None
  }
  let first = []
  let second = []
  retrieve_packed_path_from_heap(forward, via_reverse, first_middle, first)
  retrieve_packed_path_from_heap(via_forward, reverse, second_middle, second)
  Some({
    weight: first_weight + second_weight,
    first,
    second,
    first_middle,
    second_middle,
  })
}

///|
fn ch_packed_edge_at(
  path : ArrayView[@base.NodeID],
  index : Int32,
  reverse : Bool,
) -> (@base.NodeID, @base.NodeID) {
  let start = if reverse { path.length() - index - 2 } else { index }
  (path[start], path[start + 1])
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] ch_shared_side(
  facade : Facade,
  candidate : ArrayView[@base.NodeID],
  shortest : ArrayView[@base.NodeID],
  expanded_candidate : Array[@base.NodeID],
  expanded_shortest : Array[@base.NodeID],
  reverse : Bool,
) -> @base.EdgeWeight {
  let mut sharing : @base.EdgeWeight = @base.to_alias(0)
  for index in 0..<(candidate.length().min(shortest.length()) - 1) {
    let (from, to) = ch_packed_edge_at(candidate, index, reverse)
    let (other_from, other_to) = ch_packed_edge_at(shortest, index, reverse)
    if from == other_from && to == other_to {
      sharing = sharing +
        facade.get_edge_data(facade.find_edge_in_either_direction(from, to)).weight
    } else if (reverse && to == other_to) || (!reverse && from == other_from) {
      unpack_edge(facade, from, to, expanded_candidate)
      unpack_edge(facade, other_from, other_to, expanded_shortest)
      break
    }
  }
  for
    index in 0..<(expanded_candidate.length().min(expanded_shortest.length()) -
    1) {
    let (from, to) = ch_packed_edge_at(expanded_candidate[:], index, reverse)
    if (from, to) != ch_packed_edge_at(expanded_shortest[:], index, reverse) {
      break
    }
    sharing = sharing +
      facade.get_edge_data(facade.find_edge_in_either_direction(from, to)).weight
  }
  sharing
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] ch_test_boundary(
  facade : Facade,
  path : ArrayView[@base.NodeID],
  middle : @base.NodeID,
  threshold : @base.EdgeWeight,
  reverse : Bool,
) -> (@base.NodeID, @base.EdgeWeight)? {
  let mut endpoint = middle
  let mut weight : @base.EdgeWeight = @base.to_alias(0)
  for index in 0..<(path.length() - 1) {
    let (from, to) = ch_packed_edge_at(path, index, reverse)
    let edge = facade.find_edge_in_either_direction(from, to)
    if edge == @base.SPECIAL_EDGEID {
      return None
    }
    let edge_weight = facade.get_edge_data(edge).weight
    if weight + edge_weight < threshold {
      weight = weight + edge_weight
      endpoint = if reverse { from } else { to }
      continue
    }
    // Descend only into the part of the shortcut crossing the threshold.
    let mut left = from
    let mut right = to
    for ;; {
      let edge = facade.find_edge_in_either_direction(left, right)
      if edge == @base.SPECIAL_EDGEID {
        return None
      }
      let data = facade.get_edge_data(edge)
      if !data.shortcut {
        return Some((if reverse { left } else { right }, weight + data.weight))
      }
      let split = data.turn_id
      let near = if reverse {
        facade.find_edge_in_either_direction(split, right)
      } else {
        facade.find_edge_in_either_direction(left, split)
      }
      if near == @base.SPECIAL_EDGEID {
        return None
      }
      let near_weight = facade.get_edge_data(near).weight
      if weight + near_weight >= threshold {
        if reverse {
          left = split
        } else {
          right = split
        }
      } else {
        weight = weight + near_weight
        if reverse {
          right = split
        } else {
          left = split
        }
      }
    }
  }
  Some((endpoint, weight))
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] ch_candidate_passes_t_test(
  engine : @engine_types.CHSearchEngineData,
  facade : Facade,
  node_count : Int32,
  candidate : CHViaPath,
  shortest_weight : @base.EdgeWeight,
  offset : @base.EdgeWeight,
) -> Bool {
  let threshold = @base.to_alias(
    (shortest_weight.value().to_double() * 0.25).to_int(),
  )
  guard ch_test_boundary(
      facade,
      candidate.first[:],
      candidate.first_middle,
      threshold,
      true,
    )
    is Some((source, left)) else {
    return false
  }
  guard ch_test_boundary(
      facade,
      candidate.second[:],
      candidate.second_middle,
      threshold,
      false,
    )
    is Some((target, right)) else {
    return false
  }
  engine.initialize_or_clear_third_thread_local_storage(node_count)
  let forward = engine.forward_heap_3.unwrap()
  let reverse = engine.reverse_heap_3.unwrap()
  forward.insert(source, @base.to_alias(0), @engine_types.HeapData::new(source))
  reverse.insert(target, @base.to_alias(0), @engine_types.HeapData::new(target))
  let mut middle = @base.SPECIAL_NODEID
  let mut bound = @base.invalid_edge_weight
  while !forward.empty() || !reverse.empty() {
    if !forward.empty() {
      let meeting = routing_step_ch_value(
        facade,
        forward,
        reverse,
        middle,
        bound,
        offset,
        [],
        direction=FORWARD_DIRECTION,
      )
      middle = meeting.node
      bound = meeting.weight
    }
    if !reverse.empty() {
      let meeting = routing_step_ch_value(
        facade,
        reverse,
        forward,
        middle,
        bound,
        offset,
        [],
        direction=REVERSE_DIRECTION,
      )
      middle = meeting.node
      bound = meeting.weight
    }
  }
  bound <= left + right
}

///|
fn ch_approximate_sharing(
  heap : @engine_types.QueryHeap,
  space : ArrayView[(@base.NodeID, @base.NodeID)],
  shortest : Map[@base.NodeID, Unit],
) -> Map[@base.NodeID, @base.EdgeWeight] {
  let sharing : Map[@base.NodeID, @base.EdgeWeight] = Map([])
  for (parent, node) in space {
    if shortest.contains(node) {
      sharing[node] = heap.get_key(node)
    } else if sharing.get(parent) is Some(weight) {
      sharing[node] = weight
    }
  }
  sharing
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] make_candidate_vias_mld(
  search_engine_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
  parameters : AlternativePathParameters,
) -> Array[WeightedViaNode] {
  let node_count = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).reinterpret_as_int()
  let border_count = (@engine_datafacade.MLDAlgorithmDataFacade::get_max_border_node_id(
    facade,
  ) +
  1).reinterpret_as_int()
  @engine_types.MLDSearchEngineData::initialize_or_clear_first_thread_local_storage(
    search_engine_data, node_count, border_count,
  )
  @engine_types.MLDSearchEngineData::initialize_unpacking_cache(
    search_engine_data,
    node_count,
    @engine_datafacade.AlgorithmDataFacade::get_number_of_edges(facade).reinterpret_as_int(),
  )
  let forward_heap = search_engine_data.forward_heap_1.unwrap()
  let reverse_heap = search_engine_data.reverse_heap_1.unwrap()
  insert_candidate_nodes_in_heaps(
    forward_heap, reverse_heap, endpoint_candidates,
  )
  if forward_heap.empty() || reverse_heap.empty() {
    return []
  }
  let force_nodes = get_force_step_nodes(endpoint_candidates)
  let query = EndpointCandidates(endpoint_candidates)
  let mut shortest_weight = @base.invalid_edge_weight
  let mut forward_min = forward_heap.min_key()
  let mut reverse_min = reverse_heap.min_key()
  let candidates : Array[WeightedViaNode] = []
  while !forward_heap.empty() || !reverse_heap.empty() {
    let overlap_limit = if shortest_weight == @base.invalid_edge_weight {
      @base.invalid_edge_weight
    } else {
      @base.to_alias(
        (shortest_weight.value().to_double() *
        parameters.k_search_space_overlap_factor).to_int(),
      )
    }
    if overlap_limit != @base.invalid_edge_weight &&
      forward_min + reverse_min >= overlap_limit {
      break
    }
    let mut overlap_weight = overlap_limit
    let mut overlap_node = @base.SPECIAL_NODEID
    if !forward_heap.empty() {
      let meeting = routing_step_mld_value(
        facade,
        forward_heap,
        reverse_heap,
        overlap_node,
        overlap_weight,
        force_nodes[:],
        query,
        direction=FORWARD_DIRECTION,
      )
      overlap_node = meeting.node
      overlap_weight = meeting.weight
      if !forward_heap.empty() {
        forward_min = forward_heap.min_key()
      }
      if overlap_weight != @base.invalid_edge_weight &&
        overlap_node != @base.SPECIAL_NODEID {
        candidates.push({ node: overlap_node, weight: overlap_weight, })
        if overlap_weight < shortest_weight {
          shortest_weight = overlap_weight
        }
      }
    }
    overlap_node = @base.SPECIAL_NODEID
    if !reverse_heap.empty() {
      let meeting = routing_step_mld_value(
        facade,
        reverse_heap,
        forward_heap,
        overlap_node,
        overlap_weight,
        force_nodes[:],
        query,
        direction=REVERSE_DIRECTION,
      )
      overlap_node = meeting.node
      overlap_weight = meeting.weight
      if !reverse_heap.empty() {
        reverse_min = reverse_heap.min_key()
      }
      if overlap_weight != @base.invalid_edge_weight &&
        overlap_node != @base.SPECIAL_NODEID {
        candidates.push({ node: overlap_node, weight: overlap_weight, })
        if overlap_weight < shortest_weight {
          shortest_weight = overlap_weight
        }
      }
    }
  }
  candidates
}

///|
priv struct CandidateMLDPath {
  via : WeightedViaNode
  path : PackedPath
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] mld_path_sharing(
  facade : Facade,
  nodes : UnpackedNodes,
  seen : Map[@base.NodeID, Unit],
) -> Double {
  let mut total : @base.EdgeDuration = @base.to_alias(0)
  let mut shared : @base.EdgeDuration = @base.to_alias(0)
  for node in nodes {
    let duration = facade.get_node_duration(node)
    total = total + duration
    if seen.contains(node) {
      shared = shared + duration
    }
  }
  shared.value().to_double() / total.value().to_double()
}

///|
/// Searches the primary route and reserves the second CH result for alternatives.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] alternative_path_search_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
  _number_of_alternatives : UInt32,
) -> @engine_types.InternalManyRoutesResult raise @base.Exception {
  let count = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).reinterpret_as_int()
  engine_working_data.initialize_or_clear_first_thread_local_storage(count)
  engine_working_data.initialize_or_clear_second_thread_local_storage(count)
  engine_working_data.initialize_or_clear_third_thread_local_storage(count)
  let forward = engine_working_data.forward_heap_1.unwrap()
  let reverse = engine_working_data.reverse_heap_1.unwrap()
  insert_candidate_nodes_in_heaps(forward, reverse, endpoint_candidates)
  let offset = @base.to_alias(
    if forward.empty() {
      0
    } else {
      forward.min_key().value().min(0)
    },
  )
  let candidates : Array[@base.NodeID] = []
  let forward_space = []
  let reverse_space = []
  let mut middle = @base.SPECIAL_NODEID
  let mut weight = @base.invalid_edge_weight
  while !forward.empty() || !reverse.empty() {
    if !forward.empty() {
      let meeting = alternative_routing_step_ch(
        facade,
        forward,
        reverse,
        middle,
        weight,
        candidates,
        forward_space,
        offset,
        direction=FORWARD_DIRECTION,
      )
      middle = meeting.node
      weight = meeting.weight
    }
    if !reverse.empty() {
      let meeting = alternative_routing_step_ch(
        facade,
        forward,
        reverse,
        middle,
        weight,
        candidates,
        reverse_space,
        offset,
        direction=REVERSE_DIRECTION,
      )
      middle = meeting.node
      weight = meeting.weight
    }
  }
  if weight == @base.invalid_edge_weight {
    return @engine_types.InternalManyRoutesResult::from_route(
      @engine_types.InternalRouteResult::new(),
    )
  }
  let shortest = []
  if weight != forward.get_key(middle) + reverse.get_key(middle) {
    shortest.push(middle)
    shortest.push(middle)
  } else {
    retrieve_packed_path_from_heap(forward, reverse, middle, shortest)
  }
  let shortest_nodes : Map[@base.NodeID, Unit] = Map([])
  for node in shortest {
    shortest_nodes[node] = ()
  }
  let forward_sharing = ch_approximate_sharing(
    forward,
    forward_space[:],
    shortest_nodes,
  )
  let reverse_sharing = ch_approximate_sharing(
    reverse,
    reverse_space[:],
    shortest_nodes,
  )
  let stretch_limit = weight.value().to_double() * 1.15
  let sharing_limit = weight.value().to_double() * 0.75
  let zero : @base.EdgeWeight = @base.to_alias(0)
  let ranked : Array[RankedCandidateNode] = []
  candidates.sort()
  let mut previous = @base.SPECIAL_NODEID
  for node in candidates {
    let duplicate = node == previous
    previous = node
    if duplicate || node == middle {
      continue
    }
    let shared = forward_sharing.get(node).unwrap_or(zero) +
      reverse_sharing.get(node).unwrap_or(zero)
    let candidate_weight = forward.get_key(node) + reverse.get_key(node)
    if candidate_weight.value().to_double() >= stretch_limit ||
      shared.value().to_double() > sharing_limit ||
      (candidate_weight - shared).value().to_double() >=
      1.15 * (weight - shared).value().to_double() {
      continue
    }
    if search_ch_via(engine_working_data, facade, node, offset) is Some(path) {
      let expanded_candidate = []
      let expanded_shortest = []
      let prefix = ch_shared_side(
        facade,
        path.first[:],
        shortest[:],
        expanded_candidate,
        expanded_shortest,
        false,
      )
      let suffix = ch_shared_side(
        facade,
        path.second[:],
        shortest[:],
        expanded_candidate,
        expanded_shortest,
        true,
      )
      let sharing = prefix + suffix
      if sharing.value() <= sharing_limit.to_int() &&
        path.weight.value().to_double() <= stretch_limit {
        ranked.push({ node, weight: path.weight, sharing, })
      }
    }
  }
  ranked.sort_by((lhs, rhs) => {
    Compare::compare(ranked_candidate_score(lhs), ranked_candidate_score(rhs))
  })
  let primary = extract_packed_ch_route(
    facade,
    endpoint_candidates,
    weight,
    shortest[:],
  )
  let mut secondary = @engine_types.InternalRouteResult::new()
  for candidate in ranked {
    if search_ch_via(engine_working_data, facade, candidate.node, offset)
      is Some(path) &&
      ch_candidate_passes_t_test(
        engine_working_data, facade, count, path, weight, offset,
      ) {
      ignore(path.first.pop())
      path.first.append(path.second[:])
      secondary = extract_packed_ch_route(
        facade,
        endpoint_candidates,
        path.weight,
        path.first[:],
      )
      break
    }
  }
  @engine_types.InternalManyRoutesResult::from_routes([primary, secondary])
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] extract_packed_ch_route(
  facade : Facade,
  candidates : @engine_types.PhantomEndpointCandidates,
  weight : @base.EdgeWeight,
  packed : ArrayView[@base.NodeID],
) -> @engine_types.InternalRouteResult raise @base.Exception {
  let nodes = [packed[0]]
  let edges = []
  unpack_path_ch_with_callback(facade, packed, (_from, to, edge) => {
    nodes.push(to)
    edges.push(edge)
  })
  extract_route(facade, weight, candidates, nodes[:], edges[:])
}

///|
fn rank_mld_alternative_vias(
  candidates : Array[WeightedViaNode],
  primary_path : PackedPath,
  weight_limit : Double,
) -> Array[WeightedViaNode] {
  @base.std_sort(candidates, (lhs, rhs) => lhs.node < rhs.node)
  let ranked : Array[WeightedViaNode] = []
  for index, candidate in candidates {
    if (index == 0 || candidate.node != candidates[index - 1].node) &&
      !(candidate.weight.value().to_double() > weight_limit) {
      ranked.push(candidate)
    }
  }
  @base.std_sort(ranked, (lhs, rhs) => lhs.weight < rhs.weight)

  // The first ranked record is skipped before filtering nodes on the primary path.
  let primary_nodes : Map[@base.NodeID, Unit] = Map([])
  if primary_path is [(source, _, _), ..] {
    primary_nodes[source] = ()
    for (_, target, _) in primary_path {
      primary_nodes[target] = ()
    }
  }
  [
    for candidate in ranked[1:] if !primary_nodes.contains(candidate.node) =>
      candidate
  ]
}

///|
/// Searches for the primary MLD route and ranks alternatives.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] alternative_path_search_mld(
  search_engine_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
  number_of_alternatives : UInt32,
) -> @engine_types.InternalManyRoutesResult raise @base.Exception {
  if endpoint_candidates.source_phantoms.is_empty() ||
    endpoint_candidates.target_phantoms.is_empty() {
    return @engine_types.InternalManyRoutesResult::from_route(
      @engine_types.InternalRouteResult::new(),
    )
  }
  let parameters = alternative_path_parameters_from_request(endpoint_candidates)
  let candidates = make_candidate_vias_mld(
    search_engine_data, facade, endpoint_candidates, parameters,
  )
  let mut best : WeightedViaNode? = None
  for candidate in candidates {
    if best is None || candidate.weight < best.unwrap().weight {
      best = Some(candidate)
    }
  }
  guard best is Some(shortest) else {
    return @engine_types.InternalManyRoutesResult::from_route(
      @engine_types.InternalRouteResult::new(),
    )
  }
  let forward_heap = search_engine_data.forward_heap_1.unwrap()
  let reverse_heap = search_engine_data.reverse_heap_1.unwrap()
  let primary_packed = retrieve_packed_path_from_heap_mld(
    forward_heap,
    reverse_heap,
    shortest.node,
  )
  let estimate = shortest.weight.value().to_double() /
    @engine_datafacade.BaseDataFacade::get_weight_multiplier(facade)
  let stretch = get_longer_by_factor_based_on_duration(
    @base.to_alias(estimate.to_int()),
  )
  let weight_limit = (1.0 + stretch) * shortest.weight.value().to_double()
  let ranked = rank_mld_alternative_vias(
    candidates, primary_packed, weight_limit,
  )
  let packed : Array[CandidateMLDPath] = []
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let check_cells = parameters.k_cells_at_most_same_by < 1.0 &&
    !primary_packed.is_empty() &&
    partition.get_number_of_levels() >= 2
  let cells : Map[@base.CellID, Unit] = Map([])
  let add_cells = (path : PackedPath) => {
    for (from, to, _) in path {
      cells[partition.get_cell(1, from)] = ()
      cells[partition.get_cell(1, to)] = ()
    }
  }
  if check_cells {
    add_cells(primary_packed)
  }
  let unpack_limit = (number_of_alternatives.to_double() *
    parameters.k_alternatives_to_unpack_factor)
    .min(ranked.length().to_double())
    .to_int()
  for candidate in ranked {
    if packed.length() >= unpack_limit {
      break
    }
    let path = retrieve_packed_path_from_heap_mld(
      forward_heap,
      reverse_heap,
      candidate.node,
    )
    if !mld_candidate_passes_local_optimality(
        forward_heap, reverse_heap, candidate, path, primary_packed, parameters,
      ) {
      continue
    }
    if check_cells && !path.is_empty() {
      let mut different = 0
      for (from, to, _) in path {
        if !cells.contains(partition.get_cell(1, from)) &&
          !cells.contains(partition.get_cell(1, to)) {
          different += 1
        }
      }
      let sharing = 1.0 -
        different.to_double() / (path.length() + 1).to_double()
      if sharing > parameters.k_cells_at_most_same_by {
        continue
      }
      add_cells(path)
    }
    packed.push({ via: candidate, path, })
  }
  let query = EndpointCandidates(endpoint_candidates)
  let primary = unpack_packed_path_mld(
    search_engine_data,
    facade,
    forward_heap,
    reverse_heap,
    [],
    query,
    shortest.node,
    shortest.weight,
    primary_packed,
  )
  let seen : Map[@base.NodeID, Unit] = Map([])
  for node in primary.nodes {
    seen[node] = ()
  }
  let alternatives : Array[(UnpackedPath, Double)] = []
  for candidate in packed {
    let unpacked = unpack_packed_path_mld(
      search_engine_data,
      facade,
      forward_heap,
      reverse_heap,
      [],
      query,
      candidate.via.node,
      candidate.via.weight,
      candidate.path,
    )
    let sharing = if primary.edges.is_empty() || unpacked.edges.is_empty() {
      0.0
    } else {
      mld_path_sharing(facade, unpacked.nodes, seen)
    }
    if !(sharing > parameters.k_at_most_same_by) {
      if !unpacked.edges.is_empty() {
        for node in unpacked.nodes {
          seen[node] = ()
        }
      }
      alternatives.push((unpacked, sharing))
    }
  }
  if !primary.edges.is_empty() {
    @base.std_sort(alternatives, (lhs, rhs) => lhs.1 < rhs.1)
  }
  let primary_route = extract_route_mld(
    facade,
    primary.weight,
    endpoint_candidates,
    primary.nodes[:],
    primary.edges[:],
  )
  let duration_limit = (
      1.0 + get_longer_by_factor_based_on_duration(primary_route.duration())
    ) *
    primary_route.duration().value().to_double()
  let routes = [primary_route]
  for index, (path, _) in alternatives {
    if index.reinterpret_as_uint() >= number_of_alternatives {
      break
    }
    let route = extract_route_mld(
      facade,
      path.weight,
      endpoint_candidates,
      path.nodes[:],
      path.edges[:],
    )
    if route.duration().value().to_double() <= duration_limit {
      routes.push(route)
    }
  }
  @engine_types.InternalManyRoutesResult::from_routes(routes)
}
