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
fn get_neighbours(
  graph : ContractorGraph,
  node : @base.NodeID,
) -> Array[@base.NodeID] {
  let neighbours : Array[@base.NodeID] = []
  let range = graph.get_adjacent_edge_range(node)
  for edge in range.first..<range.last {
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
  let adjacent = graph.get_adjacent_edge_range(node)
  for in_index in adjacent.first..<adjacent.last {
    let in_edge = in_index.to_uint()
    let source = graph.get_target(in_edge)
    if source == node {
      continue
    }
    let source_data = graph.get_edge_data(in_edge)
    if simulation {
      stats.edges_deleted_count += 1
      stats.original_edges_deleted_count += source_data.original_edges.to_int()
    }
    if !source_data.backward {
      continue
    }

    heap.clear()
    let mut target_count = 0
    let mut max_weight = @base.to_alias(0)
    for out_index in adjacent.first..<adjacent.last {
      let out_data = graph.get_edge_data(out_index.to_uint())
      let target = graph.get_target(out_index.to_uint())
      if !out_data.forward || target == node || heap.was_inserted(target) {
        continue
      }
      heap.insert(target, @base.invalid_edge_weight, true)
      max_weight = @base.to_alias(
        max_weight
        .value()
        .max(source_data.weight.value() + out_data.weight.value()),
      )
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
      max_weight,
      node,
    )
    for out_index in adjacent.first..<adjacent.last {
      let out_edge = out_index.to_uint()
      let target = graph.get_target(out_edge)
      let target_data = graph.get_edge_data(out_edge)
      if !target_data.forward || target == node {
        continue
      }
      let through = source_data.weight + target_data.weight
      if through < heap.get_key(target) {
        let original_edges = source_data.original_edges +
          target_data.original_edges
        if simulation {
          let multiplier = if target == source { 1 } else { 2 }
          stats.edges_added_count += multiplier
          stats.original_edges_added_count += multiplier *
            original_edges.to_int()
        } else {
          let data = ContractorEdgeData::new(
            through,
            source_data.duration + target_data.duration,
            source_data.distance + target_data.distance,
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
fn delete_downward_edges(
  graph : ContractorGraph,
  source : @base.NodeID,
  target : @base.NodeID,
) -> Unit {
  let slots = graph.edge_list
  let mut index = graph.begin_edges(source)
  while index < graph.end_edges(source) {
    if graph.get_target(index.reinterpret_as_uint()) == target {
      let last = graph.end_edges(source) - 1
      // Preserve the edge moved into the gap before the last slot is cleared.
      let moved = { ..slots[last], }
      graph.delete_edge(source, index)
      if index != last {
        slots[index] = moved
      }
    } else {
      index += 1
    }
  }
}

///|
fn insert_shortcut(
  graph : ContractorGraph,
  edge : ContractorEdge,
) -> Unit raise @base.Exception {
  let slots = graph.edge_list
  let first = graph.begin_edges(edge.source)
  let end = graph.end_edges(edge.source)
  // Relocation clears the old slots after moving their contents.
  let relocated = if (end == slots.length() || !graph.is_dummy(end)) &&
    (first == 0 || !graph.is_dummy(first - 1)) {
    Array::makei(end - first, offset => { ..slots[first + offset], })
  } else {
    []
  }
  ignore(graph.insert_edge(edge.source, edge.target, edge.data))
  let new_first = graph.begin_edges(edge.source)
  for offset, slot in relocated {
    slots[new_first + offset] = slot
  }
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
    delete_downward_edges(graph, neighbour, node)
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
    let adjacent = graph.get_adjacent_edge_range(hop1)
    for index in adjacent.first..<adjacent.last {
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
pub fn contract_graph(
  graph : ContractorGraph,
  node_is_uncontracted~ : Array[Bool] = [],
  node_is_contractible~ : Array[Bool] = [],
  core_factor~ : Double = 1.0,
  edge_list_compaction_threshold~ : UInt64 = DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
) -> Array[Bool] raise @base.Exception {
  let count = graph.get_number_of_nodes()
  let is_core = if node_is_uncontracted.length() == 0 {
    Array::make(count, true)
  } else {
    node_is_uncontracted.copy()
  }
  let is_contractible = if node_is_contractible.length() == 0 {
    Array::make(count, true)
  } else {
    node_is_contractible
  }
  let node_data = ContractorNodeData::{
    is_core,
    is_contractible,
    priorities: Array::make(count, 0.0F),
    depths: Array::make(count, 0),
  }
  let remaining : Array[@base.NodeID] = []
  let storage : @ds.LinearHashStorage[@base.NodeID, Int32] = @ds.LinearHashStorage::new(
    HASH_MAP_CAPACITY,
    -1,
  )
  let heap : ContractorHeap = @ds.QueryHeap::new_with_index_storage({
    peek_index: node => storage.peek_index(node),
    set: (node, index) => storage.set(node, index),
    clear: () => storage.clear(),
  })
  @base.Log::new(LogInfo).write("initializing node priorities...").flush()
  let priority_timer = @platform.Timer::start()
  for node in 0..<count {
    if node_data.is_core[node] && node_data.is_contractible[node] {
      remaining.push(node.to_uint())
      let stats = ContractionStats::{
        edges_deleted_count: 0,
        edges_added_count: 0,
        original_edges_deleted_count: 0,
        original_edges_added_count: 0,
      }
      contract_node(graph, node.to_uint(), heap, node_data, true, [], stats)
      node_data.priorities[node] = evaluate_node_priority(stats, 0)
    } else {
      node_data.priorities[node] = 3.402823466e38F
    }
  }
  let priority_time = priority_timer.stop().msec()
  let target_core = ((1.0 - core_factor) * count.to_double()).to_int().max(0)
  let planned = (remaining.length() - target_core).max(0)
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
  let progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    progress_log.log,
    remaining.length().reinterpret_as_uint(),
    is_terminal=@platform.is_stdout_atty,
  )
  let mut contracted = 0U
  let mut appended = 0UL
  let mut updated = 0UL
  let mut dropped = 0UL
  while remaining.length() > target_core {
    let slots_before = graph.get_edge_capacity().to_uint64()
    if slots_before >= edge_list_compaction_threshold {
      let timer = @platform.Timer::start()
      graph.renumber([])
      let slots = graph.get_edge_capacity().to_uint64()
      @base.Log::new(LogInfo)
      .write(
        "compacted edge list from \{slots_before} to \{slots} edges in \{timer.stop().msec()}ms",
      )
      .flush()
      if slots >= edge_list_compaction_threshold {
        raise @base.exception(
          "There are too many edges: \{slots} of them are live and cannot be compacted away, which leaves only \{EDGE_LIST_LIMIT - slots} of the \{EDGE_LIST_LIMIT} slots an edge index can address free. That is not enough headroom to keep contracting, so this graph has to be split into smaller parts",
        )
      }
    }
    let independent : Array[@base.NodeID] = []
    let inserted : Array[ContractorEdge] = []
    for node in remaining {
      if is_node_independent(graph, node, node_data.priorities) {
        independent.push(node)
        let stats = ContractionStats::{
          edges_deleted_count: 0,
          edges_added_count: 0,
          original_edges_deleted_count: 0,
          original_edges_added_count: 0,
        }
        contract_node(graph, node, heap, node_data, false, inserted, stats)
      }
    }
    if independent.length() == 0 {
      break
    }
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
      let mut found = @base.SPECIAL_EDGEID
      let range = graph.get_adjacent_edge_range(edge.source)
      for index in range.first..<range.last {
        let candidate = index.to_uint()
        let data = graph.get_edge_data(candidate)
        if graph.get_target(candidate) == edge.target &&
          data.shortcut &&
          data.forward == edge.data.forward &&
          data.backward == edge.data.backward {
          found = candidate
          break
        }
      }
      if found != @base.SPECIAL_EDGEID {
        let old_data = graph.get_edge_data(found)
        if edge.data.weight < old_data.weight {
          graph.edge_list[found.to_int()].data = Some(edge.data)
          updated += 1
        } else {
          dropped += 1
        }
      } else {
        insert_shortcut(graph, edge)
        appended += 1
      }
    }
    if remaining.length() > target_core {
      for node in independent {
        for neighbour in get_neighbours(graph, node) {
          let index = neighbour.to_int()
          if node_data.is_core[index] && node_data.is_contractible[index] {
            let stats = ContractionStats::{
              edges_deleted_count: 0,
              edges_added_count: 0,
              original_edges_deleted_count: 0,
              original_edges_added_count: 0,
            }
            contract_node(graph, neighbour, heap, node_data, true, [], stats)
            node_data.priorities[index] = evaluate_node_priority(
              stats,
              node_data.depths[index],
            )
          }
        }
      }
    }
    contracted += independent.length().reinterpret_as_uint()
    progress.print_status(contracted)
  }
  progress_log.flush()
  let renumber_timer = @platform.Timer::start()
  graph.renumber([])
  let renumber_time = renumber_timer.stop().msec()
  @base.Log::new(LogInfo)
  .write("node priorities initialized in \{priority_time}ms")
  .flush()
  @base.Log::new(LogInfo)
  .write(
    "edges appended: \{appended}, shortcut duplicates: \{updated} updated in place, \{dropped} dropped",
  )
  .flush()
  @base.Log::new(LogInfo)
  .write("graph renumbered in \{renumber_time}ms")
  .flush()
  node_data.is_core
}

///|
pub fn contract_full_graph(
  graph : ContractorGraph,
) -> GraphAndFilter raise @base.Exception {
  let owned = copy_filtered_graph(graph, _ => true)
  ignore(contract_graph(owned))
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
) -> GraphAndFilter raise @base.Exception {
  let node_count = graph.get_number_of_nodes()
  if filters.length() == 1 && filters[0].all(value => value) {
    return contract_full_graph(graph)
  }
  let always_allowed = Array::make(node_count, true)
  for filter in filters {
    for node in 0..<node_count {
      always_allowed[node] = always_allowed[node] && filter[node]
    }
  }
  let shared = copy_filtered_graph(graph, _ => true)
  let is_shared_core = contract_graph(
    shared,
    node_is_contractible=always_allowed,
    core_factor=(0.9F : Float).to_double(),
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
  for filter in filters {
    let filtered_core = copy_filtered_graph(shared_core, node => {
      filter[node.reinterpret_as_int()]
    })
    ignore(
      contract_graph(
        filtered_core,
        node_is_uncontracted=is_shared_core,
        node_is_contractible=is_shared_core,
      ),
    )
    let edges : Array[@ch_data.QueryEdge] = to_edges(filtered_core)
    container.merge(edges)
  }
  (
    make_query_graph(node_count.reinterpret_as_uint(), container.edges),
    container.make_edge_filters(),
  )
}

///|
fn copy_filtered_graph(
  graph : ContractorGraph,
  keep_node : (@base.NodeID) -> Bool,
) -> ContractorGraph {
  let copy = graph.filter(keep_node)
  // Filtering creates new adjacency ranges with shared edge slots.
  for index, slot in copy.edge_list {
    copy.edge_list[index] = { ..slot, }
  }
  copy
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
