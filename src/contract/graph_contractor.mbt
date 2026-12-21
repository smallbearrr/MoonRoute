// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/graph_contractor.hpp, src/contractor/graph_contractor.cpp

///|
pub const EDGE_LIST_LIMIT : UInt64 = 4294967295

///|
pub const EDGE_LIST_COMPACTION_SLACK : UInt64 = 300000000

///|
pub const DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD : UInt64 = EDGE_LIST_LIMIT -
  EDGE_LIST_COMPACTION_SLACK

///|
pub type GraphAndFilter = (@ch_data.QueryGraph, Array[Array[Bool]])

///|
priv struct ContractorNodeData {
  targets : WitnessTargets
  is_core : Array[Bool]
  is_contractible : Array[Bool]
  priorities : Array[Float]
  depths : Array[Int32]
}

///|
priv struct ContractionStats {
  mut edges_deleted_count : Int32
  mut edges_added_count : Int32
  mut original_edges_deleted_count : Int32
  mut original_edges_added_count : Int32
}

///|
fn ContractionStats::new() -> ContractionStats {
  {
    edges_deleted_count: 0,
    edges_added_count: 0,
    original_edges_deleted_count: 0,
    original_edges_added_count: 0,
  }
}

///|
fn get_neighbours(
  graph : ContractorGraph,
  node : @base.NodeID,
) -> Array[@base.NodeID] {
  let neighbours : Array[@base.NodeID] = []
  for edge in graph.begin_edges(node)..<graph.end_edges(node) {
    let neighbour = graph.get_target(edge.to_uint())
    if neighbour != node {
      neighbours.push(neighbour)
    }
  }
  neighbours.sort()
  let unique : Array[@base.NodeID] = []
  for neighbour in neighbours {
    if unique.last() != Some(neighbour) {
      unique.push(neighbour)
    }
  }
  unique
}

///|
// Both consumers traverse the selected nodes in the same order. Index the
// pre-edit ranges by that position to avoid clearing a graph-sized table.
priv struct NeighbourCache {
  offsets : Array[Int32]
  nodes : Array[@base.NodeID]
  read_nodes : Array[Bool]
}

///|
fn NeighbourCache::new(
  node_count : Int32,
  track_reads~ : Bool = false,
) -> NeighbourCache {
  {
    offsets: [0],
    nodes: [],
    read_nodes: if track_reads {
      Array::make(node_count, false)
    } else {
      []
    },
  }
}

///|
fn NeighbourCache::view(
  self : NeighbourCache,
  position : Int32,
  timings : ContractTimings,
) -> ArrayView[@base.NodeID] {
  let start = self.offsets[position]
  let end = self.offsets[position + 1]
  if !self.read_nodes.is_empty() {
    let length = (end - start).to_int64()
    timings.add_work("cache_node_reads", 1L)
    timings.add_work("cache_edge_reads", length)
    if !self.read_nodes[position] {
      self.read_nodes[position] = true
      timings.add_work("cache_unique_node_reads", 1L)
      timings.add_work("cache_unique_edge_reads", length)
    }
  }
  self.nodes[start:end]
}

///|
fn NeighbourCache::prepare_node(
  self : NeighbourCache,
  neighbours : ArrayView[@base.NodeID],
) -> Unit {
  self.nodes.append(neighbours)
  self.offsets.push(self.nodes.length())
}

///|
fn evaluate_node_priority(stats : ContractionStats, depth : Int32) -> Float {
  if stats.edges_deleted_count == 0 || stats.original_edges_deleted_count == 0 {
    Float::from_int(depth)
  } else {
    let edge_ratio = Float::from_int(stats.edges_added_count) /
      Float::from_int(stats.edges_deleted_count)
    let original_ratio = Float::from_int(stats.original_edges_added_count) /
      Float::from_int(stats.original_edges_deleted_count)
    2.0F * edge_ratio + 4.0F * original_ratio + Float::from_int(depth)
  }
}

