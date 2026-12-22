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
#valtype
priv struct CachedInternalEdge {
  edge : @base.EdgeID
  target : @base.NodeID
  weight : Int32
  duration : Int32
  distance : Float
  forward : Bool
}

///|
#valtype
priv struct CachedSubcellEdge {
  target : @base.NodeID
  weight : Int32
  duration : Int32
  distance : Float
}

///|
// The cache belongs to one cell and one filter. It is filled only for nodes
// reached by a source search, so a large graph does not create a per-cell copy.
priv struct CellAdjacencyCache {
  enabled : Bool
  filtered : Bool
  arcs : Map[@base.NodeID, Array[CachedInternalEdge]]
  subcell_rows : Map[@base.NodeID, Array[CachedSubcellEdge]]
}

///|
fn CellAdjacencyCache::new(
  enabled : Bool,
  filtered : Bool,
) -> CellAdjacencyCache {
  { enabled, filtered, arcs: Map([]), subcell_rows: Map([]), }
}

///|
fn[Graph : CellGraph] CellAdjacencyCache::get(
  self : CellAdjacencyCache,
  graph : Graph,
  level : @base.LevelID,
  node : @base.NodeID,
  allowed_nodes : ArrayView[Bool],
  subcell_id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
) -> Array[CachedInternalEdge] {
  match self.arcs.get(node) {
    Some(arcs) => arcs
    None => {
      let edges = graph.internal_edges(level, node)
      let arcs : Array[CachedInternalEdge] = []
      for index in edges.start..<edges.end {
        let edge = edges.edge_id(index)
        let target = graph.target(edge)
        if self.filtered &&
          (
            !allowed_nodes[target.reinterpret_as_int()] ||
            (
              node_cells.length() > 0 &&
              subcell_id == node_cells[target.reinterpret_as_int()]
            )
          ) {
          continue
        }
        let edge_data = graph.edge_data(edge)
        if self.filtered && !edge_data.forward {
          continue
        }
        arcs.push({
          edge,
          target,
          weight: edge_data.weight.value(),
          duration: edge_data.duration.value(),
          distance: edge_data.distance.value(),
          forward: edge_data.forward,
        })
      }
      self.arcs[node] = arcs
      arcs
    }
  }
}

///|
fn CellAdjacencyCache::get_subcell_row(
  self : CellAdjacencyCache,
  cells : @mld_data.CellStorage,
  metric : @mld_data.CellMetric,
  sublevel : @base.LevelID,
  subcell_id : @base.CellID,
  node : @base.NodeID,
  allowed_nodes : ArrayView[Bool],
) -> Array[CachedSubcellEdge] {
  match self.subcell_rows.get(node) {
    Some(row) => row
    None => {
      let subcell = cells.get_cell(metric, sublevel, subcell_id)
      let destinations = subcell.get_destination_nodes()
      let weights = subcell.get_out_weight(node)
      let durations = subcell.get_out_duration(node)
      let distances = subcell.get_out_distance(node)
      let row : Array[CachedSubcellEdge] = []
      for index in 0..<weights.size() {
        let target = destinations[index]
        let weight = weights[index].value()
        if self.filtered &&
          (
            weight == @base.invalid_edge_weight.value() ||
            !allowed_nodes[target.reinterpret_as_int()]
          ) {
          continue
        }
        row.push({
          target,
          weight,
          duration: durations[index].value(),
          distance: distances[index].value(),
        })
      }
      self.subcell_rows[node] = row
      row
    }
  }
}

///|
#derive(Eq)
pub(all) struct CellSearchStats {
  pub level : @base.LevelID
  pub cell_id : @base.CellID
  pub source_count : UInt32
  pub destination_count : UInt32
  pub visited_nodes : UInt64
  pub scanned_edges : UInt64
  pub relaxed_edges : UInt64
  pub repeated_internal_edges : UInt64
  pub searches : UInt32
  pub shared_search : Bool
  pub skipped_empty_destinations : Bool
  pub elapsed_microseconds : Int64
}

///|
#derive(Eq)
pub(all) struct CellSearchDiagnostics {
  pub level : @base.LevelID
  pub cell_id : @base.CellID
  pub visited_nodes : UInt64
  pub scanned_edges : UInt64
  pub shared_search_attempted : Bool
  pub shared_search_failed_scans : UInt64
  pub shared_scratch_nodes : UInt64
  pub shared_scratch_bytes : UInt64
  pub shared_path_copies : UInt64
  pub shared_path_copy_bytes : UInt64
}

