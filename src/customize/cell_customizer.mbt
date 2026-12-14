// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_customizer.hpp

///|
struct HeapData {
  from_clique : Bool
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
}

///|
pub type Heap = @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, HeapData]

///|
pub type HeapPtr = Heap

///|
pub(open) trait CustomizerGraph {
  fn get_number_of_nodes(Self) -> Int32
  fn get_internal_edge_range(Self, @base.LevelID, @base.NodeID) -> ArrayView[
    @base.EdgeID,
  ]
  fn get_target(Self, @base.EdgeID) -> @base.NodeID
  fn get_edge_data(Self, @base.EdgeID) -> @model.EdgeData
}

///|
pub struct CellCustomizer {
  priv partition : @mld_data.MultiLevelPartition
}

///|
pub fn CellCustomizer::new(
  partition : @mld_data.MultiLevelPartition,
) -> CellCustomizer {
  { partition, }
}

///|
pub fn[Graph : CustomizerGraph] CellCustomizer::customize(
  self : CellCustomizer,
  graph : Graph,
  heap : Heap,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
) -> Unit {
  self.customize_rows(graph, heap, cells, allowed_nodes, metric, level, id, (
    cell,
    source,
    _,
  ) => {
    let weights = cell.get_out_weight(source)
    let durations = cell.get_out_duration(source)
    let distances = cell.get_out_distance(source)
    for index, destination in cell.get_destination_nodes() {
      let (weight, duration, distance) = cell_values(heap, destination)
      weights[index] = weight
      durations[index] = duration
      distances[index] = distance
    }
  })
}

///|
fn[Graph : CustomizerGraph] CellCustomizer::customize_rows(
  self : CellCustomizer,
  graph : Graph,
  heap : Heap,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  write_row : (@mld_data.Cell, @base.NodeID, Int32) -> Unit raise?,
) -> Unit raise? {
  let cell = cells.get_cell(metric, level, id)
  let destinations = cell.get_destination_nodes()
  for row, source in cell.get_source_nodes() {
    if !allowed_nodes[source.reinterpret_as_int()] {
      continue
    }
    let destinations_set : Map[@base.NodeID, Bool] = Map([])
    for destination in destinations {
      if allowed_nodes[destination.reinterpret_as_int()] {
        destinations_set[destination] = true
      }
    }
    heap.clear()
    heap.insert(source, @base.to_alias(0), {
      from_clique: false,
      duration: @base.to_alias(0),
      distance: @base.to_alias(0.0),
    })
    while !heap.empty() && !destinations_set.is_empty() {
      let node = heap.delete_min()
      let weight = heap.get_key(node)
      let data = heap.get_data(node)
      self.relax_node(
        graph,
        cells,
        allowed_nodes,
        metric,
        heap,
        level,
        node,
        weight,
        data.duration,
        data.distance,
      )
      destinations_set.remove(node)
    }
    write_row(cell, source, row)
  }
}

///|
fn cell_values(
  heap : Heap,
  destination : @base.NodeID,
) -> (@base.EdgeWeight, @base.EdgeDuration, @base.EdgeDistance) {
  if heap.was_inserted(destination) {
    let data = heap.get_data(destination)
    (heap.get_key(destination), data.duration, data.distance)
  } else {
    (
      @base.invalid_edge_weight, @base.maximal_edge_duration, @base.invalid_edge_distance,
    )
  }
}

///|
pub fn[Graph : CustomizerGraph] CellCustomizer::customize_all(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
) -> Unit {
  let heap : Heap = @ds.QueryHeap::new(graph.get_number_of_nodes())
  for level in 1..<self.partition.get_number_of_levels().to_int() {
    let level_id = level.to_byte()
    let number_of_cells = self.partition
      .get_number_of_cells(level_id)
      .reinterpret_as_int()
    self.customize_level(
      graph, heap, cells, allowed_nodes, metric, level_id, number_of_cells,
    )
  }
}

///|
fn[Graph : CustomizerGraph] CellCustomizer::customize_level(
  self : CellCustomizer,
  graph : Graph,
  heap : Heap,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  number_of_cells : Int32,
) -> Unit {
  for id in 0..<number_of_cells {
    self.customize(
      graph,
      heap,
      cells,
      allowed_nodes,
      metric,
      level,
      id.reinterpret_as_uint(),
    )
  }
}

///|
fn[Graph : CustomizerGraph] CellCustomizer::relax_node(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  heap : Heap,
  level : @base.LevelID,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> Unit {
  let first_level = level == 1U.to_byte()
  if !first_level {
    let node_data = heap.get_data(node)
    if !node_data.from_clique {
      let sublevel = level - 1U.to_byte()
      let subcell_id = self.partition.get_cell(sublevel, node)
      let subcell = cells.get_cell(metric, sublevel, subcell_id)
      let destinations = subcell.get_destination_nodes()
      let subcell_weights = subcell.get_out_weight(node)
      let subcell_durations = subcell.get_out_duration(node)
      let subcell_distances = subcell.get_out_distance(node)
      for index in 0..<subcell_weights.size() {
        let subcell_weight = subcell_weights[index]
        if subcell_weight != @base.invalid_edge_weight {
          let target = destinations[index]
          if !allowed_nodes[target.reinterpret_as_int()] {
            continue
          }
          let target_weight = weight + subcell_weight
          let target_duration = duration + subcell_durations[index]
          let target_distance = distance + subcell_distances[index]
          let target_data = {
            from_clique: true,
            duration: target_duration,
            distance: target_distance,
          }
          if !heap.was_inserted(target) {
            heap.insert(target, target_weight, target_data)
          } else if (target_weight, target_duration, target_distance) <
            (
              heap.get_key(target),
              heap.get_data(target).duration,
              heap.get_data(target).distance,
            ) {
            heap.decrease_key(target, target_weight)
            heap.set_data(target, target_data)
          }
        }
      }
    }
  }
  for edge in graph.get_internal_edge_range(level, node) {
    let target = graph.get_target(edge)
    if !allowed_nodes[target.reinterpret_as_int()] {
      continue
    }
    let edge_data = graph.get_edge_data(edge)
    if edge_data.forward &&
      (
        first_level ||
        self.partition.get_cell(level - 1U.to_byte(), node) !=
        self.partition.get_cell(level - 1U.to_byte(), target)
      ) {
      let target_weight = weight + edge_data.weight
      let target_duration = duration + edge_data.duration
      let target_distance = distance + edge_data.distance
      let target_data = {
        from_clique: false,
        duration: target_duration,
        distance: target_distance,
      }
      if !heap.was_inserted(target) {
        heap.insert(target, target_weight, target_data)
      } else if (target_weight, target_duration, target_distance) <
        (
          heap.get_key(target),
          heap.get_data(target).duration,
          heap.get_data(target).distance,
        ) {
        heap.decrease_key(target, target_weight)
        heap.set_data(target, target_data)
      }
    }
  }
}
