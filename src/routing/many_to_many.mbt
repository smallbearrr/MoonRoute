// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/many_to_many.hpp, src/engine/routing_algorithms/many_to_many_ch.cpp, src/engine/routing_algorithms/many_to_many_mld.cpp

///|
priv struct TableBuckets {
  nodes : Array[Int32]
  columns : Array[Int32]
  weights : Array[Int32]
  durations : Array[Int32]
  distances : Array[Float]
  approaches : Array[Int32]
}

///|
fn TableBuckets::new() -> TableBuckets {
  {
    nodes: [],
    columns: [],
    weights: [],
    durations: [],
    distances: [],
    approaches: [],
  }
}

///|
fn TableBuckets::push(
  self : TableBuckets,
  node : @base.NodeID,
  column : Int32,
  weight : Int32,
  duration : Int32,
  distance : Float,
  approach : Int32,
) -> Unit {
  self.nodes.push(node.reinterpret_as_int())
  self.columns.push(column)
  self.weights.push(weight)
  self.durations.push(duration)
  self.distances.push(distance)
  self.approaches.push(approach)
}

///|
priv struct IndexedTableBuckets {
  offsets : FixedArray[Int32]
  columns : FixedArray[Int32]
  weights : FixedArray[Int32]
  durations : FixedArray[Int32]
  distances : FixedArray[Float]
  approaches : FixedArray[Int32]
}

