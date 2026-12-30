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
#valtype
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
priv struct MLDQueryEndpointPartitions {
  source_forward : @base.PartitionID?
  source_reverse : @base.PartitionID?
  target_forward : @base.PartitionID?
  target_reverse : @base.PartitionID?
}

///|
fn make_mld_query_endpoint_partitions(
  partition : @mld_data.MultiLevelPartitionView,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
) -> MLDQueryEndpointPartitions {
  {
    source_forward: if source.forward_segment_id.enabled {
      Some(partition.get_partition_id(source.forward_segment_id.id))
    } else {
      None
    },
    source_reverse: if source.reverse_segment_id.enabled {
      Some(partition.get_partition_id(source.reverse_segment_id.id))
    } else {
      None
    },
    target_forward: if target.forward_segment_id.enabled {
      Some(partition.get_partition_id(target.forward_segment_id.id))
    } else {
      None
    },
    target_reverse: if target.reverse_segment_id.enabled {
      Some(partition.get_partition_id(target.reverse_segment_id.id))
    } else {
      None
    },
  }
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] get_endpoint_query_level(
  facade : Facade,
  node : @base.NodeID,
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
  endpoint_partitions~ : MLDQueryEndpointPartitions? = None,
) -> @base.LevelID {
  let partition = facade.get_multi_level_partition()
  let node_partition = partition.get_partition_id(node)
  let endpoints = match endpoint_partitions {
    Some(endpoints) => endpoints
    None => make_mld_query_endpoint_partitions(partition, source, target)
  }
  let source_forward = endpoints.source_forward
  let source_reverse = endpoints.source_reverse
  let target_forward = endpoints.target_forward
  let target_reverse = endpoints.target_reverse
  let mut level = @base.INVALID_LEVEL_ID
  if source_forward is Some(source_id) && target_forward is Some(target_id) {
    level = level.min(
      partition.get_query_level_from_partition_ids(
        source_id, target_id, node_partition,
      ),
    )
  }
  if source_forward is Some(source_id) && target_reverse is Some(target_id) {
    level = level.min(
      partition.get_query_level_from_partition_ids(
        source_id, target_id, node_partition,
      ),
    )
  }
  if source_reverse is Some(source_id) && target_forward is Some(target_id) {
    level = level.min(
      partition.get_query_level_from_partition_ids(
        source_id, target_id, node_partition,
      ),
    )
  }
  if source_reverse is Some(source_id) && target_reverse is Some(target_id) {
    level = level.min(
      partition.get_query_level_from_partition_ids(
        source_id, target_id, node_partition,
      ),
    )
  }
  level
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade, P : TableProbe] lowest_different_level(
  facade : Facade,
  node : @base.NodeID,
  phantoms : ArrayView[@engine_types.PhantomNode],
  probe : P,
  stop_at_zero~ : Bool,
) -> @base.LevelID {
  let partition = facade.get_multi_level_partition()
  let node_partition = partition.get_partition_id(node)
  let mut level = @base.INVALID_LEVEL_ID
  for phantom in phantoms {
    if phantom.forward_segment_id.enabled {
      probe.count(LinearEndpoint)
      level = level.min(
        partition.get_highest_different_level_from_partition_ids(
          partition.get_partition_id(phantom.forward_segment_id.id),
          node_partition,
        ),
      )
    }
    if phantom.reverse_segment_id.enabled {
      probe.count(LinearEndpoint)
      level = level.min(
        partition.get_highest_different_level_from_partition_ids(
          partition.get_partition_id(phantom.reverse_segment_id.id),
          node_partition,
        ),
      )
    }
    if stop_at_zero && level == 0 {
      break
    }
  }
  level
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade, P : TableProbe] get_node_query_level(
  facade : Facade,
  node : @base.NodeID,
  query : MLDQuery,
  probe : P,
  endpoint_partitions~ : MLDQueryEndpointPartitions? = None,
) -> @base.LevelID {
  match query {
    Endpoints({ source_phantom, target_phantom, }) =>
      get_endpoint_query_level(
        facade,
        node,
        source_phantom,
        target_phantom,
        endpoint_partitions~,
      )
    CandidatesToTarget({ source_phantoms, target_phantom, }) => {
      let mut level = @base.INVALID_LEVEL_ID
      for source in source_phantoms {
        level = level.min(
          get_endpoint_query_level(facade, node, source, target_phantom),
        )
      }
      level
    }
    EndpointCandidates({ source_phantoms, target_phantoms, }) =>
      lowest_different_level(
        facade,
        node,
        source_phantoms[:],
        probe,
        stop_at_zero=true,
      ).min(
        lowest_different_level(
          facade,
          node,
          target_phantoms[:],
          probe,
          stop_at_zero=true,
        ),
      )
    Restricted(level, _) => level
    Candidates(candidates) =>
      lowest_different_level(
        facade,
        node,
        candidates,
        probe,
        stop_at_zero=false,
      )
    IndexedCandidates(candidates, index, indices) => {
      let mut level = lowest_different_level(
        facade,
        node,
        candidates[index][:],
        probe,
        stop_at_zero=false,
      )
      for other in indices {
        level = level.min(
          lowest_different_level(
            facade,
            node,
            candidates[other][:],
            probe,
            stop_at_zero=false,
          ),
        )
      }
      level
    }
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
  let slot = heap.index_if_was_inserted(node)
  if slot == @ds.INVALID_HANDLE {
    heap.insert(node, weight, data)
  } else if !heap.was_removed_at(slot) &&
    weight.value() < heap.weight_at(slot).value() {
    heap.set_data_at(slot, data)
    heap.decrease_key_at(slot, weight)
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
  relax_mld_node(
    facade,
    heap,
    heap_node.node,
    heap_node.weight.value(),
    heap_node.data,
    query,
    direction~,
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] relax_mld_node(
  facade : Facade,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  node : @base.NodeID,
  weight : Int32,
  data : Data,
  query : MLDQuery,
  direction~ : Bool,
  endpoint_partitions~ : MLDQueryEndpointPartitions? = None,
  weighted_trace~ : MLDWeightedTrace? = None,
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
  let level = get_node_query_level(
    facade,
    node,
    query,
    (),
    endpoint_partitions~,
  )
  let distance = MLDHeapData::distance(data)

  if level >= 1 && !MLDHeapData::from_clique_arc(data) {
    let row = if direction == FORWARD_DIRECTION {
      cells.get_out_row(metric, level, partition.get_cell(level, node), node)
    } else {
      cells.get_in_row(metric, level, partition.get_cell(level, node), node)
    }
    @base.assertion(row.metrics_are_consistent(), "Mismatched shortcut metrics")
    let boundary = row.nodes()
    for i in 0..<row.length() {
      let to = boundary[i]
      let shortcut_weight = row.weight(i).value()
      if shortcut_weight != @base.invalid_edge_weight.value() && node != to {
        let to_weight = weight + shortcut_weight
        let slot = heap.index_if_was_inserted(to)
        if weighted_trace is Some(trace) {
          trace.arc(
            heap,
            node,
            to,
            slot,
            weight,
            shortcut_weight.to_int64(),
            direction,
            true,
          )
        }
        if !can_relax_mld(heap, slot, to_weight) {
          continue
        }
        let to_distance = if distance is Some(base) {
          base.value() + row.distance(i).value()
        } else {
          0.0F
        }
        write_mld_arc(heap, slot, to, to_weight, node, true, to_distance)
      }
    }
  }

  let border = @engine_datafacade.MLDAlgorithmDataFacade::get_border_edge_range(
    facade, level, node,
  )
  for offset in border.first..<border.last {
    let edge = offset.reinterpret_as_uint()
    let traversable = if direction == FORWARD_DIRECTION {
      @engine_datafacade.MLDAlgorithmDataFacade::is_forward_edge(facade, edge)
    } else {
      @engine_datafacade.MLDAlgorithmDataFacade::is_backward_edge(facade, edge)
    }
    if !traversable {
      continue
    }
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    if @engine_datafacade.BaseDataFacade::exclude_node(facade, to) {
      continue
    }
    if query is Restricted(_, cell) &&
      partition.get_cell((level.to_int() + 1).to_byte(), to) != cell {
      continue
    }
    let weighted_node = if direction == FORWARD_DIRECTION { node } else { to }
    let node_weight = @engine_datafacade.MLDAlgorithmDataFacade::get_node_weight(
      facade, weighted_node,
    ).value()
    let turn = @engine_datafacade.MLDAlgorithmDataFacade::get_edge_turn_id(
      facade, edge,
    )
    let turn_penalty = @engine_datafacade.BaseDataFacade::get_weight_penalty_for_edge_id(
        facade, turn,
      )
      .value()
      .to_int()
    let to_weight = weight + node_weight + turn_penalty
    let slot = heap.index_if_was_inserted(to)
    if weighted_trace is Some(trace) {
      trace.arc(
        heap,
        node,
        to,
        slot,
        weight,
        node_weight.to_int64() + turn_penalty.to_int64(),
        direction,
        false,
      )
    }
    if !can_relax_mld(heap, slot, to_weight) {
      continue
    }
    let to_distance = match distance {
      None => 0.0F
      Some(base) =>
        base.value() +
        @engine_datafacade.MLDAlgorithmDataFacade::get_node_distance(
          facade, weighted_node,
        ).value()
    }
    write_mld_arc(heap, slot, to, to_weight, node, false, to_distance)
  }
}

///|
fn[Data] can_relax_mld(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  slot : Int32,
  weight : Int32,
) -> Bool {
  slot == @ds.INVALID_HANDLE ||
  (!heap.was_removed_at(slot) && weight < heap.weight_at(slot).value())
}

///|
fn[Data : MLDHeapData] write_mld_arc(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  slot : Int32,
  to : @base.NodeID,
  weight : Int32,
  parent : @base.NodeID,
  from_clique_arc : Bool,
  distance : Float,
) -> Unit {
  let key = @base.to_alias(weight)
  let data = MLDHeapData::from_arc(
    parent,
    from_clique_arc,
    @base.to_alias(distance),
  )
  if slot == @ds.INVALID_HANDLE {
    heap.insert(to, key, data)
  } else {
    heap.set_data_at(slot, data)
    heap.decrease_key_at(slot, key)
  }
}

///|
/// Settles one node and returns the updated meeting node and upper bound.
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] routing_step_mld_value(
  facade : Facade,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  opposite_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  middle : @base.NodeID,
  upper_bound : @base.EdgeWeight,
  force_step_nodes : ArrayView[@base.NodeID],
  query : MLDQuery,
  direction~ : Bool,
) -> SearchStepResult {
  let meeting : SearchMeeting = { node: middle, weight: upper_bound.value(), }
  routing_step_mld_into(
    facade,
    heap,
    opposite_heap,
    meeting,
    force_step_nodes,
    query,
    direction~,
  )
  { node: meeting.node, weight: @base.to_alias(meeting.weight), }
}

///|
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
  let result = routing_step_mld_value(
    facade,
    heap,
    opposite_heap,
    middle,
    upper_bound,
    force_step_nodes,
    query,
    direction~,
  )
  (result.node, result.weight)
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] routing_step_mld_into(
  facade : Facade,
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  opposite_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  meeting : SearchMeeting,
  force_step_nodes : ArrayView[@base.NodeID],
  query : MLDQuery,
  direction~ : Bool,
  endpoint_partitions~ : MLDQueryEndpointPartitions? = None,
) -> Unit {
  let slot = heap.delete_min_index()
  let node = heap.node_at(slot)
  let node_weight = heap.weight_at(slot).value()
  let data = heap.data_at(slot)
  update_mld_meeting(
    opposite_heap,
    meeting,
    force_step_nodes,
    node,
    node_weight,
    HeapParent::parent(data),
  )
  relax_mld_node(
    facade,
    heap,
    node,
    node_weight,
    data,
    query,
    direction~,
    endpoint_partitions~,
  )
}

///|
fn[Data : HeapParent] update_mld_meeting(
  opposite_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  meeting : SearchMeeting,
  force_step_nodes : ArrayView[@base.NodeID],
  node : @base.NodeID,
  node_weight : Int32,
  parent : @base.NodeID,
) -> Unit {
  let opposite = opposite_heap.index_if_was_inserted(node)
  if opposite != @ds.INVALID_HANDLE {
    let weight = node_weight + opposite_heap.weight_at(opposite).value()
    if weight >= 0 &&
      weight < meeting.weight &&
      !(parent == node &&
      HeapParent::parent(opposite_heap.data_at(opposite)) == node &&
      contains_force_step_node(force_step_nodes, node)) {
      meeting.node = node
      meeting.weight = weight
    }
  }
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
  run_search_mld_observed(
    facade,
    forward_heap,
    reverse_heap,
    force_step_nodes,
    weight_upper_bound,
    query,
    _ => (),
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Data : MLDHeapData,
] run_search_mld_observed(
  facade : Facade,
  forward_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  reverse_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound : @base.EdgeWeight,
  query : MLDQuery,
  on_step : (Bool) -> Unit,
) -> (@base.NodeID, @base.EdgeWeight)? {
  if forward_heap.empty() || reverse_heap.empty() {
    return None
  }
  let upper_bound = weight_upper_bound.value()
  let meeting : SearchMeeting = {
    node: @base.SPECIAL_NODEID,
    weight: upper_bound,
  }
  let mut forward_min = forward_heap.min_key().value()
  let mut reverse_min = reverse_heap.min_key().value()
  let endpoint_partitions = match query {
    Endpoints({ source_phantom, target_phantom, }) =>
      Some(
        make_mld_query_endpoint_partitions(
          facade.get_multi_level_partition(),
          source_phantom,
          target_phantom,
        ),
      )
    _ => None
  }
  // Keep the last minimum for a direction whose heap becomes empty.
  while (!forward_heap.empty() || !reverse_heap.empty()) &&
        forward_min + reverse_min < meeting.weight {
    if !forward_heap.empty() {
      on_step(FORWARD_DIRECTION)
      routing_step_mld_into(
        facade,
        forward_heap,
        reverse_heap,
        meeting,
        force_step_nodes,
        query,
        direction=FORWARD_DIRECTION,
        endpoint_partitions~,
      )
      if !forward_heap.empty() {
        forward_min = forward_heap.min_key().value()
      }
    }
    if !reverse_heap.empty() {
      on_step(REVERSE_DIRECTION)
      routing_step_mld_into(
        facade,
        reverse_heap,
        forward_heap,
        meeting,
        force_step_nodes,
        query,
        direction=REVERSE_DIRECTION,
        endpoint_partitions~,
      )
      if !reverse_heap.empty() {
        reverse_min = reverse_heap.min_key().value()
      }
    }
  }
  if meeting.weight >= upper_bound || meeting.node == @base.SPECIAL_NODEID {
    None
  } else {
    Some((meeting.node, @base.to_alias(meeting.weight)))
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
  search_mld_with_recursive_observer(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    force_step_nodes,
    weight_upper_bound,
    query,
    () => (),
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] search_mld_with_recursive_observer(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  forward_heap : @engine_types.MLDQueryHeap,
  reverse_heap : @engine_types.MLDQueryHeap,
  force_step_nodes : ArrayView[@base.NodeID],
  weight_upper_bound : @base.EdgeWeight,
  query : MLDQuery,
  on_recursive_search : () -> Unit,
  on_step~ : (Bool) -> Unit = _ => (),
) -> UnpackedPath {
  guard run_search_mld_observed(
      facade, forward_heap, reverse_heap, force_step_nodes, weight_upper_bound, query,
      on_step,
    )
    is Some((middle, weight)) else {
    return { weight: @base.invalid_edge_weight, nodes: [], edges: [], }
  }
  let packed_path = retrieve_packed_path_from_heap_mld(
    forward_heap, reverse_heap, middle,
  )
  unpack_packed_path_mld(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    force_step_nodes,
    query,
    middle,
    weight,
    packed_path,
    on_recursive_search~,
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
  on_recursive_search~ : () -> Unit = () => (),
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

    let level = get_node_query_level(facade, source, query, ())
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
    on_recursive_search()
    let subpath = search_mld_with_recursive_observer(
      engine_working_data,
      facade,
      forward_heap,
      reverse_heap,
      force_step_nodes,
      @base.invalid_edge_weight,
      Restricted(sublevel, cell_id),
      on_recursive_search,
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
