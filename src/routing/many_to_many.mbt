// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/many_to_many.hpp, src/engine/routing_algorithms/many_to_many_ch.cpp, src/engine/routing_algorithms/many_to_many_mld.cpp

///|
#valtype
priv struct TableBucket {
  node : @base.NodeID
  column : Int32
  weight : Int32
  duration : Int32
  distance : Float
  approach : Int32
}

///|
const TABLE_BUCKET_BATCH_SIZE = 256

///|
fn table_bucket_batch() -> FixedArray[TableBucket] {
  FixedArray::make(TABLE_BUCKET_BATCH_SIZE, {
    node: 0,
    column: 0,
    weight: 0,
    duration: 0,
    distance: 0.0F,
    approach: 0,
  })
}

///|
fn append_table_bucket_batch(
  buckets : Array[TableBucket],
  batch : FixedArray[TableBucket],
  count : Int32,
) -> Unit {
  let start = buckets.length()
  let end = start + count
  let capacity = buckets.capacity()
  if end > capacity {
    buckets.reserve_capacity(end.max(capacity + capacity / 2))
  }
  buckets.resize(end, batch[0])
  for i in 0..<count {
    buckets[start + i] = batch[i]
  }
}

///|
fn[P : TableProbe] sort_table_buckets(
  buckets : Array[TableBucket],
  ch : Bool,
  probe : P,
) -> Unit {
  buckets.sort_by((a, b) => {
    probe.count(BucketSort)
    let by_node = a.node.compare(b.node)
    if by_node != 0 {
      by_node
    } else if ch {
      // CH previously sorted the same slot indices by (node, column)
      // when repeated seeds yielded duplicate keys.
      a.column.compare(b.column)
    } else {
      0
    }
  })
}

///|
fn[P : TableProbe] first_table_bucket(
  buckets : Array[TableBucket],
  node : @base.NodeID,
  probe : P,
) -> Int32 {
  for lo = 0, hi = buckets.length(); lo < hi; {
    probe.count(BucketBinary)
    let mid = lo + (hi - lo) / 2
    if buckets[mid].node < node {
      continue mid + 1, hi
    }
    continue lo, mid
  } nobreak {
    lo
  }
}

///|
priv struct TableEndpoint {
  column_index : Int32
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  approach : @base.EdgeWeight
}

///|
priv struct ManyToManyTable {
  weights : FixedArray[Int32]
  durations : FixedArray[Int32]
  distances : FixedArray[Float]
}

///|
fn ManyToManyTable::new(
  size : Int32,
  calculate_distance : Bool,
  unreachable_distance : @base.EdgeDistance,
) -> ManyToManyTable {
  {
    weights: FixedArray::make(size, @base.invalid_edge_weight.value()),
    durations: FixedArray::make(size, @base.maximal_edge_duration.value()),
    distances: FixedArray::make(
      if calculate_distance {
        size
      } else {
        0
      },
      unreachable_distance.value(),
    ),
  }
}

///|
fn ManyToManyTable::result(
  self : ManyToManyTable,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  // Materialize the public metric types once after all updates.
  let unreachable_duration = @base.maximal_edge_duration.value()
  let unreachable_distance = @base.invalid_edge_distance.value()
  (
    Array::makei(self.durations.length(), index => {
      let duration = self.durations[index]
      if duration == unreachable_duration {
        @base.maximal_edge_duration
      } else {
        @base.to_alias(duration)
      }
    }),
    Array::makei(self.distances.length(), index => {
      let distance = self.distances[index]
      if distance == unreachable_distance {
        @base.invalid_edge_distance
      } else {
        @base.to_alias(distance)
      }
    }),
  )
}