///|
fn TableBuckets::index(
  self : TableBuckets,
  node_count : Int32,
  preserve_duplicate_order~ : Bool = false,
) -> IndexedTableBuckets {
  let count = self.nodes.length()
  let offsets = FixedArray::make(node_count + 1, 0)
  for node in self.nodes {
    offsets[node + 1] += 1
  }
  for node in 0..<node_count {
    offsets[node + 1] += offsets[node]
  }
  // Use the ends as scatter cursors. The backward pass preserves the
  // ascending column order in which searches appended their buckets.
  let order = FixedArray::make(count, -1)
  let mut has_duplicate_keys = false
  for source in count>..0 {
    let node = self.nodes[source]
    let target = offsets[node + 1] - 1
    if preserve_duplicate_order && !has_duplicate_keys && target + 1 < count {
      let next = order[target + 1]
      has_duplicate_keys = next >= 0 &&
        self.nodes[next] == node &&
        self.columns[next] == self.columns[source]
    }
    offsets[node + 1] = target
    order[target] = source
  }
  if has_duplicate_keys {
    // Repeated seeds can settle the same node more than once in a column.
    // Preserve the prior ordering of equal keys, which can decide CH distances.
    for index in 0..<count {
      order[index] = index
    }
    order.sort_by((left, right) => {
      let by_node = self.nodes[left].compare(self.nodes[right])
      if by_node == 0 {
        self.columns[left].compare(self.columns[right])
      } else {
        by_node
      }
    })
  }
  let indexed : IndexedTableBuckets = {
    offsets,
    columns: FixedArray::make(count, 0),
    weights: FixedArray::make(count, 0),
    durations: FixedArray::make(count, 0),
    distances: FixedArray::make(count, 0.0F),
    approaches: FixedArray::make(count, 0),
  }
  for target, source in order {
    indexed.columns[target] = self.columns[source]
    indexed.weights[target] = self.weights[source]
    indexed.durations[target] = self.durations[source]
    indexed.distances[target] = self.distances[source]
    indexed.approaches[target] = self.approaches[source]
  }
  for node in 0..<node_count {
    offsets[node] = offsets[node + 1]
  }
  offsets[node_count] = count
  indexed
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
fn relax_many_to_many_ch(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  settled : @ds.HeapNode[
    @base.NodeID,
    @base.EdgeWeight,
    @engine_types.ManyToManyHeapData,
  ],
  heap : @engine_types.ManyToManyQueryHeap,
  direction~ : Bool,
) -> Unit {
  if stall_at_node(facade, settled, heap, direction~) {
    return
  }
  for it = facade.get_adjacent_edge_range(settled.node).begin()
      !it.is_end()
      it = it.next() {
    let edge = it.current().reinterpret_as_uint()
    let data = facade.get_edge_data(edge)
    if !is_ch_edge_in_direction(data, direction) {
      continue
    }
    @base.assertion(data.weight.value() > 0, "Invalid edge weight")
    let to = @engine_datafacade.AlgorithmDataFacade::get_target(facade, edge)
    let weight = settled.weight + data.weight
    let duration = settled.data.duration + @base.to_alias(data.duration)
    let distance = settled.data.distance + data.distance
    let next = @engine_types.ManyToManyHeapData::new(
      settled.node,
      duration,
      distance,
      settled.data.approach,
    )
    match heap.get_heap_node_if_was_inserted(to) {
      None => heap.insert(to, weight, next)
      Some(entry) if weight < entry.weight ||
        (weight == entry.weight && duration < entry.data.duration) => {
        entry.weight = weight
        entry.data = next
        heap.decrease_key_heap_node(entry)
      }
      Some(_) => ()
    }
  }
}

///|
fn update_many_to_many_ch(
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
  table : ManyToManyTable,
  index : Int32,
  settled : @ds.HeapNode[
    @base.NodeID,
    @base.EdgeWeight,
    @engine_types.ManyToManyHeapData,
  ],
  buckets : IndexedTableBuckets,
  bucket : Int32,
) -> Unit {
  let weight = settled.weight.value() + buckets.weights[bucket]
  let duration = settled.data.duration.value() + buckets.durations[bucket]
  let distance = settled.data.distance.value() + buckets.distances[bucket]
  let approach = settled.data.approach.value() + buckets.approaches[bucket]
  // The graph portion determines whether the endpoints require a loop.
  if weight - approach < 0 {
    let (loop_weight, _) = get_loop_metric(facade, settled.node)
    if loop_weight != @base.invalid_edge_weight {
      let total_weight = weight + loop_weight.value()
      if total_weight - approach >= 0 {
        let (loop_duration, loop_distance) = get_loop_metric_duration(
          facade,
          settled.node,
        )
        if total_weight < table.weights[index] {
          table.weights[index] = total_weight
        }
        let total_duration = duration + loop_duration.value()
        if total_duration < table.durations[index] {
          table.durations[index] = total_duration
        }
        let total_distance = distance + loop_distance.value()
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
pub fn many_to_many_search_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : &@engine_datafacade.CHAlgorithmDataFacade,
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
  let buckets = TableBuckets::new()
  for column, target_index in target_indices {
    engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
      node_count,
    )
    let heap = engine_working_data.many_to_many_heap.unwrap()
    insert_target_in_heap(heap, candidates_list[target_index])
    while !heap.empty() {
      let settled = heap.delete_min_get_heap_node()
      buckets.push(
        settled.node,
        column,
        settled.weight.value(),
        settled.data.duration.value(),
        settled.data.distance.value(),
        settled.data.approach.value(),
      )
      relax_many_to_many_ch(facade, settled, heap, direction=REVERSE_DIRECTION)
    }
  }
  let buckets = buckets.index(node_count, preserve_duplicate_order=true)
  for row, source_index in source_indices {
    engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
      node_count,
    )
    let heap = engine_working_data.many_to_many_heap.unwrap()
    insert_source_in_heap(heap, candidates_list[source_index])
    while !heap.empty() {
      let settled = heap.delete_min_get_heap_node()
      let node = settled.node.reinterpret_as_int()
      for bucket in buckets.offsets[node]..<buckets.offsets[node + 1] {
        update_many_to_many_ch(
          facade,
          table,
          row * width + buckets.columns[bucket],
          settled,
          buckets,
          bucket,
        )
      }
      relax_many_to_many_ch(facade, settled, heap, direction=FORWARD_DIRECTION)
    }
  }
  table.result()
}

///|
fn update_mld_table_heap(
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : @base.NodeID,
  weight : Int32,
  parent : @base.NodeID,
  from_clique_arc : Bool,
  duration : Int32,
  distance : Float,
  approach : @base.EdgeWeight,
) -> Unit {
  let index = heap.index_if_was_inserted(node)
  if index != @ds.INVALID_HANDLE {
    let current_weight = heap.weight_at(index).value()
    let current = heap.data_at(index)
    let current_duration = current.duration.value()
    let current_distance = current.distance.value()
    guard weight < current_weight ||
      (
        weight == current_weight &&
        (
          duration < current_duration ||
          (
            duration == current_duration &&
            (
              distance.compare(current_distance) < 0 ||
              (distance == current_distance && parent < current.parent)
            )
          )
        )
      ) else {
      return
    }
  }
  let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
    parent,
    from_clique_arc,
    @base.to_alias(duration),
    @base.to_alias(distance),
    approach,
  )
  let key = @base.to_alias(weight)
  if index == @ds.INVALID_HANDLE {
    heap.insert(node, key, data)
  } else {
    heap.set_data_at(index, data)
    heap.decrease_key_at(index, key)
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] relax_many_to_many_mld_border(
  facade : Facade,
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : @base.NodeID,
  weight : Int32,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
  level : @base.LevelID,
  direction~ : Bool,
) -> Unit {
  let border = @engine_datafacade.MLDAlgorithmDataFacade::get_border_edge_range(
    facade, level, node,
  )
  let end = border.end().value()
  let duration = data.duration.value()
  let distance = data.distance.value()
  for it = border.begin(); it.value() != end; it = it.next() {
    let edge = it.value().reinterpret_as_uint()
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
    let turn = @engine_datafacade.MLDAlgorithmDataFacade::get_edge_data(
        facade, edge,
      ).base.turn_id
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
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] relax_many_to_many_mld(
  facade : Facade,
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : @base.NodeID,
  weight : Int32,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
  query : MLDQuery,
  maximal_level : @base.LevelID,
  direction~ : Bool,
) -> Unit {
  @base.assertion(
    !@engine_datafacade.BaseDataFacade::exclude_node(facade, node),
    "Excluded search node",
  )
  let level = get_node_query_level(facade, node, query)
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
    let cell = cells.get_cell(metric, level, partition.get_cell(level, node))
    let (nodes, weights, durations, distances) = if direction ==
      FORWARD_DIRECTION {
      (
        cell.get_destination_nodes(),
        cell.get_out_weight(node),
        cell.get_out_duration(node),
        cell.get_out_distance(node),
      )
    } else {
      (
        cell.get_source_nodes(),
        cell.get_in_weight(node),
        cell.get_in_duration(node),
        cell.get_in_distance(node),
      )
    }
    @base.assertion(
      weights.length() == durations.length() &&
      weights.length() == distances.length(),
      "Mismatched shortcut metrics",
    )
    let invalid_weight = @base.invalid_edge_weight.value()
    let duration = data.duration.value()
    let distance = data.distance.value()
    for index in 0..<weights.length() {
      let to = nodes[index]
      let shortcut_weight = weights[index].value()
      if shortcut_weight != invalid_weight && node != to {
        update_mld_table_heap(
          heap,
          to,
          weight + shortcut_weight,
          node,
          true,
          duration + durations[index].value(),
          distance + distances[index].value(),
          data.approach,
        )
      }
    }
  }
  relax_many_to_many_mld_border(
    facade,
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
) -> @engine_types.ManyToManyMLDQueryHeap {
  let nodes = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  )
  let border_nodes = @engine_datafacade.MLDAlgorithmDataFacade::get_max_border_node_id(
      facade,
    ) +
    1
  engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
    nodes.reinterpret_as_int(),
    border_nodes.reinterpret_as_int(),
  )
  engine_working_data.many_to_many_heap.unwrap()
}

///|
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
] one_to_many_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  start_index : Int32,
  end_indices : ArrayView[Int32],
  calculate_distance : Bool,
  direction~ : Bool,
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
  visit_mld_table_endpoints(
    candidates_list[start_index],
    source=direction == FORWARD_DIRECTION,
    (node, weight, duration, distance, approach) => {
      let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
        node, false, duration, distance, approach,
      )
      if targets.contains(node) {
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
  while !heap.empty() && !targets.is_empty() {
    let settled = heap.delete_min_index()
    let node = heap.node_at(settled)
    let weight = heap.weight_at(settled).value()
    let data = heap.data_at(settled)
    many_to_many_mld_finish_at_node(targets, table, node, weight, data)
    relax_many_to_many_mld(
      facade,
      heap,
      node,
      weight,
      data,
      query,
      @base.INVALID_LEVEL_ID,
      direction~,
    )
  }
  table.result()
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] bidirectional_many_to_many_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
  start_indices : ArrayView[Int32],
  end_indices : ArrayView[Int32],
  calculate_distance : Bool,
  direction~ : Bool,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  let table = ManyToManyTable::new(
    start_indices.length() * end_indices.length(),
    calculate_distance,
    @base.invalid_edge_distance,
  )
  let buckets = TableBuckets::new()
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let maximal_level = (partition.get_number_of_levels().to_int() - 1).to_byte()
  for column, index in end_indices {
    let candidates = candidates_list[index]
    let heap = reset_mld_table_heap(engine_working_data, facade)
    if direction == FORWARD_DIRECTION {
      insert_target_in_heap(heap, candidates)
    } else {
      insert_source_in_heap(heap, candidates)
    }
    let query = Candidates(candidates[:])
    while !heap.empty() {
      let settled = heap.delete_min_index()
      let node = heap.node_at(settled)
      let weight = heap.weight_at(settled).value()
      let data = heap.data_at(settled)
      buckets.push(
        node,
        column,
        weight,
        data.duration.value(),
        data.distance.value(),
        data.approach.value(),
      )
      relax_many_to_many_mld(
        facade,
        heap,
        node,
        weight,
        data,
        query,
        maximal_level,
        direction=!direction,
      )
    }
  }
  let node_count = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).reinterpret_as_int()
  let buckets = buckets.index(node_count)
  let start_count = start_indices.length()
  let end_count = end_indices.length()
  for row, index in start_indices {
    let candidates = candidates_list[index]
    let heap = reset_mld_table_heap(engine_working_data, facade)
    if direction == FORWARD_DIRECTION {
      insert_source_in_heap(heap, candidates)
    } else {
      insert_target_in_heap(heap, candidates)
    }
    let query = Candidates(candidates[:])
    while !heap.empty() {
      let settled = heap.delete_min_index()
      let node = heap.node_at(settled)
      let weight = heap.weight_at(settled).value()
      let data = heap.data_at(settled)
      let node_index = node.reinterpret_as_int()
      let approach = data.approach.value()
      let duration = data.duration.value()
      let distance = data.distance.value()
      for
        bucket in buckets.offsets[node_index]..<buckets.offsets[node_index + 1] {
        let path_weight = weight + buckets.weights[bucket]
        if path_weight - (approach + buckets.approaches[bucket]) >= 0 {
          let column = buckets.columns[bucket]
          let location = if direction == FORWARD_DIRECTION {
            row * end_count + column
          } else {
            column * start_count + row
          }
          table.update_mld(
            location,
            path_weight,
            duration + buckets.durations[bucket],
            distance + buckets.distances[bucket],
          )
        }
      }
      relax_many_to_many_mld(
        facade,
        heap,
        node,
        weight,
        data,
        query,
        @base.INVALID_LEVEL_ID,
        direction~,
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
  if source_indices.length() == 1 {
    one_to_many_search_mld(
      engine_working_data,
      facade,
      candidates_list,
      source_indices[0],
      target_indices,
      calculate_distance,
      direction=FORWARD_DIRECTION,
    )
  } else if target_indices.length() == 1 {
    one_to_many_search_mld(
      engine_working_data,
      facade,
      candidates_list,
      target_indices[0],
      source_indices,
      calculate_distance,
      direction=REVERSE_DIRECTION,
    )
  } else if target_indices.length() < source_indices.length() {
    bidirectional_many_to_many_search_mld(
      engine_working_data,
      facade,
      candidates_list,
      target_indices,
      source_indices,
      calculate_distance,
      direction=REVERSE_DIRECTION,
    )
  } else {
    bidirectional_many_to_many_search_mld(
      engine_working_data,
      facade,
      candidates_list,
      source_indices,
      target_indices,
      calculate_distance,
      direction=FORWARD_DIRECTION,
    )
  }
}