///|
priv struct ReverseArc {
  predecessor : @base.NodeID
  weight : Int32
  duration : Int32
  distance : Float
}

///|
priv struct SearchStats {
  mut visited_nodes : UInt64
  mut scanned_edges : UInt64
  mut relaxed_edges : UInt64
  mut repeated_internal_edges : UInt64
  mut shared_search_failed_scans : UInt64
  mut shared_scratch_nodes : UInt64
  mut shared_scratch_bytes : UInt64
  mut shared_path_copies : UInt64
  mut shared_path_copy_bytes : UInt64
  first_source_by_edge : Map[@base.EdgeID, @base.NodeID]
}

///|
fn SearchStats::new() -> SearchStats {
  {
    visited_nodes: 0UL,
    scanned_edges: 0UL,
    relaxed_edges: 0UL,
    repeated_internal_edges: 0UL,
    shared_search_failed_scans: 0UL,
    shared_scratch_nodes: 0UL,
    shared_scratch_bytes: 0UL,
    shared_path_copies: 0UL,
    shared_path_copy_bytes: 0UL,
    first_source_by_edge: Map([]),
  }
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
  priv search_stats : Array[CellSearchStats]
  priv search_diagnostics : Array[CellSearchDiagnostics]
  mut collect_search_stats : Bool
  mut enable_shared_reverse_search : Bool
}

///|
pub fn CellCustomizer::new(
  partition : @mld_data.MultiLevelPartition,
) -> CellCustomizer {
  {
    partition,
    search_stats: [],
    search_diagnostics: [],
    collect_search_stats: false,
    enable_shared_reverse_search: false,
  }
}

///|
pub fn CellCustomizer::set_search_stats_enabled(
  self : CellCustomizer,
  enabled : Bool,
) -> Unit {
  self.collect_search_stats = enabled
}

///|
pub fn CellCustomizer::enable_search_stats(self : CellCustomizer) -> Unit {
  self.collect_search_stats = true
}

///|
pub fn CellCustomizer::set_shared_reverse_search_enabled(
  self : CellCustomizer,
  enabled : Bool,
) -> Unit {
  self.enable_shared_reverse_search = enabled
}

///|
pub fn CellCustomizer::enable_shared_reverse_search(
  self : CellCustomizer,
) -> Unit {
  self.enable_shared_reverse_search = true
}

///|
pub fn CellCustomizer::search_stats(
  self : CellCustomizer,
) -> Array[CellSearchStats] {
  Array::makei(self.search_stats.length(), index => self.search_stats[index])
}

///|
pub fn CellCustomizer::search_diagnostics(
  self : CellCustomizer,
) -> Array[CellSearchDiagnostics] {
  Array::makei(self.search_diagnostics.length(), index => {
    self.search_diagnostics[index]
  })
}