///|
fn ManyToManyTable::update_mld(
  self : ManyToManyTable,
  index : Int32,
  weight : Int32,
  duration : Int32,
  distance : Float,
) -> Unit {
  let current_distance = if self.distances.length() == 0 {
    0.0F
  } else {
    self.distances[index]
  }
  if weight < self.weights[index] ||
    (
      weight == self.weights[index] &&
      (
        duration < self.durations[index] ||
        (
          duration == self.durations[index] &&
          distance.compare(current_distance) < 0
        )
      )
    ) {
    self.weights[index] = weight
    self.durations[index] = duration
    if self.distances.length() != 0 {
      self.distances[index] = distance
    }
  }
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] relax_many_to_many_ch(
  facade : Facade,
  node : @base.NodeID,
  node_weight : Int32,
  settled : @engine_types.ManyToManyHeapData,
  heap : @engine_types.ManyToManyQueryHeap,
  direction~ : Bool,
) -> Unit {
  if stall_at_ch_node(facade, node, node_weight, heap, direction~) {
    return
  }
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
    @base.assertion(data.weight > 0, "Invalid edge weight")
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    let weight = node_weight + data.weight
    let duration = settled.duration.value() + data.duration
    let slot = heap.index_if_was_inserted(to)
    if slot != @ds.INVALID_HANDLE {
      let previous_weight = heap.weight_at(slot).value()
      if weight > previous_weight ||
        (
          weight == previous_weight &&
          duration >= heap.data_at(slot).duration.value()
        ) {
        continue
      }
    }
    let next = @engine_types.ManyToManyHeapData::new(
      node,
      @base.to_alias(duration),
      @base.to_alias(settled.distance.value() + data.distance),
      settled.approach,
    )
    let key = @base.to_alias(weight)
    if slot == @ds.INVALID_HANDLE {
      heap.insert(to, key, next)
    } else {
      heap.set_data_at(slot, next)
      heap.decrease_key_at(slot, key)
    }
  }
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] update_many_to_many_ch(
  facade : Facade,
  table : ManyToManyTable,
  index : Int32,
  node : @base.NodeID,
  node_weight : Int32,
  settled : @engine_types.ManyToManyHeapData,
  bucket : TableBucket,
) -> Unit {
  let weight = node_weight + bucket.weight
  let duration = settled.duration.value() + bucket.duration
  let distance = settled.distance.value() + bucket.distance
  let approach = settled.approach.value() + bucket.approach
  // The graph portion determines whether the endpoints require a loop.
  if weight - approach < 0 {
    let loop_weight = get_loop_metric_by(facade, node, false).metric
    if loop_weight != @base.invalid_edge_weight.value() {
      let total_weight = weight + loop_weight
      if total_weight - approach >= 0 {
        let loop_metric = get_loop_metric_by(facade, node, true)
        if total_weight < table.weights[index] {
          table.weights[index] = total_weight
        }
        let total_duration = duration + loop_metric.metric
        if total_duration < table.durations[index] {
          table.durations[index] = total_duration
        }
        let total_distance = distance + loop_metric.distance.value()
        if table.distances.length() != 0 &&
          total_distance.compare(table.distances[index]) < 0 {
          table.distances[index] = total_distance
        }
      }
    }
  } else if weight < table.weights[index] ||
    (weight == table.weights[index] && duration < table.durations[index]) {
    table.weights[index] = weight
    table.durations[index] = duration
    if table.distances.length() != 0 {
      table.distances[index] = distance
    }
  }
}