///|
fn contract_node(
  graph : ContractorGraph,
  node : @base.NodeID,
  heap : ContractorHeap,
  node_data : ContractorNodeData,
  simulation : Bool,
  inserted_edges : Array[ContractorEdge],
  stats : ContractionStats,
  relax_count : @ref.Ref[Int64]?,
) -> Unit {
  let first = graph.begin_edges(node)
  let end = graph.end_edges(node)
  // Every incoming arc probes the same outgoing targets, in edge order.
  // Read them once, including parallel edges with different through weights.
  let outgoing_edges : Array[(@base.NodeID, ContractorEdgeData)] = []
  for edge in first..<end {
    let id = edge.reinterpret_as_uint()
    let data = graph.get_edge_data(id)
    let target = graph.get_target(id)
    if data.forward && target != node {
      outgoing_edges.push((target, data))
    }
  }
  for in_index in first..<end {
    let incoming = graph.get_edge_data(in_index.reinterpret_as_uint())
    let source = graph.get_target(in_index.reinterpret_as_uint())
    if source == node {
      continue
    }
    if simulation {
      stats.edges_deleted_count += 1
      stats.original_edges_deleted_count += incoming.original_edges.reinterpret_as_int()
    }
    if !incoming.backward || outgoing_edges.is_empty() {
      continue
    }

    let source_weight = incoming.weight.value()
    heap.clear()
    let targets = node_data.targets
    targets.limits.clear()
    let mut max_weight = 0
    for (target, outgoing) in outgoing_edges {
      let through = source_weight + outgoing.weight.value()
      let slot = heap.index_if_was_inserted(target)
      if slot != @ds.INVALID_HANDLE {
        targets.limits[slot] = targets.limits[slot].min(through)
        continue
      }
      heap.insert(target, @base.invalid_edge_weight, true)
      targets.limits.push(through)
      max_weight = max_weight.max(through)
    }
    targets.remaining = targets.limits.length().reinterpret_as_uint()
    let node_limit = if simulation {
      SIMULATION_SEARCH_SPACE_SIZE
    } else {
      FULL_SEARCH_SPACE_SIZE
    }
    search_with_counter(
      heap,
      graph,
      source,
      node_data.is_contractible,
      targets,
      node_limit,
      @base.to_alias(max_weight),
      node,
      relax_count,
    )
    for (target, outgoing) in outgoing_edges {
      let through = source_weight + outgoing.weight.value()
      if through < heap.get_key(target).value() {
        let original_edges = incoming.original_edges + outgoing.original_edges
        if simulation {
          let multiplier = if target == source { 1 } else { 2 }
          stats.edges_added_count += multiplier
          stats.original_edges_added_count += multiplier *
            original_edges.to_int()
        } else {
          let data = ContractorEdgeData::new(
            @base.to_alias(through),
            @base.to_alias(
              incoming.duration.value() + outgoing.duration.value(),
            ),
            @base.to_alias(
              incoming.distance.value() + outgoing.distance.value(),
            ),
            original_edges,
            node,
            true,
            true,
            false,
          )
          inserted_edges.push({ source, target, data, })
          if target != source {
            inserted_edges.push({
              source: target,
              target: source,
              data: { ..data, forward: false, backward: true, },
            })
          }
        }
      }
    }
  }
}

///|
fn simulate_priority(
  graph : ContractorGraph,
  node : @base.NodeID,
  heap : ContractorHeap,
  node_data : ContractorNodeData,
  relax_count : @ref.Ref[Int64]?,
) -> Float {
  let stats = ContractionStats::new()
  contract_node(graph, node, heap, node_data, true, [], stats, relax_count)
  evaluate_node_priority(stats, node_data.depths[node.reinterpret_as_int()])
}

