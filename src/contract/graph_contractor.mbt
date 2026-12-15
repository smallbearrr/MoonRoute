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
fn make_contractor_heap() -> ContractorHeap {
  let storage : @ds.LinearHashStorage[@base.NodeID, Int32] = @ds.LinearHashStorage::new(
    HASH_MAP_CAPACITY,
    -1,
  )
  @ds.QueryHeap::new_with_index_storage({
    peek_index: node => storage.peek_index(node),
    set: (node, index) => storage.set(node, index),
    clear: () => storage.clear(),
  })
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
) -> Unit {
  let first = graph.begin_edges(node)
  let end = graph.end_edges(node)
  let slots = graph.slots
  for in_index in first..<end {
    let source = slots.targets[in_index]
    if source == node {
      continue
    }
    if simulation {
      stats.edges_deleted_count += 1
      stats.original_edges_deleted_count += slots.original_edges[in_index].reinterpret_as_int()
    }
    if (slots.flags[in_index] & BACKWARD_FLAG) == 0 {
      continue
    }

    let source_weight = slots.weights[in_index]
    heap.clear()
    let mut target_count = 0
    let mut max_weight = 0
    for out_index in first..<end {
      let target = slots.targets[out_index]
      if (slots.flags[out_index] & FORWARD_FLAG) == 0 ||
        target == node ||
        heap.was_inserted(target) {
        continue
      }
      heap.insert(target, @base.invalid_edge_weight, true)
      max_weight = max_weight.max(source_weight + slots.weights[out_index])
      target_count += 1
    }
    search(
      heap,
      graph,
      source,
      node_data.is_contractible,
      target_count.to_uint(),
      if simulation {
        SIMULATION_SEARCH_SPACE_SIZE
      } else {
        FULL_SEARCH_SPACE_SIZE
      },
      @base.to_alias(max_weight),
      node,
    )
    for out_index in first..<end {
      let target = slots.targets[out_index]
      if (slots.flags[out_index] & FORWARD_FLAG) == 0 || target == node {
        continue
      }
      let through = source_weight + slots.weights[out_index]
      if through < heap.get_key(target).value() {
        let original_edges = slots.original_edges[in_index] +
          slots.original_edges[out_index]
        if simulation {
          let multiplier = if target == source { 1 } else { 2 }
          stats.edges_added_count += multiplier
          stats.original_edges_added_count += multiplier *
            original_edges.to_int()
        } else {
          let data = ContractorEdgeData::new(
            @base.to_alias(through),
            @base.to_alias(
              slots.durations[in_index] + slots.durations[out_index],
            ),
            @base.to_alias(
              slots.distances[in_index] + slots.distances[out_index],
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
) -> Float {
  let stats = ContractionStats::new()
  contract_node(graph, node, heap, node_data, true, [], stats)
  evaluate_node_priority(stats, node_data.depths[node.reinterpret_as_int()])
}

///|
fn post_process(
  graph : ContractorGraph,
  node : @base.NodeID,
  node_data : ContractorNodeData,
) -> Unit {
  let depth = node_data.depths[node.to_int()] + 1
  for neighbour in get_neighbours(graph, node) {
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
  let priority = priorities[node.to_int()]
  for hop1 in get_neighbours(graph, node) {
    let first_priority = priorities[hop1.to_int()]
    if first_priority < priority || (first_priority == priority && hop1 < node) {
      return false
    }
    for index in graph.begin_edges(hop1)..<graph.end_edges(hop1) {
      let hop2 = graph.get_target(index.to_uint())
      if hop2 == node {
        continue
      }
      let second_priority = priorities[hop2.to_int()]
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
) -> Unit {
  contract_node(
    self.graph,
    node,
    self.heap,
    self.node_data,
    false,
    inserted,
    ContractionStats::new(),
  )
}

///|
fn Contraction::collect_shortcuts(
  self : Contraction,
  nodes : ArrayView[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Unit {
  for node in nodes {
    self.collect_node_shortcuts(node, inserted)
  }
}

///|
priv struct Contraction {
  graph : ContractorGraph
  node_data : ContractorNodeData
  remaining : Array[@base.NodeID]
  graph_index : Int32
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
  graph_index~ : Int32 = 0,
) -> Contraction {
  let count = graph.get_number_of_nodes()
  let node_data = ContractorNodeData::{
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
    graph_index,
    heap: make_contractor_heap(),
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
    let timer = @bench.monotonic_clock_start()
    graph.compact()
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

// Each graph copy applies the collected shortcuts in the same order.

///|
fn Contraction::apply_round(
  self : Contraction,
  independent : Array[@base.NodeID],
  inserted : Array[ContractorEdge],
  report_progress~ : Bool = true,
) -> Unit raise @base.Exception {
  let { graph, node_data, remaining, target_core, .. } = self
  for node in independent {
    node_data.is_core[node.to_int()] = false
  }
  remaining.retain(node => node_data.is_core[node.to_int()])
  if remaining.length() > target_core {
    for node in independent {
      post_process(graph, node, node_data)
    }
  }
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
        self.updated += 1
      } else {
        self.dropped += 1
      }
    } else {
      graph.insert_edge(edge)
      self.appended += 1
    }
  }
  self.contracted += independent.length().reinterpret_as_uint()
  if report_progress {
    self.progress.print_status(self.contracted)
  }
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
    for node in independent {
      for neighbour in get_neighbours(graph, node) {
        let index = neighbour.reinterpret_as_int()
        if node_data.is_core[index] && node_data.is_contractible[index] {
          if collect_only ||
            (
              workers > 1 &&
              self.remaining.length() >= MIN_PARALLEL_FILTER_NODES
            ) {
            neighbours.push(neighbour)
          } else {
            node_data.priorities[index] = simulate_priority(
              graph, neighbour, heap, node_data,
            )
          }
        }
      }
    }
  }
  neighbours
}

///|
fn Contraction::finish(self : Contraction, priority_time : Double) -> Unit {
  self.progress_log.flush()
  let renumber_timer = @bench.monotonic_clock_start()
  self.graph.compact()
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
  after_replay~ : (Int32) -> Unit = _ => (),
  on_worker_failure~ : () -> Unit = () => (),
) -> Unit raise @base.Exception {
  if workers <= 1 {
    return run_contractions_sequential(
      contractions, workers, edge_list_compaction_threshold,
    )
  }
  let count = contractions.fold(init=0, (largest, contraction) => {
    largest.max(contraction.remaining.length())
  })
  let process_count = @sys.spmd_worker_count(workers.min(count))
  if process_count > 1 {
    let capacity = (SPMD_HEADER_BYTES.to_int64() + count.to_int64() * 8L).max(
      SPMD_SHARED_BYTES.to_int64(),
    )
    if capacity <= @int.MAX_VALUE.to_int64() {
      let shared = Some(@sys.ForkJoinBuffer::new(1, capacity.to_int())) catch {
        _ => None
      }
      if shared is Some(shared) {
        defer (shared.close() catch { _ => () })
        let mut ran = false
        let succeeded = @sys.spmd_run(process_count, (worker, barrier) => {
          let context = SpmdContractionContext::{
            barrier,
            shared,
            capacity: capacity.to_int(),
            workers: process_count,
            contractions,
            failed: false,
          }
          if worker == 0 {
            ran = true
            run_contractions_inner(
              contractions,
              process_count,
              edge_list_compaction_threshold,
              Some(context),
            )
            if !context.failed {
              ignore(spmd_stop(context))
            }
          } else {
            spmd_contraction_worker_loop(worker, context, after_replay)
          }
        }) catch {
          @base.Exception(_) as error => raise error
          error => raise @base.exception("SPMD contraction failed: \{error}")
        }
        if !succeeded {
          on_worker_failure()
        }
        if ran {
          return
        }
      }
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
        continue
      }
      contraction.apply_round(independent, inserted)
      if contraction.remaining.length() > contraction.target_core {
        let nodes = contraction.update_neighbours(independent, workers)
        if !nodes.is_empty() {
          updates.push({ contraction, nodes, })
        }
        next.push(contraction)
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
  spmd_context : SpmdContractionContext?,
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("initializing node priorities...").flush()
  let priority_timer = @bench.monotonic_clock_start()
  for contraction in contractions {
    update_round_priorities(
      { contraction, nodes: contraction.remaining, },
      spmd_context,
    )
  }
  let priority_time = @bench.monotonic_clock_end(priority_timer) / 1000.0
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
      let compacted = contraction.graph.slot_count.to_uint64() >=
        edge_list_compaction_threshold
      contraction.compact_if_needed(edge_list_compaction_threshold)
      if spmd_context is Some(context) && !context.failed && compacted {
        context.failed = !spmd_publish_compact(context, contraction.graph_index)
      }
      let (independent, inserted) = match spmd_context {
        Some(context) if !context.failed =>
          spmd_collect_round(context, contraction)
        _ => contract_round_serial(contraction)
      }
      if independent.is_empty() {
        continue
      }
      if spmd_context is Some(context) && !context.failed {
        spmd_apply_round(context, contraction, independent, inserted)
      } else {
        contraction.apply_round(independent, inserted)
      }
      if contraction.remaining.length() > contraction.target_core {
        let use_workers = match spmd_context {
          Some(context) => !context.failed
          None => false
        }
        let nodes = contraction.update_neighbours(
          independent,
          workers,
          collect_only=use_workers,
        )
        update_round_priorities({ contraction, nodes, }, spmd_context)
        next.push(contraction)
      }
    }
    active.clear()
    active.append(next)
  }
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