///|
/// Returns durations and optional distances in source-major order.
pub fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] many_to_many_search_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  source_indices : ArrayView[Int32],
  target_indices : ArrayView[Int32],
  calculate_distance : Bool,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  let node_count = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).reinterpret_as_int()
  let width = target_indices.length()
  let table = ManyToManyTable::new(
    source_indices.length() * width,
    calculate_distance,
    @base.maximal_edge_distance,
  )
  if source_indices.is_empty() || target_indices.is_empty() {
    return table.result()
  }
  let buckets : Array[TableBucket] = []
  let batch = table_bucket_batch()
  engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
    node_count,
  )
  let heap = engine_working_data.many_to_many_heap.unwrap()
  for column, target_index in target_indices {
    heap.clear()
    insert_target_in_heap(heap, candidates_list[target_index])
    while !heap.empty() {
      let mut count = 0
      while count < batch.length() && !heap.empty() {
        let slot = heap.delete_min_index()
        let node = heap.node_at(slot)
        let weight = heap.weight_at(slot).value()
        let data = heap.data_at(slot)
        batch[count] = {
          node,
          column,
          weight,
          duration: data.duration.value(),
          distance: data.distance.value(),
          approach: data.approach.value(),
        }
        count += 1
        relax_many_to_many_ch(
          facade,
          node,
          weight,
          data,
          heap,
          direction=REVERSE_DIRECTION,
        )
      }
      append_table_bucket_batch(buckets, batch, count)
    }
  }
  sort_table_buckets(buckets, true, ())
  for row, source_index in source_indices {
    heap.clear()
    insert_source_in_heap(heap, candidates_list[source_index])
    while !heap.empty() {
      let slot = heap.delete_min_index()
      let node = heap.node_at(slot)
      let weight = heap.weight_at(slot).value()
      let data = heap.data_at(slot)
      for index in first_table_bucket(buckets, node, ())..<buckets.length() {
        let bucket = buckets[index]
        if bucket.node != node {
          break
        }
        update_many_to_many_ch(
          facade,
          table,
          row * width + bucket.column,
          node,
          weight,
          data,
          bucket,
        )
      }
      relax_many_to_many_ch(
        facade,
        node,
        weight,
        data,
        heap,
        direction=FORWARD_DIRECTION,
      )
    }
  }
  table.result()
}

///|
// The unit implementation is specialized away in ordinary searches. Only
// white-box queries supply an observer, scoped to a single table.
priv trait TableProbe {
  fn count(Self, TableWork) -> Unit
  fn visit(Self, TableVisit, @base.LevelID) -> Unit
  fn boundary(Self, @mld_data.ConstCell, @base.NodeID, Bool, @base.LevelID) -> Unit
  fn heap_start(Self, MLDTableHeap) -> Unit
  fn heap_end(Self, MLDTableHeap) -> Unit
  fn endpoints(Self, Array[@base.NodeID]) -> Unit
  fn buckets(Self, Array[TableBucket]) -> Unit
}

///|
priv enum TableWork {
  LinearEndpoint
  EndpointSort
  EndpointBinary
  EndpointNeighbor
  BucketSort
  BucketBinary
  BucketScan
  DirectSeed
}

///|
priv enum TableVisit {
  Settled
  Border
  Clique
}