///|
fn post_process(
  graph : ContractorGraph,
  node : @base.NodeID,
  node_data : ContractorNodeData,
  neighbours : ArrayView[@base.NodeID],
) -> Unit {
  let depth = node_data.depths[node.to_int()] + 1
  for neighbour in neighbours {
    node_data.depths[neighbour.to_int()] = node_data.depths[neighbour.to_int()].max(
      depth,
    )
    graph.delete_edges_to(neighbour, node)
  }
}

///|
fn is_node_independent(
  graph : ContractorGraph,
  node : @base.NodeID,
  priorities : Array[Float],
) -> Bool {
  // Repeated edges cannot change a minimum. Reject direct competitors
  // before opening any second-hop range, without sorting or allocating.
  let priority = priorities[node.reinterpret_as_int()]
  let first = graph.begin_edges(node)
  let end = graph.end_edges(node)
  for edge in first..<end {
    let hop1 = graph.get_target(edge.reinterpret_as_uint())
    let first_priority = priorities[hop1.reinterpret_as_int()]
    if first_priority < priority || (first_priority == priority && hop1 < node) {
      return false
    }
  }
  for edge in first..<end {
    let hop1 = graph.get_target(edge.reinterpret_as_uint())
    if hop1 == node {
      continue
    }
    for second in graph.begin_edges(hop1)..<graph.end_edges(hop1) {
      let hop2 = graph.get_target(second.reinterpret_as_uint())
      if hop2 == node {
        continue
      }
      let second_priority = priorities[hop2.reinterpret_as_int()]
      if second_priority < priority ||
        (second_priority == priority && hop2 < node) {
        return false
      }
    }
  }
  true
}

///|
fn Contraction::collect_node_shortcuts(
  self : Contraction,
  node : @base.NodeID,
  inserted : Array[ContractorEdge],
  relax_count : @ref.Ref[Int64]?,
) -> Unit {
  contract_node(
    self.graph,
    node,
    self.heap,
    self.node_data,
    false,
    inserted,
    ContractionStats::new(),
    relax_count,
  )
}

