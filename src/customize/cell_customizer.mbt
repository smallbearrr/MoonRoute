// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_customizer.hpp

///|
#valtype
struct HeapData {
  from_clique : Bool
  duration : Int32
  distance : Float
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
#valtype
priv struct InternalEdges {
  start : Int32
  end : Int32
  ids : ArrayView[@base.EdgeID]
}

///|
fn InternalEdges::edge_id(self : InternalEdges, index : Int32) -> @base.EdgeID {
  if self.ids.is_empty() {
    index.reinterpret_as_uint()
  } else {
    self.ids[index]
  }
}

///|
priv trait CellGraph {
  fn number_of_nodes(Self) -> Int32
  fn internal_edges(Self, @base.LevelID, @base.NodeID) -> InternalEdges
  fn target(Self, @base.EdgeID) -> @base.NodeID
  fn edge_data(Self, @base.EdgeID) -> @model.EdgeData
}

///|
priv struct CustomizerGraphView[Graph] {
  graph : Graph
}

///|
impl[Graph : CustomizerGraph] CellGraph for CustomizerGraphView[Graph] with fn number_of_nodes(
  self,
) {
  self.graph.get_number_of_nodes()
}

///|
impl[Graph : CustomizerGraph] CellGraph for CustomizerGraphView[Graph] with fn internal_edges(
  self,
  level,
  node,
) {
  let ids = self.graph.get_internal_edge_range(level, node)
  { start: 0, end: ids.length(), ids, }
}

///|
impl[Graph : CustomizerGraph] CellGraph for CustomizerGraphView[Graph] with fn target(
  self,
  edge,
) {
  self.graph.get_target(edge)
}

///|
impl[Graph : CustomizerGraph] CellGraph for CustomizerGraphView[Graph] with fn edge_data(
  self,
  edge,
) {
  self.graph.get_edge_data(edge)
}

///|
priv trait CellHeapWeight: Compare {
  fn from_int(Int32) -> Self
  fn to_int(Self) -> Int32
}

///|
impl CellHeapWeight for Int32 with fn from_int(value) {
  value
}

///|
impl CellHeapWeight for Int32 with fn to_int(self) {
  self
}

///|
impl CellHeapWeight for @base.EdgeWeight with fn from_int(value) {
  @base.to_alias(value)
}

///|
impl CellHeapWeight for @base.EdgeWeight with fn to_int(self) {
  self.value()
}

///|
type CellHeap[Weight] = @ds.QueryHeap[@base.NodeID, Weight, HeapData]

///|
priv struct DestinationStamps {
  stamps : FixedArray[UInt32]
  mut stamp : UInt32
}

///|
fn DestinationStamps::new(size : Int32) -> DestinationStamps {
  { stamps: FixedArray::make(size, 0U), stamp: 0U, }
}

///|
fn DestinationStamps::start(
  self : DestinationStamps,
  destinations : ArrayView[@base.NodeID],
  allowed_nodes : ArrayView[Bool],
) -> Int32 {
  if self.stamp == 0xffffffffU {
    self.stamps.fill(0U)
    self.stamp = 0U
  }
  self.stamp += 1U
  let mut remaining = 0
  for destination in destinations {
    let index = destination.reinterpret_as_int()
    if allowed_nodes[index] && self.stamps[index] != self.stamp {
      self.stamps[index] = self.stamp
      remaining += 1
    }
  }
  remaining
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
  let node_cells = self.make_subcell_index(
    CustomizerGraphView::{ graph, },
    level,
  )
  self.customize_cell(
    CustomizerGraphView::{ graph, },
    heap,
    DestinationStamps::new(allowed_nodes.length()),
    cells,
    allowed_nodes,
    metric,
    level,
    id,
    node_cells[:],
  )
}

///|
fn[Graph : CellGraph] CellCustomizer::make_subcell_index(
  self : CellCustomizer,
  graph : Graph,
  level : @base.LevelID,
) -> Array[@base.CellID] {
  // Packed partition IDs are otherwise decoded once for every settled node and edge target.
  if level == 1U.to_byte() {
    []
  } else {
    let sublevel = level - 1U.to_byte()
    Array::makei(graph.number_of_nodes(), node => {
      self.partition.get_cell(sublevel, node.reinterpret_as_uint())
    })
  }
}

///|
fn[Graph : CellGraph, Weight : CellHeapWeight] CellCustomizer::customize_cell(
  self : CellCustomizer,
  graph : Graph,
  heap : CellHeap[Weight],
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
) -> Unit {
  self.customize_rows(
    graph,
    heap,
    destination_stamps,
    cells,
    allowed_nodes,
    metric,
    level,
    id,
    node_cells,
    (cell, source, _) => {
      let weights = cell.get_out_weight(source)
      let durations = cell.get_out_duration(source)
      let distances = cell.get_out_distance(source)
      for index, destination in cell.get_destination_nodes() {
        let (weight, duration, distance) = cell_values(heap, destination)
        weights[index] = weight
        durations[index] = duration
        distances[index] = distance
      }
    },
  )
}

///|
fn[Graph : CellGraph, Weight : CellHeapWeight] CellCustomizer::customize_rows(
  self : CellCustomizer,
  graph : Graph,
  heap : CellHeap[Weight],
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
  write_row : (@mld_data.Cell, @base.NodeID, Int32) -> Unit raise?,
) -> Unit raise? {
  let cell = cells.get_cell(metric, level, id)
  let destinations = cell.get_destination_nodes()
  // All source searches in this cell use the same destination set. A heap
  // slot is settled at most once per search, so each match reduces remaining.
  let destination_count = destination_stamps.start(destinations, allowed_nodes)
  let stamp = destination_stamps.stamp
  for row, source in cell.get_source_nodes() {
    if !allowed_nodes[source.reinterpret_as_int()] {
      continue
    }
    let mut remaining = destination_count
    heap.clear()
    heap.insert(source, Weight::from_int(0), {
      from_clique: false,
      duration: 0,
      distance: 0.0,
    })
    while !heap.empty() && remaining > 0 {
      let slot = heap.delete_min_index()
      let node = heap.node_at(slot)
      let weight = heap.weight_at(slot).to_int()
      let data = heap.data_at(slot)
      self.relax_node(
        graph, cells, allowed_nodes, metric, heap, level, node, weight, data, node_cells,
      )
      let index = node.reinterpret_as_int()
      if destination_stamps.stamps[index] == stamp {
        remaining -= 1
      }
    }
    write_row(cell, source, row)
  }
}

///|
fn[Weight : CellHeapWeight] cell_values(
  heap : CellHeap[Weight],
  destination : @base.NodeID,
) -> (@base.EdgeWeight, @base.EdgeDuration, @base.EdgeDistance) {
  let slot = heap.index_if_was_inserted(destination)
  if slot != @ds.INVALID_HANDLE {
    let data = heap.data_at(slot)
    (
      @base.to_alias(heap.weight_at(slot).to_int()),
      @base.to_alias(data.duration),
      @base.to_alias(data.distance),
    )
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
  self.customize_all_cells(
    CustomizerGraphView::{ graph, },
    cells,
    allowed_nodes,
    metric,
  )
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_all_cells(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
) -> Unit {
  let heap : CellHeap[Int32] = @ds.QueryHeap::new(graph.number_of_nodes())
  let destination_stamps = DestinationStamps::new(allowed_nodes.length())
  for level in 1..<self.partition.get_number_of_levels().to_int() {
    let level_id = level.to_byte()
    let number_of_cells = self.partition
      .get_number_of_cells(level_id)
      .reinterpret_as_int()
    let node_cells = self.make_subcell_index(graph, level_id)
    self.customize_level(
      graph,
      heap,
      destination_stamps,
      cells,
      allowed_nodes,
      metric,
      level_id,
      number_of_cells,
      node_cells[:],
    )
  }
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_level(
  self : CellCustomizer,
  graph : Graph,
  heap : CellHeap[Int32],
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  number_of_cells : Int32,
  node_cells : ArrayView[@base.CellID],
) -> Unit {
  for id in 0..<number_of_cells {
    self.customize_cell(
      graph,
      heap,
      destination_stamps,
      cells,
      allowed_nodes,
      metric,
      level,
      id.reinterpret_as_uint(),
      node_cells[:],
    )
  }
}

///|
fn[Graph : CellGraph, Weight : CellHeapWeight] CellCustomizer::relax_node(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  heap : CellHeap[Weight],
  level : @base.LevelID,
  node : @base.NodeID,
  weight : Int32,
  data : HeapData,
  node_cells : ArrayView[@base.CellID],
) -> Unit {
  let first_level = level == 1U.to_byte()
  let sublevel = level - 1U.to_byte()
  let subcell_id = if first_level {
    @base.INVALID_CELL_ID
  } else {
    node_cells[node.reinterpret_as_int()]
  }
  if !first_level && !data.from_clique {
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
        relax_target(
          heap,
          target,
          weight + subcell_weight.value(),
          data.duration + subcell_durations[index].value(),
          data.distance + subcell_distances[index].value(),
          from_clique=true,
        )
      }
    }
  }
  let edges = graph.internal_edges(level, node)
  for index in edges.start..<edges.end {
    let edge = edges.edge_id(index)
    let target = graph.target(edge)
    if !allowed_nodes[target.reinterpret_as_int()] {
      continue
    }
    let edge_data = graph.edge_data(edge)
    if edge_data.forward &&
      (first_level || subcell_id != node_cells[target.reinterpret_as_int()]) {
      relax_target(
        heap,
        target,
        weight + edge_data.weight.value(),
        data.duration + edge_data.duration.value(),
        data.distance + edge_data.distance.value(),
        from_clique=false,
      )
    }
  }
}

///|
fn[Weight : CellHeapWeight] relax_target(
  heap : CellHeap[Weight],
  target : @base.NodeID,
  weight : Int32,
  duration : Int32,
  distance : Float,
  from_clique~ : Bool,
) -> Unit {
  let slot = heap.index_if_was_inserted(target)
  if slot == @ds.INVALID_HANDLE {
    heap.insert(target, Weight::from_int(weight), {
      from_clique,
      duration,
      distance,
    })
    return
  }
  let previous_weight = heap.weight_at(slot).to_int()
  if weight > previous_weight {
    return
  }
  if weight == previous_weight {
    let previous = heap.data_at(slot)
    // Use Compare for the last field, as in the lexicographic comparison.
    if duration > previous.duration ||
      (
        duration == previous.duration &&
        distance.compare(previous.distance) >= 0
      ) {
      return
    }
  }
  heap.decrease_key_at(slot, Weight::from_int(weight))
  heap.set_data_at(slot, { from_clique, duration, distance, })
}
