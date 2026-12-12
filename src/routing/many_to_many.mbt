// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/many_to_many.hpp, src/engine/routing_algorithms/many_to_many_ch.cpp, src/engine/routing_algorithms/many_to_many_mld.cpp

///|
priv struct NodeBucket {
  middle_node : @base.NodeID
  column_index : Int32
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  approach : @base.EdgeWeight
}

///|
fn NodeBucket::compare_position(self : NodeBucket, other : NodeBucket) -> Int32 {
  if self.middle_node == other.middle_node {
    self.column_index.compare(other.column_index)
  } else {
    self.middle_node.compare(other.middle_node)
  }
}

///|
fn buckets_at_node(
  buckets : Array[NodeBucket],
  node : @base.NodeID,
) -> ArrayView[NodeBucket] {
  let first = for low = 0, high = buckets.length(); low < high; {
    let mid = low + (high - low) / 2
    if buckets[mid].middle_node < node {
      continue mid + 1, high
    } else {
      continue low, mid
    }
  } nobreak {
    low
  }
  let mut end = first
  while end < buckets.length() && buckets[end].middle_node == node {
    end += 1
  }
  buckets[first:end]
}

///|
priv struct ManyToManyTable {
  weights : Array[@base.EdgeWeight]
  durations : Array[@base.EdgeDuration]
  distances : Array[@base.EdgeDistance]
}

///|
fn ManyToManyTable::new(
  size : Int32,
  calculate_distance : Bool,
  unreachable_distance : @base.EdgeDistance,
) -> ManyToManyTable {
  {
    weights: Array::make(size, @base.invalid_edge_weight),
    durations: Array::make(size, @base.maximal_edge_duration),
    distances: Array::make(
      if calculate_distance {
        size
      } else {
        0
      },
      unreachable_distance,
    ),
  }
}

