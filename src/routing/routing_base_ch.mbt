// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_ch.hpp, src/engine/routing_algorithms/routing_base_ch.cpp
// Original copyright notice retained below.

///|
pub const ENABLE_STALLING : Bool = true

///|
pub const DISABLE_STALLING : Bool = false

///|
fn is_ch_edge_in_direction(
  data : @engine_datafacade.CHEdgeData,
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
pub fn[Data] stall_at_node(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  heap_node : @ds.HeapNode[@base.NodeID, @base.EdgeWeight, Data],
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  direction~ : Bool,
) -> Bool {
  for it = facade.get_adjacent_edge_range(heap_node.node).begin()
      !it.is_end()
      it = it.next() {
    let edge = it.current().reinterpret_as_uint()
    let data = facade.get_edge_data(edge)
    if is_ch_edge_in_direction(data, !direction) {
      // CH search edges have positive weights.
      let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
      if heap.get_heap_node_if_was_inserted(to) is Some(neighbor) &&
        neighbor.weight + data.weight < heap_node.weight {
        return true
      }
    }
  }
  false
}

///|
pub fn relax_outgoing_edges_ch(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  heap_node : @ds.HeapNode[
    @base.NodeID,
    @base.EdgeWeight,
    @engine_types.HeapData,
  ],
  heap : @engine_types.QueryHeap,
  direction~ : Bool,
) -> Unit {
  for it = facade.get_adjacent_edge_range(heap_node.node).begin()
      !it.is_end()
      it = it.next() {
    let edge = it.current().reinterpret_as_uint()
    let data = facade.get_edge_data(edge)
    if !is_ch_edge_in_direction(data, direction) {
      continue
    }
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    // CH search edges have positive weights.
    let weight = heap_node.weight + data.weight
    match heap.get_heap_node_if_was_inserted(to) {
      None =>
        heap.insert(to, weight, @engine_types.HeapData::new(heap_node.node))
      Some(neighbor) if weight < neighbor.weight => {
        neighbor.data = @engine_types.HeapData::new(heap_node.node)
        neighbor.weight = weight
        heap.decrease_key_heap_node(neighbor)
      }
      Some(_) => ()
    }
  }
}

///|
/// Settles the current minimum and returns the updated meeting node and bound.
pub fn routing_step_ch(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  heap : @engine_types.QueryHeap,
  opposite_heap : @engine_types.QueryHeap,
  middle : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  min_edge_offset : @base.EdgeWeight,
  force_step_nodes : ArrayView[@base.NodeID],
  direction~ : Bool,
  stalling~ : Bool = ENABLE_STALLING,
) -> (@base.NodeID, @base.EdgeWeight) {
  let heap_node = heap.delete_min_get_heap_node()
  let node = heap_node.node
  let mut middle = middle
  let mut upper_bound = upper_bound
  if opposite_heap.get_heap_node_if_was_inserted(node) is Some(opposite) {
    let weight = heap_node.weight + opposite.weight
    if weight.value() >= 0 &&
      weight <= upper_bound &&
      !should_force_step(force_step_nodes, heap_node, opposite) {
      middle = node
      upper_bound = weight
    } else {
      // A forced step on the same segment can still be satisfied by a loop.
      for it = facade.get_adjacent_edge_range(node).begin()
          !it.is_end()
          it = it.next() {
        let edge = it.current().reinterpret_as_uint()
        let data = facade.get_edge_data(edge)
        if is_ch_edge_in_direction(data, direction) &&
          @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge) ==
          node {
          let loop_weight = weight + data.weight
          if loop_weight.value() >= 0 && loop_weight < upper_bound {
            middle = node
            upper_bound = loop_weight
          }
        }
      }
    }
  }

  // The nonpositive offset keeps different starting offsets from pruning
  // a reachable path before the two searches have met.
  if heap_node.weight + min_edge_offset > upper_bound {
    heap.delete_all()
  } else if !stalling || !stall_at_node(facade, heap_node, heap, direction~) {
    relax_outgoing_edges_ch(facade, heap_node, heap, direction~)
  }
  (middle, upper_bound)
}

