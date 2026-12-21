// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_ch.hpp, src/engine/routing_algorithms/routing_base_ch.cpp
// Original copyright notice retained below.

///|
pub const ENABLE_STALLING : Bool = true

///|
pub const DISABLE_STALLING : Bool = false

///|
fn is_ch_edge_in_direction(
  data : @engine_datafacade.CHEdgeValue,
  direction : Bool,
) -> Bool {
  if direction == FORWARD_DIRECTION {
    data.forward != 0
  } else {
    data.backward != 0
  }
}

///|
/// Checks whether an incoming edge gives a strictly shorter path to this node.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade, Data] stall_at_node(
  facade : Facade,
  heap_node : @ds.HeapNode[@base.NodeID, @base.EdgeWeight, Data],
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  direction~ : Bool,
) -> Bool {
  stall_at_ch_node(
    facade,
    heap_node.node,
    heap_node.weight.value(),
    heap,
    direction~,
  )
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade, Data] stall_at_ch_node(
  facade : Facade,
  node : @base.NodeID,
  weight : Int32,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  direction~ : Bool,
) -> Bool {
  let span = facade.get_ch_edge_span(node)
  for offset in span.first..<span.last {
    if !span.accepts(offset) {
      continue
    }
    let edge = offset.reinterpret_as_uint()
    let data = facade.get_routing_edge_data_value(edge)
    if is_ch_edge_in_direction(data, !direction) {
      // CH search edges have positive weights.
      let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
      let slot = heap.index_if_was_inserted(to)
      if slot != @ds.INVALID_HANDLE &&
        heap.weight_at(slot).value() + data.weight < weight {
        return true
      }
    }
  }
  false
}

///|
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] relax_outgoing_edges_ch(
  facade : Facade,
  heap_node : @ds.HeapNode[
    @base.NodeID,
    @base.EdgeWeight,
    @engine_types.HeapData,
  ],
  heap : @engine_types.QueryHeap,
  direction~ : Bool,
) -> Unit {
  relax_ch_node(
    facade,
    heap_node.node,
    heap_node.weight.value(),
    heap,
    direction~,
  )
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] relax_ch_node(
  facade : Facade,
  node : @base.NodeID,
  node_weight : Int32,
  heap : @engine_types.QueryHeap,
  direction~ : Bool,
) -> Unit {
  let span = facade.get_ch_edge_span(node)
  for offset in span.first..<span.last {
    if !span.accepts(offset) {
      continue
    }
    let edge = offset.reinterpret_as_uint()
    let data = facade.get_routing_edge_data_value(edge)
    if !is_ch_edge_in_direction(data, direction) {
      continue
    }
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    // CH search edges have positive weights.
    let weight = node_weight + data.weight
    let slot = heap.index_if_was_inserted(to)
    if slot == @ds.INVALID_HANDLE {
      heap.insert(to, @base.to_alias(weight), @engine_types.HeapData::new(node))
    } else if weight < heap.weight_at(slot).value() {
      heap.set_data_at(slot, @engine_types.HeapData::new(node))
      heap.decrease_key_at(slot, @base.to_alias(weight))
    }
  }
}

///|
/// Settles the current minimum and returns the updated meeting node and bound.
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] routing_step_ch_value(
  facade : Facade,
  heap : @engine_types.QueryHeap,
  opposite_heap : @engine_types.QueryHeap,
  middle : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  min_edge_offset : @base.EdgeWeight,
  force_step_nodes : ArrayView[@base.NodeID],
  direction~ : Bool,
  stalling~ : Bool = ENABLE_STALLING,
) -> SearchStepResult {
  let meeting : SearchMeeting = { node: middle, weight: upper_bound.value(), }
  routing_step_ch_into(
    facade,
    heap,
    opposite_heap,
    meeting,
    min_edge_offset.value(),
    force_step_nodes,
    direction~,
    stalling~,
  )
  { node: meeting.node, weight: @base.to_alias(meeting.weight), }
}