///|
fn Contraction::collect_shortcuts(
  self : Contraction,
  nodes : ArrayView[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Unit {
  let counter = self.timings.arc_counter()
  for node in nodes {
    self.collect_node_shortcuts(node, inserted, counter)
  }
  if counter is Some(count) {
    self.timings.add_work("witness_arc_relaxations", count.val)
  }
}

///|
priv struct Contraction {
  timings : ContractTimings
  graph : ContractorGraph
  node_data : ContractorNodeData
  remaining : Array[@base.NodeID]
  mut priorities_to_update : Array[@base.NodeID]
  mut neighbour_cache : NeighbourCache?
  mut did_parallel_round : Bool
  heap : ContractorHeap
  target_core : Int32
  progress_log : @base.UnbufferedLog
  progress : @base.Percent
  mut contracted : UInt32
  mut appended : UInt64
  mut updated : UInt64
  mut dropped : UInt64
}

///|
fn Contraction::new(
  graph : ContractorGraph,
  is_core : Array[Bool],
  is_contractible : Array[Bool],
  core_factor : Double,
) -> Contraction {
  let count = graph.get_number_of_nodes()
  let node_data = ContractorNodeData::{
    targets: { limits: [], remaining: 0U, },
    is_core,
    is_contractible,
    priorities: Array::make(count, 0.0F),
    depths: Array::make(count, 0),
  }
  let remaining : Array[@base.NodeID] = []
  for node in 0..<count {
    if is_core[node] && is_contractible[node] {
      remaining.push(node.reinterpret_as_uint())
    } else {
      node_data.priorities[node] = 3.402823466e38F
    }
  }
  let target_core = ((1.0 - core_factor) * count.to_double()).to_int().max(0)
  let progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    progress_log.log,
    remaining.length().reinterpret_as_uint(),
    is_terminal=@sys.stdout_isatty,
  )
  {
    graph,
    node_data,
    remaining,
    priorities_to_update: remaining.copy(),
    neighbour_cache: None,
    timings: ContractTimings::new(),
    did_parallel_round: false,
    heap: @ds.QueryHeap::new(count),
    target_core,
    progress_log,
    progress,
    contracted: 0U,
    appended: 0UL,
    updated: 0UL,
    dropped: 0UL,
  }
}

///|
fn Contraction::prepare_neighbours(
  self : Contraction,
  independent : ArrayView[@base.NodeID],
) -> Unit {
  self.timings.begin()
  // The final round skips both deletion and neighbour priority updates.
  if self.remaining.length() - independent.length() <= self.target_core {
    self.neighbour_cache = None
    self.timings.mark("neighbour_cache")
    return
  }
  let cache = NeighbourCache::new(
    independent.length(),
    track_reads=self.timings.enabled,
  )
  // Selection already performed the complete one- and two-hop independence
  // check. Snapshot adjacency only for nodes that will be contracted, since
  // these ranges are reused by deletion and priority propagation.
  for node in independent {
    let neighbours = get_neighbours(self.graph, node)
    cache.prepare_node(neighbours[:])
  }
  self.neighbour_cache = Some(cache)
  self.timings.add_work("cache_nodes", independent.length().to_int64())
  self.timings.add_work("cache_edges", cache.nodes.length().to_int64())
  self.timings.mark("neighbour_cache")
}

///|
fn Contraction::report_plan(self : Contraction) -> Unit {
  let count = self.graph.get_number_of_nodes()
  let target_core = self.target_core
  let planned = (self.remaining.length() - target_core).max(0)
  let contract_percent = Float::from_int(planned) / Float::from_int(count)
  let core_percent = Float::from_int(target_core) / Float::from_int(count)
  @base.Log::new(LogInfo)
  .write(
    "will contract \{planned} (\{contract_percent.to_double() * 100.0}%) nodes...",
  )
  .flush()
  @base.Log::new(LogInfo)
  .write(
    "will leave \{target_core} core nodes (\{core_percent.to_double() * 100.0}%) nodes...",
  )
  .flush()
}

///|
fn Contraction::compact_if_needed(
  self : Contraction,
  edge_list_compaction_threshold : UInt64,
) -> Unit raise @base.Exception {
  let graph = self.graph
  let slots_before = graph.slot_count.to_uint64()
  if slots_before >= edge_list_compaction_threshold {
    self.timings.begin()
    let timer = @bench.monotonic_clock_start()
    graph.compact()
    self.timings.mark("rebuild")
    let slots = graph.slot_count.to_uint64()
    @base.Log::new(LogInfo)
    .write(
      "compacted edge list from \{slots_before} to \{slots} edges in \{(@bench.monotonic_clock_end(timer) / 1000.0)}ms",
    )
    .flush()
    if slots >= edge_list_compaction_threshold {
      raise @base.exception(
        "There are too many edges: \{slots} of them are live and cannot be compacted away, which leaves only \{EDGE_LIST_LIMIT - slots} of the \{EDGE_LIST_LIMIT} slots an edge index can address free. That is not enough headroom to keep contracting, so this graph has to be split into smaller parts",
      )
    }
  }
}

///|
fn Contraction::apply_round(
  self : Contraction,
  independent : Array[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Unit raise @base.Exception {
  let { graph, node_data, remaining, target_core, .. } = self
  self.timings.begin()
  self.timings.rounds += 1
  self.timings.add_work("independent_nodes", independent.length().to_int64())
  self.timings.add_work("witness_edges", inserted.length().to_int64())
  for node in independent {
    node_data.is_core[node.to_int()] = false
  }
  remaining.retain(node => node_data.is_core[node.to_int()])
  if remaining.length() > target_core {
    let cache = self.neighbour_cache.unwrap()
    for position, node in independent {
      post_process(graph, node, node_data, cache.view(position, self.timings))
    }
  }
  self.timings.mark("delete_depth")
  inserted.sort_by((left, right) => {
    if left.source != right.source {
      left.source.compare(right.source)
    } else {
      left.target.compare(right.target)
    }
  })
  for edge in inserted {
    let slots = graph.slots
    let forward = if edge.data.forward { FORWARD_FLAG } else { 0 }
    let backward = if edge.data.backward { BACKWARD_FLAG } else { 0 }
    let shortcut_flags = SHORTCUT_FLAG | forward | backward
    let mut found = -1
    for index in graph.begin_edges(edge.source)..<graph.end_edges(edge.source) {
      if slots.targets[index] == edge.target &&
        slots.flags[index] == shortcut_flags {
        found = index
        break
      }
    }
    if found >= 0 {
      if edge.data.weight.value() < slots.weights[found] {
        slots.store_data(found, edge.data)
        graph.mark_node_dirty(edge.source)
        self.updated += 1
      } else {
        self.dropped += 1
      }
    } else {
      graph.insert_edge(edge)
      self.appended += 1
    }
  }
  self.timings.mark("sort_insert")
  self.contracted += independent.length().reinterpret_as_uint()
  self.progress.print_status(self.contracted)
}

///|
fn Contraction::update_neighbours(
  self : Contraction,
  independent : Array[@base.NodeID],
  workers : Int32,
  collect_only~ : Bool = false,
) -> Array[@base.NodeID] {
  let neighbours = []
  if self.remaining.length() > self.target_core {
    let { graph, node_data, heap, .. } = self
    let counter = self.timings.arc_counter()
    let mut calculations = 0L
    let cache = self.neighbour_cache
    for position, node in independent {
      let node_neighbours = match cache {
        Some(cache) => cache.view(position, self.timings)
        None => get_neighbours(graph, node)[:]
      }
      for neighbour in node_neighbours {
        let index = neighbour.reinterpret_as_int()
        if node_data.is_core[index] && node_data.is_contractible[index] {
          if collect_only ||
            (
              workers > 1 &&
              self.remaining.length() >= MIN_PARALLEL_FILTER_NODES
            ) {
            neighbours.push(neighbour)
          } else {
            calculations += 1L
            node_data.priorities[index] = simulate_priority(
              graph, neighbour, heap, node_data, counter,
            )
          }
        }
      }
    }
    if counter is Some(count) {
      self.timings.add_work("priority_calculations", calculations)
      self.timings.add_work("priority_arc_relaxations", count.val)
    }
  }
  neighbours
}

///|
fn Contraction::finish(
  self : Contraction,
  priority_time : Double,
) -> Unit raise @base.Exception {
  self.progress_log.flush()
  self.timings.begin()
  let renumber_timer = @bench.monotonic_clock_start()
  self.graph.compact()
  self.timings.mark("rebuild")
  self.timings.report()
  let renumber_time = @bench.monotonic_clock_end(renumber_timer) / 1000.0
  @base.Log::new(LogInfo)
  .write("node priorities initialized in \{priority_time}ms")
  .flush()
  @base.Log::new(LogInfo)
  .write(
    "edges appended: \{self.appended}, shortcut duplicates: \{self.updated} updated in place, \{self.dropped} dropped",
  )
  .flush()
  @base.Log::new(LogInfo)
  .write("graph renumbered in \{renumber_time}ms")
  .flush()
}

///|
fn run_contractions(
  contractions : Array[Contraction],
  workers : Int32,
  edge_list_compaction_threshold : UInt64,
  after_worker_phase~ : (Int32) -> Unit raise = _ => (),
  on_worker_failure~ : (String) -> Unit = _ => (),
) -> Unit raise @base.Exception {
  if workers <= 1 {
    return run_contractions_sequential(
      contractions, workers, edge_list_compaction_threshold,
    )
  }
  // Independent filter contractions share one global fork budget. Running the
  // two read-only phases as batches avoids starting a full worker team for
  // every filter while keeping each graph's commit barrier in the parent.
  if contractions.length() > 1 {
    return run_contractions_batched(
      contractions, workers, edge_list_compaction_threshold,
    )
  }
  let count = contractions.fold(init=0, (largest, contraction) => {
    largest.max(contraction.remaining.length())
  })
  let process_count = @sys.spmd_worker_count(workers.min(count))
  if process_count > 1 {
    let capacity = (count.to_int64() * 4L + SPMD_HEADER_BYTES.to_int64()).max(
      SPMD_SHARED_BYTES.to_int64(),
    )
    let buffer_bytes = capacity +
      process_count.to_int64() * SPMD_WORKER_BYTES.to_int64()
    if buffer_bytes <= @int.MAX_VALUE.to_int64() {
      let shared = Some(@sys.ForkJoinBuffer::new(1, buffer_bytes.to_int())) catch {
        error => {
          @base.Log::new(LogWarning)
          .write(
            "SPMD shared buffer allocation failed: \{error}; using sequential contraction",
          )
          .flush()
          None
        }
      }
      if shared is Some(shared) {
        defer (shared.close() catch { _ => () })
        let mut enabled = true
        let mut shared_error : String? = None
        for contraction in contractions {
          if enabled {
            contraction.graph.enable_shared() catch {
              error => {
                enabled = false
                shared_error = Some(@base.what(error))
              }
            }
          }
        }
        if !enabled {
          @base.Log::new(LogWarning)
          .write(
            "SPMD graph sharing failed: \{shared_error.unwrap_or("unknown mapping error")}; using sequential contraction",
          )
          .flush()
          for contraction in contractions {
            ignore(contraction.graph.disable_shared() catch { _ => () })
          }
          return run_contractions_sequential(
            contractions, 1, edge_list_compaction_threshold,
          )
        }
        defer (for contraction in contractions {
          ignore(contraction.graph.disable_shared() catch { _ => () })
        })
        let context = SpmdContractionContext::{
          shared,
          capacity: capacity.to_int(),
          workers: process_count,
          failed: false,
          after_worker_phase,
          on_worker_failure,
        }
        run_contractions_inner(
          contractions, process_count, edge_list_compaction_threshold, context,
        )
        return
      }
    } else {
      @base.Log::new(LogWarning)
      .write(
        "SPMD shared buffer capacity \{buffer_bytes} exceeds the supported limit; using sequential contraction",
      )
      .flush()
    }
  }
  run_contractions_sequential(contractions, 1, edge_list_compaction_threshold)
}

///|
fn run_contractions_sequential(
  contractions : Array[Contraction],
  workers : Int32,
  edge_list_compaction_threshold : UInt64,
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("initializing node priorities...").flush()
  let priority_timer = @bench.monotonic_clock_start()
  update_priorities(
    contractions.map(contraction => {
      contraction,
      nodes: contraction.remaining,
    }),
    workers,
  )
  let priority_time = @bench.monotonic_clock_end(priority_timer) / 1000.0
  let active = []
  for contraction in contractions {
    contraction.report_plan()
    if contraction.remaining.length() > contraction.target_core {
      active.push(contraction)
    }
  }
  while !active.is_empty() {
    for contraction in active {
      contraction.compact_if_needed(edge_list_compaction_threshold)
    }
    let results = contract_rounds(active, workers)
    let updates = []
    let next = []
    for index, contraction in active {
      let (independent, inserted) = results[index]
      if independent.is_empty() {
        contraction.neighbour_cache = None
        continue
      }
      contraction.apply_round(independent, inserted)
      if contraction.did_parallel_round {
        contraction.graph.sync_shared()
        contraction.graph.disable_shared()
      }
      if contraction.remaining.length() > contraction.target_core {
        contraction.timings.begin()
        let nodes = contraction.update_neighbours(independent, workers)
        contraction.timings.mark("neighbours_priority")
        contraction.neighbour_cache = None
        if !nodes.is_empty() {
          updates.push({ contraction, nodes, })
        }
        next.push(contraction)
      } else {
        contraction.neighbour_cache = None
      }
    }
    update_priorities(updates, workers)
    active.clear()
    active.append(next)
  }
  for contraction in contractions {
    contraction.finish(priority_time)
  }
}

///|
// Multi-filter production path. The scheduler in parallel_contraction.mbt
// combines graph-local priority and witness jobs and publishes each graph only
// after the complete batch has finished.
fn run_contractions_batched(
  contractions : Array[Contraction],
  workers : Int32,
  edge_list_compaction_threshold : UInt64,
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("initializing node priorities...").flush()
  let priority_timer = @bench.monotonic_clock_start()
  update_priorities(
    contractions.map(contraction => {
      contraction,
      nodes: contraction.priorities_to_update,
    }),
    workers,
  )
  let priority_time = @bench.monotonic_clock_end(priority_timer) / 1000.0
  let active = []
  for contraction in contractions {
    contraction.report_plan()
    if contraction.remaining.length() > contraction.target_core {
      active.push(contraction)
    }
  }
  while !active.is_empty() {
    for contraction in active {
      contraction.compact_if_needed(edge_list_compaction_threshold)
    }
    let results = contract_rounds(active, workers) catch {
      // Worker failures and allocation failures are retried from the owner.
      // No graph is edited until every result for this round is available.
      _ => active.map(contract_round_serial)
    }
    let updates = []
    let next = []
    for index, contraction in active {
      let (independent, inserted) = results[index]
      if independent.is_empty() {
        contraction.neighbour_cache = None
        continue
      }
      contraction.apply_round(independent, inserted)
      if contraction.remaining.length() > contraction.target_core {
        contraction.timings.begin()
        let nodes = contraction.update_neighbours(
          independent,
          workers,
          collect_only=active.length() > 1,
        )
        contraction.timings.mark("neighbours_priority")
        contraction.neighbour_cache = None
        contraction.priorities_to_update = nodes
        if !nodes.is_empty() {
          updates.push({ contraction, nodes, })
        }
        next.push(contraction)
      } else {
        contraction.neighbour_cache = None
        contraction.priorities_to_update.clear()
      }
    }
    update_priorities(updates, workers)
    active.clear()
    active.append(next)
  }
  for contraction in contractions {
    contraction.finish(priority_time)
  }
}

///|
fn run_contractions_inner(
  contractions : Array[Contraction],
  workers : Int32,
  edge_list_compaction_threshold : UInt64,
  context : SpmdContractionContext,
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("initializing node priorities...").flush()
  let priority_timer = @bench.monotonic_clock_start()
  let active = []
  for contraction in contractions {
    contraction.report_plan()
    if contraction.remaining.length() > contraction.target_core {
      active.push(contraction)
    }
  }
  while !active.is_empty() {
    let next = []
    for contraction in active {
      contraction.compact_if_needed(edge_list_compaction_threshold)
      let (independent, inserted) = if context.failed {
        update_priorities_serial({
          contraction,
          nodes: contraction.priorities_to_update,
        })
        contraction.priorities_to_update.clear()
        contract_round_serial(contraction)
      } else {
        let (independent, inserted, succeeded) = spmd_contract_round(
          context, contraction,
        )
        if !succeeded {
          context.failed = true
        }
        (independent, inserted)
      }
      if independent.is_empty() {
        contraction.neighbour_cache = None
        continue
      }
      contraction.apply_round(independent, inserted)
      if contraction.did_parallel_round {
        contraction.graph.disable_shared()
      }
      if contraction.remaining.length() > contraction.target_core {
        contraction.timings.begin()
        let nodes = contraction.update_neighbours(
          independent,
          if context.failed {
            1
          } else {
            workers
          },
          collect_only=!context.failed,
        )
        contraction.timings.mark("neighbours_priority")
        contraction.neighbour_cache = None
        contraction.priorities_to_update = nodes
        next.push(contraction)
      } else {
        contraction.neighbour_cache = None
        contraction.priorities_to_update.clear()
      }
    }
    active.clear()
    active.append(next)
  }
  let priority_time = @bench.monotonic_clock_end(priority_timer) / 1000.0
  for contraction in contractions {
    contraction.finish(priority_time)
  }
}

///|
/// A worker budget of one runs all contraction phases in the calling process.
pub fn contract_graph(
  graph : ContractorGraph,
  node_is_uncontracted~ : Array[Bool] = [],
  node_is_contractible~ : Array[Bool] = [],
  core_factor~ : Double = 1.0,
  edge_list_compaction_threshold~ : UInt64 = DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
  workers~ : Int32 = 1,
) -> Array[Bool] raise @base.Exception {
  let count = graph.get_number_of_nodes()
  let is_core = if node_is_uncontracted.is_empty() {
    Array::make(count, true)
  } else {
    node_is_uncontracted.copy()
  }
  let is_contractible = if node_is_contractible.is_empty() {
    Array::make(count, true)
  } else {
    node_is_contractible
  }
  let contraction = Contraction::new(
    graph, is_core, is_contractible, core_factor,
  )
  run_contractions([contraction], workers, edge_list_compaction_threshold)
  contraction.node_data.is_core
}

///|
pub fn contract_full_graph(
  graph : ContractorGraph,
  workers~ : Int32 = 1,
) -> GraphAndFilter raise @base.Exception {
  let owned = graph.filter(_ => true)
  ignore(contract_graph(owned, workers~))
  let edges : Array[@ch_data.QueryEdge] = to_edges(owned)
  let filter = Array::make(edges.length(), true)
  (
    make_query_graph(graph.get_number_of_nodes().reinterpret_as_uint(), edges),
    [filter],
  )
}

///|
pub fn contract_excludable_graph(
  graph : ContractorGraph,
  filters : Array[Array[Bool]],
  workers~ : Int32 = 1,
) -> GraphAndFilter raise @base.Exception {
  let node_count = graph.get_number_of_nodes()
  if filters.length() == 1 && filters[0].all(value => value) {
    return contract_full_graph(graph, workers~)
  }
  let always_allowed = Array::make(node_count, true)
  for filter in filters {
    for node in 0..<node_count {
      always_allowed[node] = always_allowed[node] && filter[node]
    }
  }
  let shared = graph.filter(_ => true)
  let is_shared_core = contract_graph(
    shared,
    node_is_contractible=always_allowed,
    core_factor=(0.9F : Float).to_double(),
    workers~,
  )
  let converted : Array[@ch_data.QueryEdge] = to_edges(shared)
  converted.retain(edge => {
    !(is_shared_core[edge.source.reinterpret_as_int()] &&
    is_shared_core[edge.target.reinterpret_as_int()])
  })
  let container = ContractedEdgeContainer::new()
  container.insert(converted)
  for index, filter in filters {
    container.filter(filter, index)
  }
  let shared_core = shared.filter(node => {
    is_shared_core[node.reinterpret_as_int()]
  })
  contract_filtered_cores(
    shared_core, is_shared_core, filters, container, workers,
  )
  (
    make_query_graph(node_count.reinterpret_as_uint(), container.edges),
    container.make_edge_filters(),
  )
}

///|
fn make_query_graph(
  node_count : @base.NodeID,
  edges : Array[@ch_data.QueryEdge],
) -> @ch_data.QueryGraph {
  let inputs : Array[@ds.InputEdge[@ch_data.EdgeData]] = edges.map(edge => {
    source: edge.source,
    target: edge.target,
    data: edge.data,
  })
  @ch_data.QueryGraph::new(node_count, inputs[:])
}