///|
#inline
impl TableProbe for Unit with fn count(_, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn visit(_, _, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn boundary(_, _, _, _, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn heap_start(_, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn heap_end(_, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn endpoints(_, _) {
  ()
}

///|
#inline
impl TableProbe for Unit with fn buckets(_, _) {
  ()
}

///|
#inline
fn[P : TableProbe] pop_mld_table_heap(heap : MLDTableHeap, probe : P) -> Int32 {
  probe.heap_start(heap)
  let slot = heap.delete_min_index()
  probe.heap_end(heap)
  slot
}

///|
fn update_mld_table_heap(
  heap : MLDTableHeap,
  node : @base.NodeID,
  weight : Int32,
  parent : @base.NodeID,
  from_clique_arc : Bool,
  duration : Int32,
  distance : Float,
  approach : @base.EdgeWeight,
) -> Unit {
  let slot = heap.index.peek_index(node)
  let slots = heap.slots
  if slot != @ds.INVALID_HANDLE {
    let previous = slots.weight_at(slot).value()
    if weight > previous || slots.was_removed_at(slot) {
      return
    }
    if weight == previous {
      let current = slots.data_at(slot)
      let old_duration = current.duration.value()
      let old_distance = current.distance.value()
      guard duration < old_duration ||
        (
          duration == old_duration &&
          (
            distance.compare(old_distance) < 0 ||
            (distance == old_distance && parent < current.parent)
          )
        ) else {
        return
      }
    } else {
      slots.weights[slot] = @base.to_alias(weight)
      heap.sift_up(slots.handles[slot], table_heap_key(weight, slot))
    }
  }
  let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
    parent,
    from_clique_arc,
    @base.to_alias(duration),
    @base.to_alias(distance),
    approach,
  )
  if slot == @ds.INVALID_HANDLE {
    heap.insert(node, @base.to_alias(weight), data)
  } else {
    slots.set_data_at(slot, data)
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
] relax_many_to_many_mld_border(
  facade : Facade,
  probe : P,
  heap : MLDTableHeap,
  node : @base.NodeID,
  weight : Int32,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
  level : @base.LevelID,
  direction~ : Bool,
) -> Unit {
  let border = @engine_datafacade.MLDAlgorithmDataFacade::get_border_edge_range(
    facade, level, node,
  )
  let duration = data.duration.value()
  let distance = data.distance.value()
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
    let turn = @engine_datafacade.MLDAlgorithmDataFacade::get_edge_turn_id(
      facade, edge,
    )
    let weighted_node = if direction == FORWARD_DIRECTION { node } else { to }
    let node_weight = @engine_datafacade.MLDAlgorithmDataFacade::get_node_weight(
      facade, weighted_node,
    ).value()
    let node_duration = @engine_datafacade.MLDAlgorithmDataFacade::get_node_duration(
      facade, weighted_node,
    ).value()
    let node_distance = @engine_datafacade.MLDAlgorithmDataFacade::get_node_distance(
      facade, weighted_node,
    ).value()
    let turn_weight = node_weight +
      @engine_datafacade.BaseDataFacade::get_weight_penalty_for_edge_id(
        facade, turn,
      )
      .value()
      .to_int()
    let turn_duration = node_duration +
      @engine_datafacade.BaseDataFacade::get_duration_penalty_for_edge_id(
        facade, turn,
      )
      .value()
      .to_int()
    @base.assertion(node_weight + turn_weight > 0, "Invalid edge weight")
    probe.visit(Border, level)
    // Bracket the call, including rejected updates, without capturing the heap.
    probe.heap_start(heap)
    update_mld_table_heap(
      heap,
      to,
      weight + turn_weight,
      node,
      false,
      duration + turn_duration,
      distance + node_distance,
      data.approach,
    )
    probe.heap_end(heap)
  }
}

///|
priv struct MLDQueryLevelIndex {
  partition : @mld_data.MultiLevelPartitionView
  endpoint_nodes : Array[@base.NodeID]
  endpoint_partitions : Array[@base.PartitionID]
}

///|
priv struct MLDQueryEndpoint {
  node : @base.NodeID
  partition : @base.PartitionID
}

///|
fn[P : TableProbe] MLDQueryLevelIndex::new(
  partition : @mld_data.MultiLevelPartitionView,
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  start_index : Int32,
  indices : ArrayView[Int32],
  probe : P,
) -> MLDQueryLevelIndex? {
  let endpoint_nodes : Array[@base.NodeID] = []
  fn add_phantom(phantom : @engine_types.PhantomNode) -> Unit {
    if phantom.forward_segment_id.enabled {
      endpoint_nodes.push(phantom.forward_segment_id.id)
    }
    if phantom.reverse_segment_id.enabled {
      endpoint_nodes.push(phantom.reverse_segment_id.id)
    }
  }
  // The start list is included in every query, alongside the selected end lists.
  for phantom in candidates[start_index] {
    add_phantom(phantom)
  }
  for candidate_index in indices {
    for phantom in candidates[candidate_index] {
      add_phantom(phantom)
    }
  }
  if endpoint_nodes.length() < 8 {
    return None
  }
  let endpoints : Array[MLDQueryEndpoint] = endpoint_nodes.map(node => {
    node,
    partition: partition.get_partition_id(node),
  })
  probe.endpoints(endpoint_nodes)
  endpoints.sort_by((left, right) => {
    probe.count(EndpointSort)
    left.partition.compare(right.partition)
  })
  let sorted_nodes = endpoints.map(endpoint => endpoint.node)
  let sorted_partitions = endpoints.map(endpoint => endpoint.partition)
  Some({
    partition,
    endpoint_nodes: sorted_nodes,
    endpoint_partitions: sorted_partitions,
  })
}

///|
// Higher levels occupy more significant bits. All IDs sharing a prefix
// form one interval, so a longest shared prefix is attained by a neighbor
// of the lower bound. Equal IDs give level zero, including duplicates.
fn[P : TableProbe] MLDQueryLevelIndex::level(
  self : MLDQueryLevelIndex,
  node : @base.NodeID,
  probe : P,
) -> @base.LevelID {
  let partition = self.partition
  let node_partition = partition.get_partition_id(node)
  let endpoints = self.endpoint_nodes
  let endpoint_partitions = self.endpoint_partitions
  for lo = 0, hi = endpoints.length(); lo < hi; {
    probe.count(EndpointBinary)
    let mid = lo + (hi - lo) / 2
    if endpoint_partitions[mid] < node_partition {
      continue mid + 1, hi
    }
    continue lo, mid
  } nobreak {
    let mut level = @base.INVALID_LEVEL_ID
    if lo > 0 {
      probe.count(EndpointNeighbor)
      level = level.min(
        partition.get_highest_different_level_from_partition_ids(
          node_partition,
          endpoint_partitions[lo - 1],
        ),
      )
    }
    if lo < endpoints.length() {
      probe.count(EndpointNeighbor)
      level = level.min(
        partition.get_highest_different_level_from_partition_ids(
          node_partition,
          endpoint_partitions[lo],
        ),
      )
    }
    level
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
] relax_many_to_many_mld(
  facade : Facade,
  probe : P,
  heap : MLDTableHeap,
  node : @base.NodeID,
  weight : Int32,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
  query : MLDQuery,
  maximal_level : @base.LevelID,
  direction~ : Bool,
  indexed_endpoints~ : MLDQueryLevelIndex? = None,
  emit_boundary~ : Bool = true,
) -> Unit {
  @base.assertion(
    !@engine_datafacade.BaseDataFacade::exclude_node(facade, node),
    "Excluded search node",
  )
  let level = match indexed_endpoints {
    Some(index) => index.level(node, probe)
    None => get_node_query_level(facade, node, query, probe)
  }
  probe.visit(Settled, level)
  if level >= maximal_level {
    return
  }
  if level >= 1 && !data.from_clique_arc {
    let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
      facade,
    )
    let cells = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_storage(
      facade,
    )
    let metric = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_metric(
      facade,
    )
    let forward = direction == FORWARD_DIRECTION
    let row = if forward {
      cells.get_out_row(metric, level, partition.get_cell(level, node), node)
    } else {
      cells.get_in_row(metric, level, partition.get_cell(level, node), node)
    }
    if emit_boundary {
      // Keep the observer contract used by white-box table probes. Production
      // searches disable this compatibility-only callback and use the row.
      probe.boundary(
        cells.get_cell(metric, level, partition.get_cell(level, node)),
        node,
        forward,
        level,
      )
    }
    @base.assertion(row.metrics_are_consistent(), "Mismatched shortcut metrics")
    let invalid_weight = @base.invalid_edge_weight.value()
    let duration = data.duration.value()
    let distance = data.distance.value()
    for index in 0..<row.length() {
      let to = row.nodes()[index]
      let shortcut_weight = row.weight(index).value()
      if shortcut_weight != invalid_weight && node != to {
        probe.visit(Clique, level)
        probe.heap_start(heap)
        update_mld_table_heap(
          heap,
          to,
          weight + shortcut_weight,
          node,
          true,
          duration + row.duration(index).value(),
          distance + row.distance(index).value(),
          data.approach,
        )
        probe.heap_end(heap)
      }
    }
  }
  relax_many_to_many_mld_border(
    facade,
    probe,
    heap,
    node,
    weight,
    data,
    level,
    direction~,
  )
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] reset_mld_table_heap(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
) -> MLDTableHeap {
  let nodes = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  )
  let border_nodes = @engine_datafacade.MLDAlgorithmDataFacade::get_max_border_node_id(
      facade,
    ) +
    1
  MLDTableHeap::new(
    engine_working_data,
    nodes.reinterpret_as_int(),
    border_nodes.reinterpret_as_int(),
  )
}

///|
#inline
fn visit_mld_table_endpoints(
  candidates : @engine_types.PhantomNodeCandidates,
  source~ : Bool,
  visit : (
    @base.NodeID,
    @base.EdgeWeight,
    @base.EdgeDuration,
    @base.EdgeDistance,
    @base.EdgeWeight,
  ) -> Unit,
) -> Unit {
  for phantom in candidates {
    if source {
      if phantom.is_valid_forward_source() {
        visit(
          phantom.forward_segment_id.id,
          phantom.get_forward_weight_as_source(),
          phantom.get_forward_duration_as_source(),
          phantom.get_forward_distance_as_source(),
          phantom.approach_weight,
        )
      }
      if phantom.is_valid_reverse_source() {
        visit(
          phantom.reverse_segment_id.id,
          phantom.get_reverse_weight_as_source(),
          phantom.get_reverse_duration_as_source(),
          phantom.get_reverse_distance_as_source(),
          phantom.approach_weight,
        )
      }
    } else {
      if phantom.is_valid_forward_target() {
        visit(
          phantom.forward_segment_id.id,
          phantom.get_forward_weight_as_target(),
          phantom.get_forward_duration_as_target(),
          phantom.get_forward_distance_as_target(),
          phantom.approach_weight,
        )
      }
      if phantom.is_valid_reverse_target() {
        visit(
          phantom.reverse_segment_id.id,
          phantom.get_reverse_weight_as_target(),
          phantom.get_reverse_duration_as_target(),
          phantom.get_reverse_distance_as_target(),
          phantom.approach_weight,
        )
      }
    }
  }
}

///|
fn many_to_many_mld_finish_at_node(
  targets : Map[@base.NodeID, Array[TableEndpoint]],
  table : ManyToManyTable,
  node : @base.NodeID,
  weight : Int32,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
) -> Unit {
  guard targets.get(node) is Some(buckets) else { return }
  let mut remaining = 0
  for bucket in buckets {
    let path_weight = weight + bucket.weight.value()
    if path_weight - (data.approach.value() + bucket.approach.value()) >= 0 {
      table.update_mld(
        bucket.column_index,
        path_weight,
        data.duration.value() + bucket.duration.value(),
        data.distance.value() + bucket.distance.value(),
      )
    } else {
      buckets[remaining] = bucket
      remaining += 1
    }
  }
  if remaining == 0 {
    targets.remove(node)
  } else {
    buckets.truncate(remaining)
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
] one_to_many_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  probe : P,
  use_index : Bool,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  start_index : Int32,
  end_indices : ArrayView[Int32],
  calculate_distance : Bool,
  direction~ : Bool,
  emit_boundary~ : Bool = true,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  let table = ManyToManyTable::new(
    end_indices.length(),
    calculate_distance,
    @base.maximal_edge_distance,
  )
  let targets : Map[@base.NodeID, Array[TableEndpoint]] = Map([])
  for column, index in end_indices {
    visit_mld_table_endpoints(
      candidates_list[index],
      source=direction == REVERSE_DIRECTION,
      (node, weight, duration, distance, approach) => {
        targets
        .get_or_init(node, () => [])
        .push({ column_index: column, weight, duration, distance, approach, })
      },
    )
  }
  let heap = reset_mld_table_heap(engine_working_data, facade)
  defer heap.finish()
  visit_mld_table_endpoints(
    candidates_list[start_index],
    source=direction == FORWARD_DIRECTION,
    (node, weight, duration, distance, approach) => {
      let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
        node, false, duration, distance, approach,
      )
      if targets.contains(node) {
        probe.count(DirectSeed)
        // A direct match can be unreachable until the search returns via a loop.
        many_to_many_mld_finish_at_node(
          targets,
          table,
          node,
          weight.value(),
          data,
        )
        relax_many_to_many_mld_border(
          facade,
          probe,
          heap,
          node,
          weight.value(),
          data,
          0,
          direction~,
        )
      } else {
        heap.insert(node, weight, data)
      }
    },
  )
  let query = IndexedCandidates(candidates_list, start_index, end_indices)
  if heap.keys.is_empty() || targets.is_empty() {
    return table.result()
  }
  let indexed_endpoints = if use_index {
    MLDQueryLevelIndex::new(
      @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
        facade,
      ),
      candidates_list,
      start_index,
      end_indices,
      probe,
    )
  } else {
    None
  }
  while !heap.keys.is_empty() && !targets.is_empty() {
    let settled = pop_mld_table_heap(heap, probe)
    let node = heap.slots.node_at(settled)
    let weight = heap.slots.weight_at(settled).value()
    let data = heap.slots.data_at(settled)
    many_to_many_mld_finish_at_node(targets, table, node, weight, data)
    relax_many_to_many_mld(
      facade,
      probe,
      heap,
      node,
      weight,
      data,
      query,
      @base.INVALID_LEVEL_ID,
      direction~,
      indexed_endpoints~,
      emit_boundary~,
    )
  }
  table.result()
}

///|
fn MLDTableHeap::seed(
  self : MLDTableHeap,
  candidates : @engine_types.PhantomNodeCandidates,
  source~ : Bool,
) -> Unit {
  self.clear()
  visit_mld_table_endpoints(candidates, source~, (
    node,
    weight,
    duration,
    distance,
    approach,
  ) => {
    self.insert(
      node,
      weight,
      ManyToManyRouteHeapData::from_seed(node, duration, distance, approach),
    )
  })
}

///|
#valtype
priv struct BucketSpan {
  first : Int32
  last : Int32
}

///|
// A white-box layout can replay the sorted search with the same heap,
// relaxation order and matrix updates as the production layout.
priv trait MLDBucketLayout {
  fn prepare(Self, Array[TableBucket]) -> Unit
  fn lookup(Self, Array[TableBucket], @base.NodeID, Int32) -> BucketSpan
  fn matches(Self, @base.NodeID, @base.NodeID) -> Bool
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
  B : MLDBucketLayout,
] bidirectional_many_to_many_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  probe : P,
  layout : B,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  start_indices : ArrayView[Int32],
  end_indices : ArrayView[Int32],
  calculate_distance : Bool,
  direction~ : Bool,
  emit_boundary~ : Bool = true,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  let table = ManyToManyTable::new(
    start_indices.length() * end_indices.length(),
    calculate_distance,
    @base.invalid_edge_distance,
  )
  if start_indices.is_empty() || end_indices.is_empty() {
    return table.result()
  }
  let buckets : Array[TableBucket] = []
  let batch = table_bucket_batch()
  let heap = reset_mld_table_heap(engine_working_data, facade)
  defer heap.finish()
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let maximal_level = (partition.get_number_of_levels().to_int() - 1).to_byte()
  for column, index in end_indices {
    let candidates = candidates_list[index]
    heap.seed(candidates, source=direction == REVERSE_DIRECTION)
    let query = Candidates(candidates[:])
    while !heap.keys.is_empty() {
      let mut count = 0
      while count < batch.length() && !heap.keys.is_empty() {
        let slot = pop_mld_table_heap(heap, probe)
        let node = heap.slots.node_at(slot)
        let weight = heap.slots.weight_at(slot).value()
        let data = heap.slots.data_at(slot)
        batch[count] = {
          node,
          column,
          weight,
          duration: data.duration.value(),
          distance: data.distance.value(),
          approach: data.approach.value(),
        }
        count += 1
        relax_many_to_many_mld(
          facade,
          probe,
          heap,
          node,
          weight,
          data,
          query,
          maximal_level,
          direction=!direction,
          emit_boundary~,
        )
      }
      append_table_bucket_batch(buckets, batch, count)
    }
  }
  probe.buckets(buckets)
  layout.prepare(buckets)
  let start_count = start_indices.length()
  let end_count = end_indices.length()
  for row, index in start_indices {
    let candidates = candidates_list[index]
    heap.seed(candidates, source=direction == FORWARD_DIRECTION)
    let query = Candidates(candidates[:])
    while !heap.keys.is_empty() {
      let settled = pop_mld_table_heap(heap, probe)
      let node = heap.slots.node_at(settled)
      let weight = heap.slots.weight_at(settled).value()
      let data = heap.slots.data_at(settled)
      let approach = data.approach.value()
      let duration = data.duration.value()
      let distance = data.distance.value()
      let span = layout.lookup(buckets, node, row)
      for index in span.first..<span.last {
        probe.count(BucketScan)
        let bucket = buckets[index]
        if !layout.matches(bucket.node, node) {
          break
        }
        let path_weight = weight + bucket.weight
        if path_weight - (approach + bucket.approach) >= 0 {
          let column = bucket.column
          let location = if direction == FORWARD_DIRECTION {
            row * end_count + column
          } else {
            column * start_count + row
          }
          table.update_mld(
            location,
            path_weight,
            duration + bucket.duration,
            distance + bucket.distance,
          )
        }
      }
      relax_many_to_many_mld(
        facade,
        probe,
        heap,
        node,
        weight,
        data,
        query,
        @base.INVALID_LEVEL_ID,
        direction~,
        emit_boundary~,
      )
    }
  }
  table.result()
}