///|
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] routing_step_ch(
  facade : Facade,
  heap : @engine_types.QueryHeap,
  opposite_heap : @engine_types.QueryHeap,
  middle : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  min_edge_offset : @base.EdgeWeight,
  force_step_nodes : ArrayView[@base.NodeID],
  direction~ : Bool,
  stalling~ : Bool = ENABLE_STALLING,
) -> (@base.NodeID, @base.EdgeWeight) {
  let result = routing_step_ch_value(
    facade,
    heap,
    opposite_heap,
    middle,
    upper_bound,
    min_edge_offset,
    force_step_nodes,
    direction~,
    stalling~,
  )
  (result.node, result.weight)
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] routing_step_ch_into(
  facade : Facade,
  heap : @engine_types.QueryHeap,
  opposite_heap : @engine_types.QueryHeap,
  meeting : SearchMeeting,
  min_edge_offset : Int32,
  force_step_nodes : ArrayView[@base.NodeID],
  direction~ : Bool,
  stalling~ : Bool = ENABLE_STALLING,
) -> Unit {
  let slot = heap.delete_min_index()
  let node = heap.node_at(slot)
  let node_weight = heap.weight_at(slot).value()
  let opposite = opposite_heap.index_if_was_inserted(node)
  if opposite != @ds.INVALID_HANDLE {
    let weight = node_weight + opposite_heap.weight_at(opposite).value()
    if weight >= 0 &&
      weight <= meeting.weight &&
      !(heap.data_at(slot).parent == node &&
      opposite_heap.data_at(opposite).parent == node &&
      contains_force_step_node(force_step_nodes, node)) {
      meeting.node = node
      meeting.weight = weight
    } else {
      // A forced step on the same segment can still be satisfied by a loop.
      let span = facade.get_ch_edge_span(node)
      for offset in span.first..<span.last {
        if !span.accepts(offset) {
          continue
        }
        let edge = offset.reinterpret_as_uint()
        let data = facade.get_routing_edge_data_value(edge)
        if is_ch_edge_in_direction(data, direction) &&
          @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge) ==
          node {
          let loop_weight = weight + data.weight
          if loop_weight >= 0 && loop_weight < meeting.weight {
            meeting.node = node
            meeting.weight = loop_weight
          }
        }
      }
    }
  }

  // The nonpositive offset keeps different starting offsets from pruning
  // a reachable path before the two searches have met.
  if node_weight + min_edge_offset > meeting.weight {
    heap.delete_all()
  } else if !stalling ||
    !stall_at_ch_node(facade, node, node_weight, heap, direction~) {
    relax_ch_node(facade, node, node_weight, heap, direction~)
  }
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] find_ch_path_edge(
  facade : Facade,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @base.EdgeID {
  let forward = find_smallest_ch_edge_to(facade, from, to, true)
  if forward == @base.SPECIAL_EDGEID {
    find_smallest_ch_edge_to(facade, to, from, false)
  } else {
    forward
  }
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] find_smallest_ch_edge_to(
  facade : Facade,
  from : @base.NodeID,
  to : @base.NodeID,
  forward : Bool,
) -> @base.EdgeID {
  let mut smallest_edge = @base.SPECIAL_EDGEID
  let mut smallest_weight = @base.invalid_edge_weight.value()
  let span = facade.get_ch_edge_span(from)
  for offset in span.first..<span.last {
    if !span.accepts(offset) {
      continue
    }
    let edge = offset.reinterpret_as_uint()
    let data = facade.get_routing_edge_data_value(edge)
    let traversable = if forward {
      data.forward != 0
    } else {
      data.backward != 0
    }
    if @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge) == to &&
      traversable &&
      data.weight < smallest_weight {
      smallest_edge = edge
      smallest_weight = data.weight
    }
  }
  smallest_edge
}

///|
/// Visits original edges in travel order, reporting both endpoints and the edge ID.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] unpack_path_ch_with_callback(
  facade : Facade,
  packed_path : ArrayView[@base.NodeID],
  visit : (@base.NodeID, @base.NodeID, @base.EdgeID) -> Unit raise?,
) -> Unit raise? {
  let stack : Array[(@base.NodeID, @base.NodeID)] = []
  for index = packed_path.length() - 1; index > 0; index = index - 1 {
    stack.push((packed_path[index - 1], packed_path[index]))
  }
  while stack.pop() is Some((from, to)) {
    let edge = find_ch_path_edge(facade, from, to)
    // A packed path references existing edges with finite weights.
    let data = facade.get_routing_edge_data_value(edge)
    if data.shortcut {
      stack.push((data.turn_id, to))
      stack.push((from, data.turn_id))
    } else {
      visit(from, to, edge)
    }
  }
}

///|
priv enum CHDistanceFrame {
  VisitEdge(@base.NodeID, @base.NodeID)
  SumShortcut
}