///|
pub fn CellCustomizer::clear_search_stats(self : CellCustomizer) -> Unit {
  self.search_stats.clear()
  self.search_diagnostics.clear()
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
fn[Graph : CellGraph, Q : SearchQueue] CellCustomizer::customize_cell(
  self : CellCustomizer,
  graph : Graph,
  heap : Q,
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
) -> Unit {
  let diagnostics_enabled = self.collect_search_stats
  let timer = if diagnostics_enabled {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let stats = if diagnostics_enabled { Some(SearchStats::new()) } else { None }
  let need_boundary_counts = diagnostics_enabled ||
    self.enable_shared_reverse_search
  let source_count = if need_boundary_counts {
    cell_source_count(cells, metric, level, id)
  } else {
    0U
  }
  let destination_count = if need_boundary_counts {
    cell_destination_count(cells, metric, level, id, allowed_nodes)
  } else {
    0U
  }
  let use_shared_reverse_search = self.enable_shared_reverse_search &&
    level == 1U.to_byte() &&
    destination_count > 0U &&
    source_count >= 3U &&
    destination_count == 1U &&
    source_count > destination_count + 1U
  let shared_reverse_search_applied = if use_shared_reverse_search {
    self.customize_cell_reverse_level_one(
      graph, heap, cells, allowed_nodes, metric, level, id, stats,
    )
  } else {
    false
  }
  if !use_shared_reverse_search || !shared_reverse_search_applied {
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
      stats~,
    )
  }
  if diagnostics_enabled {
    let stats = stats.unwrap()
    self.search_stats.push({
      level,
      cell_id: id,
      source_count,
      destination_count,
      visited_nodes: stats.visited_nodes,
      scanned_edges: stats.scanned_edges,
      relaxed_edges: stats.relaxed_edges,
      repeated_internal_edges: stats.repeated_internal_edges,
      searches: if shared_reverse_search_applied {
        destination_count
      } else {
        source_count
      },
      shared_search: shared_reverse_search_applied,
      skipped_empty_destinations: destination_count == 0U,
      elapsed_microseconds: @bench.monotonic_clock_end(timer.unwrap()).to_int64(),
    })
    self.search_diagnostics.push({
      level,
      cell_id: id,
      visited_nodes: stats.visited_nodes,
      scanned_edges: stats.scanned_edges,
      shared_search_attempted: use_shared_reverse_search,
      shared_search_failed_scans: stats.shared_search_failed_scans,
      shared_scratch_nodes: stats.shared_scratch_nodes,
      shared_scratch_bytes: stats.shared_scratch_bytes,
      shared_path_copies: stats.shared_path_copies,
      shared_path_copy_bytes: stats.shared_path_copy_bytes,
    })
  }
}

///|
fn cell_source_count(
  cells : @mld_data.CellStorage,
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
) -> UInt32 {
  cells.get_cell(metric, level, id).get_number_of_source_nodes()
}

///|
fn cell_destination_count(
  cells : @mld_data.CellStorage,
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  allowed_nodes : ArrayView[Bool],
) -> UInt32 {
  let destinations = cells.get_cell(metric, level, id).get_destination_nodes()
  let mut count = 0U
  for destination in destinations {
    if allowed_nodes[destination.reinterpret_as_int()] {
      count += 1U
    }
  }
  count
}

///|
fn[Q : SearchQueue] reverse_relax_target(
  heap : Q,
  paths : Map[@base.NodeID, Array[Float]],
  target : @base.NodeID,
  weight : Int32,
  duration : Int32,
  path : Array[Float],
) -> Unit {
  let mut distance = 0.0F
  for part in path {
    distance += part
  }
  let slot = heap.index_if_was_inserted(target)
  if slot == @ds.INVALID_HANDLE {
    heap.insert(target, weight, { from_clique: false, duration, distance, })
    paths[target] = path
    return
  }
  let previous_weight = heap.weight_at(slot)
  if weight > previous_weight {
    return
  }
  if weight == previous_weight {
    let previous = heap.data_at(slot)
    if duration > previous.duration ||
      (
        duration == previous.duration &&
        distance.compare(previous.distance) >= 0
      ) {
      return
    }
  }
  heap.improve(slot, weight, { from_clique: false, duration, distance, })
  paths[target] = path
}

///|
fn[Graph : CellGraph, Q : SearchQueue] CellCustomizer::customize_cell_reverse_level_one(
  self : CellCustomizer,
  graph : Graph,
  heap : Q,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  stats : SearchStats?,
) -> Bool {
  let cell = cells.get_cell(metric, level, id)
  let incoming : Map[@base.NodeID, Array[ReverseArc]] = Map([])
  let seen : Map[@base.NodeID, Bool] = Map([])
  let queue : Array[@base.NodeID] = []
  for source in cell.get_source_nodes() {
    if allowed_nodes[source.reinterpret_as_int()] && seen.get(source) is None {
      seen[source] = true
      queue.push(source)
      match stats {
        Some(stats) => {
          stats.shared_scratch_nodes += 1UL
          // Logical bytes account for the node key and visitation stamp.
          stats.shared_scratch_bytes += 8UL
        }
        None => ()
      }
    }
  }
  let mut queue_position = 0
  let mut probe_scanned_edges = 0UL
  while queue_position < queue.length() {
    let node = queue[queue_position]
    queue_position += 1
    let mut forward_edge_count = 0
    let edges = graph.internal_edges(level, node)
    for index in edges.start..<edges.end {
      let edge = edges.edge_id(index)
      probe_scanned_edges += 1UL
      match stats {
        Some(stats) => stats.scanned_edges += 1UL
        None => ()
      }
      let target = graph.target(edge)
      if !allowed_nodes[target.reinterpret_as_int()] {
        continue
      }
      let edge_data = graph.edge_data(edge)
      if !edge_data.forward {
        continue
      }
      forward_edge_count += 1
      if forward_edge_count > 1 {
        match stats {
          Some(stats) => stats.shared_search_failed_scans += probe_scanned_edges
          None => ()
        }
        return false
      }
      match incoming.get(target) {
        Some(arcs) => {
          arcs.push({
            predecessor: node,
            weight: edge_data.weight.value(),
            duration: edge_data.duration.value(),
            distance: edge_data.distance.value(),
          })
          match stats {
            Some(stats) => stats.shared_scratch_bytes += 16UL
            None => ()
          }
        }
        None => {
          incoming[target] = [
            {
              predecessor: node,
              weight: edge_data.weight.value(),
              duration: edge_data.duration.value(),
              distance: edge_data.distance.value(),
            },
          ]
          match stats {
            Some(stats) => stats.shared_scratch_bytes += 16UL
            None => ()
          }
        }
      }
      if seen.get(target) is None {
        seen[target] = true
        queue.push(target)
        match stats {
          Some(stats) => {
            stats.shared_scratch_nodes += 1UL
            stats.shared_scratch_bytes += 8UL
          }
          None => ()
        }
      }
    }
  }

  let mut allowed_source_count = 0
  let source_flags : Map[@base.NodeID, Bool] = Map([])
  for source in cell.get_source_nodes() {
    if allowed_nodes[source.reinterpret_as_int()] {
      allowed_source_count += 1
      source_flags[source] = true
      match stats {
        Some(stats) => stats.shared_scratch_bytes += 8UL
        None => ()
      }
      let weights = cell.get_out_weight(source)
      let durations = cell.get_out_duration(source)
      let distances = cell.get_out_distance(source)
      for index in 0..<weights.size() {
        weights[index] = @base.invalid_edge_weight
        durations[index] = @base.maximal_edge_duration
        distances[index] = @base.invalid_edge_distance
      }
    }
  }
  if allowed_source_count == 0 {
    return true
  }

  let source_stamps : Map[@base.NodeID, UInt32] = Map([])
  let mut source_stamp = 0U
  for destination_index, destination in cell.get_destination_nodes() {
    if !allowed_nodes[destination.reinterpret_as_int()] {
      continue
    }
    source_stamp += 1U
    let mut remaining = allowed_source_count
    let paths : Map[@base.NodeID, Array[Float]] = Map([])
    heap.clear()
    heap.insert(destination, 0, {
      from_clique: false,
      duration: 0,
      distance: 0.0,
    })
    paths[destination] = []
    while !heap.empty() && remaining > 0 {
      let slot = heap.delete_min_index()
      let node = heap.node_at(slot)
      let weight = heap.weight_at(slot)
      let data = heap.data_at(slot)
      let current_path = paths.get(node).unwrap_or([])
      match stats {
        Some(stats) => stats.visited_nodes += 1UL
        None => ()
      }
      if source_flags.get(node) is Some(_) &&
        source_stamps.get(node).unwrap_or(0U) != source_stamp {
        source_stamps[node] = source_stamp
        remaining -= 1
      }
      if remaining == 0 {
        continue
      }
      for arc in incoming.get(node).unwrap_or([]) {
        match stats {
          Some(stats) => {
            stats.scanned_edges += 1UL
            stats.relaxed_edges += 1UL
            stats.shared_path_copies += 1UL
          }
          None => ()
        }
        let next_path : Array[Float] = [arc.distance]
        for part in current_path {
          next_path.push(part)
        }
        match stats {
          Some(stats) => {
            stats.shared_path_copy_bytes += next_path.length().to_uint64() * 4UL
            stats.shared_scratch_bytes += next_path.length().to_uint64() * 4UL
          }
          None => ()
        }
        reverse_relax_target(
          heap,
          paths,
          arc.predecessor,
          weight + arc.weight,
          data.duration + arc.duration,
          next_path,
        )
      }
    }
    for source in cell.get_source_nodes() {
      if !allowed_nodes[source.reinterpret_as_int()] {
        continue
      }
      let weights = cell.get_out_weight(source)
      let durations = cell.get_out_duration(source)
      let distances = cell.get_out_distance(source)
      let slot = heap.index_if_was_inserted(source)
      if slot != @ds.INVALID_HANDLE {
        let data = heap.data_at(slot)
        weights[destination_index] = @base.to_alias(heap.weight_at(slot))
        durations[destination_index] = @base.to_alias(data.duration)
        distances[destination_index] = @base.to_alias(data.distance)
      }
    }
  }
  true
}

///|
fn[Graph : CellGraph, Q : SearchQueue] CellCustomizer::customize_rows(
  self : CellCustomizer,
  graph : Graph,
  heap : Q,
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
  write_row : (@mld_data.Cell, @base.NodeID, Int32) -> Unit raise?,
  stats~ : SearchStats? = None,
) -> Unit raise? {
  let cell = cells.get_cell(metric, level, id)
  let source_nodes = cell.get_source_nodes()
  let destinations = cell.get_destination_nodes()
  // All source searches in this cell use the same destination set. A heap
  // slot is settled at most once per search, so each match reduces remaining.
  let destination_count = destination_stamps.start(destinations, allowed_nodes)
  let stamp = destination_stamps.stamp
  if destination_count == 0 {
    for row, source in source_nodes {
      if allowed_nodes[source.reinterpret_as_int()] {
        heap.clear()
        write_row(cell, source, row)
      }
    }
    return
  }
  // A single source cannot reuse an adjacency list. Keep that case on the
  // direct path so it does not pay for a copied per-node scratch array.
  let mut allowed_source_count = 0
  for source in source_nodes {
    if allowed_nodes[source.reinterpret_as_int()] {
      allowed_source_count += 1
    }
  }
  let adjacency = CellAdjacencyCache::new(
    allowed_source_count > 1,
    allowed_source_count > 1 && stats is None,
  )
  for row, source in source_nodes {
    if !allowed_nodes[source.reinterpret_as_int()] {
      continue
    }
    let mut remaining = destination_count
    heap.clear()
    heap.insert(source, 0, { from_clique: false, duration: 0, distance: 0.0, })
    while !heap.empty() && remaining > 0 {
      let slot = heap.delete_min_index()
      let node = heap.node_at(slot)
      let weight = heap.weight_at(slot)
      let data = heap.data_at(slot)
      let index = node.reinterpret_as_int()
      let is_destination = destination_stamps.stamps[index] == stamp
      match stats {
        Some(stats) => stats.visited_nodes += 1UL
        None => ()
      }
      // Once the final destination is settled, no outgoing edge can affect
      // the matrix row. This keeps the settled-target exit exact while
      // avoiding the final adjacency scan.
      if is_destination && remaining == 1 {
        remaining -= 1
      } else {
        self.relax_node(
          graph,
          cells,
          allowed_nodes,
          metric,
          heap,
          level,
          node,
          weight,
          data,
          node_cells,
          source,
          adjacency,
          stats~,
        )
        if is_destination {
          remaining -= 1
        }
      }
    }
    write_row(cell, source, row)
  }
}

///|
fn[Q : SearchQueue] cell_values(
  heap : Q,
  destination : @base.NodeID,
) -> (@base.EdgeWeight, @base.EdgeDuration, @base.EdgeDistance) {
  let slot = heap.index_if_was_inserted(destination)
  if slot != @ds.INVALID_HANDLE {
    let data = heap.data_at(slot)
    (
      @base.to_alias(heap.weight_at(slot)),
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
  self.clear_search_stats()
  let heap = CellQueue::new(graph.number_of_nodes())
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
fn[Graph : CellGraph, Q : SearchQueue] CellCustomizer::customize_level(
  self : CellCustomizer,
  graph : Graph,
  heap : Q,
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
fn[Q : SearchQueue] relax_subcell_edge(
  heap : Q,
  allowed_nodes : ArrayView[Bool],
  target : @base.NodeID,
  base_weight : Int32,
  edge_weight : Int32,
  edge_duration : Int32,
  edge_distance : Float,
  stats~ : SearchStats? = None,
) -> Unit {
  if edge_weight == @base.invalid_edge_weight.value() ||
    !allowed_nodes[target.reinterpret_as_int()] {
    return
  }
  relax_target(
    heap,
    target,
    base_weight + edge_weight,
    edge_duration,
    edge_distance,
    from_clique=true,
  )
  match stats {
    Some(stats) => stats.relaxed_edges += 1UL
    None => ()
  }
}

///|
fn[Q : SearchQueue] relax_internal_edge(
  heap : Q,
  allowed_nodes : ArrayView[Bool],
  first_level : Bool,
  subcell_id : @base.CellID,
  node_cells : ArrayView[@base.CellID],
  edge : @base.EdgeID,
  target : @base.NodeID,
  edge_weight : Int32,
  edge_duration : Int32,
  edge_distance : Float,
  forward : Bool,
  source : @base.NodeID,
  stats~ : SearchStats? = None,
) -> Unit {
  match stats {
    Some(stats) => {
      stats.scanned_edges += 1UL
      match stats.first_source_by_edge.get(edge) {
        Some(first_source) =>
          if first_source != source {
            stats.repeated_internal_edges += 1UL
          }
        None => stats.first_source_by_edge[edge] = source
      }
    }
    None => ()
  }
  if !allowed_nodes[target.reinterpret_as_int()] {
    return
  }
  if forward &&
    (first_level || subcell_id != node_cells[target.reinterpret_as_int()]) {
    relax_target(
      heap,
      target,
      edge_weight,
      edge_duration,
      edge_distance,
      from_clique=false,
    )
    match stats {
      Some(stats) => stats.relaxed_edges += 1UL
      None => ()
    }
  }
}

///|
fn[Graph : CellGraph, Q : SearchQueue] CellCustomizer::relax_node(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  heap : Q,
  level : @base.LevelID,
  node : @base.NodeID,
  weight : Int32,
  data : HeapData,
  node_cells : ArrayView[@base.CellID],
  source : @base.NodeID,
  adjacency : CellAdjacencyCache,
  stats~ : SearchStats? = None,
) -> Unit {
  let first_level = level == 1U.to_byte()
  let sublevel = level - 1U.to_byte()
  let subcell_id = if first_level {
    @base.INVALID_CELL_ID
  } else {
    node_cells[node.reinterpret_as_int()]
  }
  if !first_level && !data.from_clique {
    if adjacency.enabled {
      for
        subcell_edge in adjacency.get_subcell_row(
          cells, metric, sublevel, subcell_id, node, allowed_nodes,
        ) {
        if adjacency.filtered {
          relax_target(
            heap,
            subcell_edge.target,
            weight + subcell_edge.weight,
            data.duration + subcell_edge.duration,
            data.distance + subcell_edge.distance,
            from_clique=true,
          )
          continue
        }
        relax_subcell_edge(
          heap,
          allowed_nodes,
          subcell_edge.target,
          weight,
          subcell_edge.weight,
          data.duration + subcell_edge.duration,
          data.distance + subcell_edge.distance,
          stats~,
        )
      }
    } else {
      let subcell = cells.get_cell(metric, sublevel, subcell_id)
      let destinations = subcell.get_destination_nodes()
      let weights = subcell.get_out_weight(node)
      let durations = subcell.get_out_duration(node)
      let distances = subcell.get_out_distance(node)
      for index in 0..<weights.size() {
        relax_subcell_edge(
          heap,
          allowed_nodes,
          destinations[index],
          weight,
          weights[index].value(),
          data.duration + durations[index].value(),
          data.distance + distances[index].value(),
          stats~,
        )
      }
    }
  }
  if adjacency.enabled {
    for
      edge_data in adjacency.get(
        graph, level, node, allowed_nodes, subcell_id, node_cells,
      ) {
      if adjacency.filtered {
        relax_target(
          heap,
          edge_data.target,
          weight + edge_data.weight,
          data.duration + edge_data.duration,
          data.distance + edge_data.distance,
          from_clique=false,
        )
        continue
      }
      relax_internal_edge(
        heap,
        allowed_nodes,
        first_level,
        subcell_id,
        node_cells,
        edge_data.edge,
        edge_data.target,
        weight + edge_data.weight,
        data.duration + edge_data.duration,
        data.distance + edge_data.distance,
        edge_data.forward,
        source,
        stats~,
      )
    }
  } else {
    let edges = graph.internal_edges(level, node)
    for index in edges.start..<edges.end {
      let edge = edges.edge_id(index)
      let edge_data = graph.edge_data(edge)
      relax_internal_edge(
        heap,
        allowed_nodes,
        first_level,
        subcell_id,
        node_cells,
        edge,
        graph.target(edge),
        weight + edge_data.weight.value(),
        data.duration + edge_data.duration.value(),
        data.distance + edge_data.distance.value(),
        edge_data.forward,
        source,
        stats~,
      )
    }
  }
}

///|
fn[Q : SearchQueue] relax_target(
  heap : Q,
  target : @base.NodeID,
  weight : Int32,
  duration : Int32,
  distance : Float,
  from_clique~ : Bool,
) -> Unit {
  let slot = heap.index_if_was_inserted(target)
  if slot == @ds.INVALID_HANDLE {
    heap.insert(target, weight, { from_clique, duration, distance, })
    return
  }
  let previous_weight = heap.weight_at(slot)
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
  heap.improve(slot, weight, { from_clique, duration, distance, })
}