///|
fn ManyToManyTable::update_mld(
  self : ManyToManyTable,
  index : Int32,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> Unit {
  let current_distance : @base.EdgeDistance = if self.distances.is_empty() {
    @base.to_alias(0.0)
  } else {
    self.distances[index]
  }
  if weight < self.weights[index] ||
    (
      weight == self.weights[index] &&
      (
        duration < self.durations[index] ||
        (duration == self.durations[index] && distance < current_distance)
      )
    ) {
    self.weights[index] = weight
    self.durations[index] = duration
    if !self.distances.is_empty() {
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
  bucket : NodeBucket,
) -> Unit {
  let weight = settled.weight + bucket.weight
  let duration = settled.data.duration + bucket.duration
  let distance = settled.data.distance + bucket.distance
  let approach = settled.data.approach + bucket.approach
  // The graph portion determines whether the endpoints require a loop.
  if (weight - approach).value() < 0 {
    let (loop_weight, _) = get_loop_metric(facade, settled.node)
    if loop_weight != @base.invalid_edge_weight {
      let total_weight = weight + loop_weight
      if (total_weight - approach).value() >= 0 {
        let (loop_duration, loop_distance) = get_loop_metric_duration(
          facade,
          settled.node,
        )
        if total_weight < table.weights[index] {
          table.weights[index] = total_weight
        }
        let total_duration = duration + loop_duration
        if total_duration < table.durations[index] {
          table.durations[index] = total_duration
        }
        let total_distance = distance + loop_distance
        if !table.distances.is_empty() &&
          total_distance < table.distances[index] {
          table.distances[index] = total_distance
        }
      }
    }
  } else if weight < table.weights[index] ||
    (weight == table.weights[index] && duration < table.durations[index]) {
    table.weights[index] = weight
    table.durations[index] = duration
    if !table.distances.is_empty() {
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
  let buckets : Array[NodeBucket] = []
  for column, target_index in target_indices {
    engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
      node_count,
    )
    let heap = engine_working_data.many_to_many_heap.unwrap()
    insert_target_in_heap(heap, candidates_list[target_index])
    while !heap.empty() {
      let settled = heap.delete_min_get_heap_node()
      buckets.push({
        middle_node: settled.node,
        column_index: column,
        weight: settled.weight,
        duration: settled.data.duration,
        distance: settled.data.distance,
        approach: settled.data.approach,
      })
      relax_many_to_many_ch(facade, settled, heap, direction=REVERSE_DIRECTION)
    }
  }
  buckets.sort_by(NodeBucket::compare_position)
  for row, source_index in source_indices {
    engine_working_data.initialize_or_clear_many_to_many_thread_local_storage(
      node_count,
    )
    let heap = engine_working_data.many_to_many_heap.unwrap()
    insert_source_in_heap(heap, candidates_list[source_index])
    while !heap.empty() {
      let settled = heap.delete_min_get_heap_node()
      for bucket in buckets_at_node(buckets, settled.node) {
        update_many_to_many_ch(
          facade,
          table,
          row * width + bucket.column_index,
          settled,
          bucket,
        )
      }
      relax_many_to_many_ch(facade, settled, heap, direction=FORWARD_DIRECTION)
    }
  }
  (table.durations, table.distances)
}

///|
type MLDTableHeapNode = @ds.HeapNode[
  @base.NodeID,
  @base.EdgeWeight,
  @engine_types.ManyToManyMultiLayerDijkstraHeapData,
]

///|
fn update_mld_table_heap(
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
) -> Unit {
  match heap.get_heap_node_if_was_inserted(node) {
    None => heap.insert(node, weight, data)
    Some(entry) if weight < entry.weight ||
      (
        weight == entry.weight &&
        (
          data.duration < entry.data.duration ||
          (
            data.duration == entry.data.duration &&
            (
              data.distance < entry.data.distance ||
              (
                data.distance == entry.data.distance &&
                data.parent < entry.data.parent
              )
            )
          )
        )
      ) => {
      entry.weight = weight
      entry.data = data
      heap.decrease_key_heap_node(entry)
    }
    Some(_) => ()
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] relax_many_to_many_mld_border(
  facade : Facade,
  heap : @engine_types.ManyToManyMLDQueryHeap,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
  level : @base.LevelID,
  direction~ : Bool,
) -> Unit {
  let border = @engine_datafacade.MLDAlgorithmDataFacade::get_border_edge_range(
    facade, level, node,
  )
  let end = border.end().value()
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
    )
    let node_duration = @engine_datafacade.MLDAlgorithmDataFacade::get_node_duration(
      facade, weighted_node,
    )
    let node_distance = @engine_datafacade.MLDAlgorithmDataFacade::get_node_distance(
      facade, weighted_node,
    )
    let turn_weight = node_weight +
      @base.to_alias(
        @engine_datafacade.BaseDataFacade::get_weight_penalty_for_edge_id(
          facade, turn,
        )
        .value()
        .to_int(),
      )
    let turn_duration = node_duration +
      @base.to_alias(
        @engine_datafacade.BaseDataFacade::get_duration_penalty_for_edge_id(
          facade, turn,
        )
        .value()
        .to_int(),
      )
    @base.assertion(
      (node_weight + turn_weight).value() > 0,
      "Invalid edge weight",
    )
    let next = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
      node,
      false,
      data.duration + turn_duration,
      data.distance + node_distance,
      data.approach,
    )
    update_mld_table_heap(heap, to, weight + turn_weight, next)
  }
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] relax_many_to_many_mld(
  facade : Facade,
  heap : @engine_types.ManyToManyMLDQueryHeap,
  settled : MLDTableHeapNode,
  query : MLDQuery,
  maximal_level : @base.LevelID,
  direction~ : Bool,
) -> Unit {
  let node = settled.node
  let weight = settled.weight
  let data = settled.data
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
    for index in 0..<weights.length() {
      let to = nodes[index]
      let shortcut_weight = weights[index]
      if shortcut_weight != @base.invalid_edge_weight && node != to {
        let next = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
          node,
          true,
          data.duration + durations[index],
          data.distance + distances[index],
          data.approach,
        )
        update_mld_table_heap(heap, to, weight + shortcut_weight, next)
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
  targets : Map[@base.NodeID, Array[NodeBucket]],
  table : ManyToManyTable,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  data : @engine_types.ManyToManyMultiLayerDijkstraHeapData,
) -> Unit {
  guard targets.get(node) is Some(buckets) else { return }
  let mut remaining = 0
  for bucket in buckets {
    let path_weight = weight + bucket.weight
    if (path_weight - (data.approach + bucket.approach)).value() >= 0 {
      table.update_mld(
        bucket.column_index,
        path_weight,
        data.duration + bucket.duration,
        data.distance + bucket.distance,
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
  let targets : Map[@base.NodeID, Array[NodeBucket]] = Map([])
  for column, index in end_indices {
    visit_mld_table_endpoints(
      candidates_list[index],
      source=direction == REVERSE_DIRECTION,
      (node, weight, duration, distance, approach) => {
        targets
        .get_or_init(node, () => [])
        .push({
          middle_node: node,
          column_index: column,
          weight,
          duration,
          distance,
          approach,
        })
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
        many_to_many_mld_finish_at_node(targets, table, node, weight, data)
        relax_many_to_many_mld_border(
          facade,
          heap,
          node,
          weight,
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
    let settled = heap.delete_min_get_heap_node()
    many_to_many_mld_finish_at_node(
      targets,
      table,
      settled.node,
      settled.weight,
      settled.data,
    )
    relax_many_to_many_mld(
      facade,
      heap,
      settled,
      query,
      @base.INVALID_LEVEL_ID,
      direction~,
    )
  }
  (table.durations, table.distances)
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
  let buckets : Array[NodeBucket] = []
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
      let settled = heap.delete_min_get_heap_node()
      buckets.push({
        middle_node: settled.node,
        column_index: column,
        weight: settled.weight,
        duration: settled.data.duration,
        distance: settled.data.distance,
        approach: settled.data.approach,
      })
      let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
        facade,
      )
      let maximal_level = (partition.get_number_of_levels().to_int() - 1).to_byte()
      relax_many_to_many_mld(
        facade,
        heap,
        settled,
        query,
        maximal_level,
        direction=!direction,
      )
    }
  }
  buckets.sort_by(NodeBucket::compare_position)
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
      let settled = heap.delete_min_get_heap_node()
      for bucket in buckets_at_node(buckets, settled.node) {
        let weight = settled.weight + bucket.weight
        let approach = settled.data.approach + bucket.approach
        if (weight - approach).value() >= 0 {
          let location = if direction == FORWARD_DIRECTION {
            row * end_indices.length() + bucket.column_index
          } else {
            bucket.column_index * start_indices.length() + row
          }
          table.update_mld(
            location,
            weight,
            settled.data.duration + bucket.duration,
            settled.data.distance + bucket.distance,
          )
        }
      }
      relax_many_to_many_mld(
        facade,
        heap,
        settled,
        query,
        @base.INVALID_LEVEL_ID,
        direction~,
      )
    }
  }
  (table.durations, table.distances)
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