///|
/// Computes the distance along the edge-based nodes in a packed path.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] calculate_ebg_node_annotations(
  facade : Facade,
  packed_path : ArrayView[@base.NodeID],
) -> @base.EdgeDistance {
  let mut total : @base.EdgeDistance = @base.to_alias(0.0)
  if packed_path.length() <= 1 {
    return total
  }
  let stack : Array[CHDistanceFrame] = []
  let distances : Array[@base.EdgeDistance] = []
  for index = packed_path.length() - 1; index > 0; index = index - 1 {
    stack.push(VisitEdge(packed_path[index - 1], packed_path[index]))
  }
  while stack.pop() is Some(frame) {
    match frame {
      VisitEdge(from, to) => {
        let edge = find_ch_path_edge(facade, from, to)
        // A packed path references existing edges with finite weights.
        let data = @engine_datafacade.CHAlgorithmDataFacade::get_routing_edge_data_value(
          facade, edge,
        )
        if data.shortcut {
          stack.push(SumShortcut)
          stack.push(VisitEdge(data.turn_id, to))
          stack.push(VisitEdge(from, data.turn_id))
        } else {
          distances.push(compute_edge_distance(facade, from))
        }
      }
      SumShortcut => {
        // Keep each shortcut's sum grouped before summing the packed path.
        let right = distances.remove(distances.length() - 1)
        let left = distances.length() - 1
        distances[left] = right + distances[left]
      }
    }
  }
  while distances.pop() is Some(distance) {
    total = total + distance
  }
  total
}

///|
/// Expands a nonempty packed path and appends its annotated segments.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] unpack_path_ch(
  facade : Facade,
  packed_path : ArrayView[@base.NodeID],
  endpoints : @engine_types.PhantomEndpoints,
  unpacked_path : Array[@engine_types.PathData],
) -> Unit raise @base.Exception {
  guard packed_path.get(0) is Some(start) else {
    raise @base.exception("Cannot annotate an empty packed path")
  }
  let nodes = [start]
  let edges = []
  unpack_path_ch_with_callback(facade, packed_path, (_from, to, edge) => {
    // Consecutive expanded edges share an endpoint.
    nodes.push(to)
    edges.push(edge)
  })
  annotate_path(facade, endpoints, nodes, edges, unpacked_path)
}

///|
/// Appends the original node sequence of a CH edge, including both endpoints.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] unpack_edge(
  facade : Facade,
  from : @base.NodeID,
  to : @base.NodeID,
  unpacked_path : Array[@base.NodeID],
) -> Unit {
  unpack_path_ch_with_callback(facade, [from, to], (first, _second, _edge) => {
    unpacked_path.push(first)
  })
  unpacked_path.push(to)
}

///|
fn[Data : HeapParent] append_ch_heap_parents(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  middle : @base.NodeID,
  packed_path : Array[@base.NodeID],
) -> Unit {
  for current = middle {
    let parent = HeapParent::parent(heap.get_data(current))
    // A root can point to itself or to an entry outside this heap.
    if parent == current || !heap.was_inserted(parent) {
      break
    }
    packed_path.push(parent)
    continue parent
  }
}

///|
pub fn retrieve_packed_path_from_single_heap(
  heap : @engine_types.QueryHeap,
  middle : @base.NodeID,
  packed_path : Array[@base.NodeID],
) -> Unit {
  append_ch_heap_parents(heap, middle, packed_path)
}

///|
pub fn retrieve_packed_path_from_single_many_to_many_heap(
  heap : @engine_types.ManyToManyQueryHeap,
  middle : @base.NodeID,
  packed_path : Array[@base.NodeID],
) -> Unit {
  append_ch_heap_parents(heap, middle, packed_path)
}

///|
pub fn retrieve_packed_path_from_heap(
  forward_heap : @engine_types.QueryHeap,
  reverse_heap : @engine_types.QueryHeap,
  middle : @base.NodeID,
  packed_path : Array[@base.NodeID],
) -> Unit {
  retrieve_packed_path_from_single_heap(forward_heap, middle, packed_path)
  packed_path.rev_in_place()
  packed_path.push(middle)
  retrieve_packed_path_from_single_heap(reverse_heap, middle, packed_path)
}