///|
fn find_ch_path_edge(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @base.EdgeID {
  let forward = facade.find_smallest_edge(from, to, data => data.forward != 0)
  if forward == @base.SPECIAL_EDGEID {
    facade.find_smallest_edge(to, from, data => data.backward != 0)
  } else {
    forward
  }
}

///|
/// Visits original edges in travel order, reporting both endpoints and the edge ID.
pub fn unpack_path_ch_with_callback(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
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
    let data = facade.get_edge_data(edge)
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
        let data = @engine_datafacade.CHAlgorithmDataFacade::get_edge_data(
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
pub fn unpack_edge(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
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
pub fn search_ch(
  _engine_working_data : @engine_types.CHSearchEngineData,
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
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
  let min_edge_offset : @base.EdgeWeight = @base.to_alias(
    forward_heap.min_key().value().min(0),
  )
  let mut middle = @base.SPECIAL_NODEID
  let mut weight = weight_upper_bound
  while !forward_heap.empty() || !reverse_heap.empty() {
    if !forward_heap.empty() {
      let (node, bound) = routing_step_ch(
        facade,
        forward_heap,
        reverse_heap,
        middle,
        weight,
        min_edge_offset,
        force_step_nodes,
        direction=FORWARD_DIRECTION,
      )
      middle = node
      weight = bound
    }
    if !reverse_heap.empty() {
      let (node, bound) = routing_step_ch(
        facade,
        reverse_heap,
        forward_heap,
        middle,
        weight,
        min_edge_offset,
        force_step_nodes,
        direction=REVERSE_DIRECTION,
      )
      middle = node
      weight = bound
    }
  }

  @base.Log::new(@base.LogDebug)
  .write(
    "Search completed with middle node \{middle} at weight \{weight.value()}",
  )
  .flush()

  if weight_upper_bound <= weight || middle == @base.SPECIAL_NODEID {
    return @base.invalid_edge_weight
  }
  if weight != forward_heap.get_key(middle) + reverse_heap.get_key(middle) {
    // A self-loop is represented by two copies of the meeting node.
    packed_leg.push(middle)
    packed_leg.push(middle)
  } else {
    retrieve_packed_path_from_heap(
      forward_heap, reverse_heap, middle, packed_leg,
    )
  }
  weight
}

///|
/// Searches already-seeded heaps in callers that also carry endpoint data.
pub fn[Endpoints] search_ch_with_endpoints(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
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
fn[Metric : Compare] get_loop_metric_by(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  node : @base.NodeID,
  invalid : Metric,
  metric_of : (@engine_datafacade.CHEdgeData) -> Metric,
) -> (Metric, @base.EdgeDistance) {
  let mut metric = invalid
  let mut distance = @base.maximal_edge_distance
  for it = facade.get_adjacent_edge_range(node).begin()
      !it.is_end()
      it = it.next() {
    let edge = it.current().reinterpret_as_uint()
    let data = facade.get_edge_data(edge)
    if data.forward != 0 &&
      @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge) == node {
      let value = metric_of(data)
      if value < metric {
        metric = value
        distance = data.distance
      }
    }
  }
  (metric, distance)
}

///|
/// Returns the least forward self-loop weight and that edge's distance.
pub fn get_loop_metric(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  node : @base.NodeID,
) -> (@base.EdgeWeight, @base.EdgeDistance) {
  get_loop_metric_by(facade, node, @base.invalid_edge_weight, data => {
    data.weight
  })
}

///|
/// Returns the least forward self-loop duration and that edge's distance.
pub fn get_loop_metric_duration(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  node : @base.NodeID,
) -> (@base.EdgeDuration, @base.EdgeDistance) {
  get_loop_metric_by(facade, node, @base.invalid_edge_duration, data => {
    @base.to_alias(data.duration)
  })
}