///|
/// Returns durations and optional distances in source-major order.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] many_to_many_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  source_indices : ArrayView[Int32],
  target_indices : ArrayView[Int32],
  calculate_distance : Bool,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  search_mld_table_with_layout(
    engine_working_data,
    facade,
    candidates_list,
    source_indices,
    target_indices,
    calculate_distance,
    (),
    MLDBucketIndex::{ slots: [], },
    use_index=true,
    emit_boundary=false,
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
  B : MLDBucketLayout,
] search_mld_table_with_layout(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  source_indices : ArrayView[Int32],
  target_indices : ArrayView[Int32],
  calculate_distance : Bool,
  probe : P,
  layout : B,
  use_index~ : Bool,
  emit_boundary~ : Bool = true,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  if source_indices.length() == 1 {
    one_to_many_search_mld(
      engine_working_data,
      facade,
      probe,
      use_index,
      candidates_list,
      source_indices[0],
      target_indices,
      calculate_distance,
      direction=FORWARD_DIRECTION,
      emit_boundary~,
    )
  } else if target_indices.length() == 1 {
    one_to_many_search_mld(
      engine_working_data,
      facade,
      probe,
      use_index,
      candidates_list,
      target_indices[0],
      source_indices,
      calculate_distance,
      direction=REVERSE_DIRECTION,
      emit_boundary~,
    )
  } else if target_indices.length() < source_indices.length() {
    bidirectional_many_to_many_search_mld(
      engine_working_data,
      facade,
      probe,
      layout,
      candidates_list,
      target_indices,
      source_indices,
      calculate_distance,
      direction=REVERSE_DIRECTION,
      emit_boundary~,
    )
  } else {
    bidirectional_many_to_many_search_mld(
      engine_working_data,
      facade,
      probe,
      layout,
      candidates_list,
      source_indices,
      target_indices,
      calculate_distance,
      direction=FORWARD_DIRECTION,
      emit_boundary~,
    )
  }
}