///|
/// Runs a bidirectional search on seeded heaps and returns its weight.
/// A successful path must weigh strictly less than the supplied upper bound.
/// Supply force-step nodes when seed offsets require traversing a shared segment.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] search_ch(
  _engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.QueryHeap,
  reverse_heap : @engine_types.QueryHeap,
  packed_leg : Array[@base.NodeID],
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> @base.EdgeWeight {
  if forward_heap.empty() || reverse_heap.empty() {
    return @base.invalid_edge_weight
  }

  // Only the forward heap is seeded with negative offsets.
  let min_edge_offset = forward_heap.min_key().value().min(0)
  let meeting : SearchMeeting = {
    node: @base.SPECIAL_NODEID,
    weight: weight_upper_bound.value(),
  }
  while !forward_heap.empty() || !reverse_heap.empty() {
    if !forward_heap.empty() {
      routing_step_ch_into(
        facade,
        forward_heap,
        reverse_heap,
        meeting,
        min_edge_offset,
        force_step_nodes,
        direction=FORWARD_DIRECTION,
      )
    }
    if !reverse_heap.empty() {
      routing_step_ch_into(
        facade,
        reverse_heap,
        forward_heap,
        meeting,
        min_edge_offset,
        force_step_nodes,
        direction=REVERSE_DIRECTION,
      )
    }
  }

  let middle = meeting.node
  let weight = meeting.weight
  let policy = @base.get_instance()
  if !policy.is_mute() && policy.level == @base.LogDebug {
    @base.Log::new(@base.LogDebug)
    .write("Search completed with middle node \{middle} at weight \{weight}")
    .flush()
  }

  if weight_upper_bound.value() <= weight || middle == @base.SPECIAL_NODEID {
    return @base.invalid_edge_weight
  }
  if weight !=
    forward_heap.get_key(middle).value() + reverse_heap.get_key(middle).value() {
    // A self-loop is represented by two copies of the meeting node.
    packed_leg.push(middle)
    packed_leg.push(middle)
  } else {
    retrieve_packed_path_from_heap(
      forward_heap, reverse_heap, middle, packed_leg,
    )
  }
  @base.to_alias(weight)
}

///|
/// Searches already-seeded heaps in callers that also carry endpoint data.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade, Endpoints] search_ch_with_endpoints(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.QueryHeap,
  reverse_heap : @engine_types.QueryHeap,
  packed_leg : Array[@base.NodeID],
  force_step_nodes : ArrayView[@base.NodeID],
  _endpoints : Endpoints,
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> @base.EdgeWeight {
  search_ch(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    packed_leg,
    force_step_nodes,
    weight_upper_bound~,
  )
}

///|
/// Reseeds both heaps and returns the distance along the resulting route.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] get_network_distance_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.QueryHeap,
  reverse_heap : @engine_types.QueryHeap,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  weight_upper_bound~ : @base.EdgeWeight = @base.invalid_edge_weight,
) -> Double raise @base.Exception {
  forward_heap.clear()
  reverse_heap.clear()
  let endpoints : @engine_types.PhantomEndpoints = {
    source_phantom: source,
    target_phantom: target,
  }
  insert_nodes_in_heaps(forward_heap, reverse_heap, endpoints)
  let packed_path = []
  let weight = search_ch_with_endpoints(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    packed_path,
    [],
    endpoints,
    weight_upper_bound~,
  )
  if weight == @base.invalid_edge_weight {
    return 1.7976931348623157e308
  }
  let unpacked_path = []
  unpack_path_ch(facade, packed_path, endpoints, unpacked_path)
  get_path_distance(facade, unpacked_path, source, target)
}

///|
#valtype
priv struct LoopMetric {
  metric : Int32
  distance : @base.EdgeDistance
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] get_loop_metric_by(
  facade : Facade,
  node : @base.NodeID,
  duration : Bool,
) -> LoopMetric {
  let invalid = if duration {
    @base.invalid_edge_duration.value()
  } else {
    @base.invalid_edge_weight.value()
  }
  let mut metric = invalid
  let mut distance = @base.maximal_edge_distance
  let span = facade.get_ch_edge_span(node)
  for offset in span.first..<span.last {
    if !span.accepts(offset) {
      continue
    }
    let edge = offset.reinterpret_as_uint()
    let data = facade.get_routing_edge_data_value(edge)
    if data.forward != 0 &&
      @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge) == node {
      let value = if duration { data.duration } else { data.weight }
      if value < metric {
        metric = value
        distance = @base.to_alias(data.distance)
      }
    }
  }
  { metric, distance, }
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] get_loop_weight(
  facade : Facade,
  node : @base.NodeID,
) -> @base.EdgeWeight {
  @base.to_alias(get_loop_metric_by(facade, node, false).metric)
}

///|
/// Returns the least forward self-loop weight and that edge's distance.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] get_loop_metric(
  facade : Facade,
  node : @base.NodeID,
) -> (@base.EdgeWeight, @base.EdgeDistance) {
  let result = get_loop_metric_by(facade, node, false)
  (@base.to_alias(result.metric), result.distance)
}

///|
/// Returns the least forward self-loop duration and that edge's distance.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] get_loop_metric_duration(
  facade : Facade,
  node : @base.NodeID,
) -> (@base.EdgeDuration, @base.EdgeDistance) {
  let result = get_loop_metric_by(facade, node, true)
  (@base.to_alias(result.metric), result.distance)
}
