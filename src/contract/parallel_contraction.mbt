// MoonRoute infrastructure, no OSRM source.

///|
// Forking is expensive for the small rounds near the end of contraction.
const MIN_PARALLEL_NODES : Int32 = 20_000

///|
// Small filter phases may share a fork with other filters as one range each.
const MIN_PARALLEL_FILTER_NODES : Int32 = 2_048

///|
const NODES_PER_WORKER : Int32 = 1_024

///|
priv struct PriorityUpdate {
  contraction : Contraction
  nodes : Array[@base.NodeID]
}

///|
// A batch holds read-only views of the graphs at the same phase. The caller
// commits results only after all children finish.
priv struct ContractionRange {
  contraction_index : Int32
  start : Int32
  end : Int32
}

///|
fn split_contraction_ranges(
  counts : Array[Int32],
  split_graph : (Int32) -> Bool,
  workers : Int32,
) -> (Array[ContractionRange], Int32, Int32) {
  let mut total = 0L
  for count in counts {
    total += count.to_int64()
  }
  let worker_count = workers.min(
    (total / NODES_PER_WORKER.to_int64())
    .max(2L)
    .min(@int.MAX_VALUE.to_int64())
    .to_int(),
  )
  let splittable = Array::makei(counts.length(), index => {
    counts[index] > 0 && split_graph(index)
  })
  let chunks_per_graph = Array::make(counts.length(), 0)
  let mut range_count = 0
  for index, count in counts {
    if count == 0 {
      continue
    }
    // Proportional shares keep ranges of comparable size across large graphs.
    let chunks = if splittable[index] {
      (count.to_int64() * worker_count.to_int64() / total)
      .to_int()
      .max(1)
      .min(count)
    } else {
      1
    }
    chunks_per_graph[index] = chunks
    range_count += chunks
  }
  // Spend the slots left by rounding down on the largest ranges. Compare
  // average sizes exactly and use filter order to break ties.
  while range_count < worker_count {
    let mut best = -1
    for index, count in counts {
      let chunks = chunks_per_graph[index]
      if splittable[index] &&
        chunks < count &&
        (
          best < 0 ||
          count.to_int64() * chunks_per_graph[best].to_int64() >
          counts[best].to_int64() * chunks.to_int64()
        ) {
        best = index
      }
    }
    if best < 0 {
      break
    }
    chunks_per_graph[best] += 1
    range_count += 1
  }
  let ranges = Array(capacity=range_count)
  let mut largest = 0
  for index, chunks in chunks_per_graph {
    let count = counts[index]
    for chunk in 0..<chunks {
      let start = (count.to_int64() * chunk.to_int64() / chunks.to_int64()).to_int()
      let end = (count.to_int64() * (chunk + 1).to_int64() / chunks.to_int64()).to_int()
      ranges.push({ contraction_index: index, start, end, })
      largest = largest.max(end - start)
    }
  }
  (ranges, worker_count, largest)
}

///|
// Split a set of graph-local ranges by estimated search work. Ranges stay
// contiguous within each graph so selection and shortcut insertion retain the
// original graph order while a batch can combine small filters.
fn split_weighted_contraction_ranges(
  counts : Array[Int32],
  weights : Array[Array[Int64]],
  workers : Int32,
) -> (Array[ContractionRange], Int32, Int32) {
  let mut total = 0L
  let graph_weights = Array::makei(counts.length(), index => {
    let count = counts[index]
    let values = if index < weights.length() { weights[index] } else { [] }
    let mut graph_total = 0L
    for position in 0..<count {
      let weight = if position < values.length() {
        values[position].max(1L)
      } else {
        1L
      }
      graph_total += weight
    }
    total += graph_total
    graph_total
  })
  let worker_count = workers.min(
    (total / SPMD_MIN_NODES_PER_WORKER.to_int64())
    .max(2L)
    .min(@int.MAX_VALUE.to_int64())
    .to_int(),
  )
  let chunks_per_graph = Array::make(counts.length(), 0)
  let mut range_count = 0
  for index, count in counts {
    if count == 0 {
      continue
    }
    let chunks = (graph_weights[index] * worker_count.to_int64() / total)
      .to_int()
      .max(1)
      .min(count)
    chunks_per_graph[index] = chunks
    range_count += chunks
  }
  while range_count < worker_count {
    let mut best = -1
    for index, count in counts {
      let chunks = chunks_per_graph[index]
      if count > 0 &&
        chunks < count &&
        (
          best < 0 ||
          graph_weights[index] * chunks_per_graph[best].to_int64() >
          graph_weights[best] * chunks.to_int64()
        ) {
        best = index
      }
    }
    if best < 0 {
      break
    }
    chunks_per_graph[best] += 1
    range_count += 1
  }
  let ranges = Array(capacity=range_count)
  let mut largest = 0
  for index, chunks in chunks_per_graph {
    let count = counts[index]
    if chunks == 0 {
      continue
    }
    let values = if index < weights.length() { weights[index] } else { [] }
    let prefix = Array::make(count + 1, 0L)
    for position in 0..<count {
      let weight = if position < values.length() {
        values[position].max(1L)
      } else {
        1L
      }
      prefix[position + 1] = prefix[position] + weight
    }
    let mut start = 0
    for chunk in 0..<chunks {
      let target = prefix[count] * (chunk + 1).to_int64() / chunks.to_int64()
      let end = if chunk + 1 == chunks {
        count
      } else {
        let mut position = start + 1
        while position < count - (chunks - chunk - 1) &&
              prefix[position] < target {
          position += 1
        }
        position
      }
      ranges.push({ contraction_index: index, start, end, })
      largest = largest.max(end - start)
      start = end
    }
  }
  (ranges, worker_count, largest)
}

///|
fn update_priorities_serial(update : PriorityUpdate) -> Unit {
  let serial_start = @bench.monotonic_clock_start()
  update.contraction.timings.begin()
  update.contraction.timings.add_work(
    "priority_nodes",
    update.nodes.length().to_int64(),
  )
  update.contraction.timings.add_work(
    "priority_calculations",
    update.nodes.length().to_int64(),
  )
  let { graph, heap, node_data, .. } = update.contraction
  let counter = update.contraction.timings.arc_counter()
  for node in update.nodes {
    node_data.priorities[node.reinterpret_as_int()] = simulate_priority(
      graph, node, heap, node_data, counter,
    )
  }
  if counter is Some(count) {
    update.contraction.timings.add_work("priority_arc_relaxations", count.val)
  }
  update.contraction.timings.mark("priority_update")
  if update.contraction.timings.enabled {
    let arcs = match counter {
      Some(count) => count.val
      None => 0L
    }
    update.contraction.timings.record_worker(
      "serial-P",
      0,
      update.nodes.length(),
      arcs,
      @bench.monotonic_clock_end(serial_start).to_int64(),
    )
  }
}

///|
fn update_priorities(
  updates : Array[PriorityUpdate],
  workers : Int32,
) -> Unit raise @base.Exception {
  if workers <= 1 {
    for update in updates {
      update_priorities_serial(update)
    }
    return
  }
  let total_nodes = updates.fold(init=0, (total, update) => {
    total + update.nodes.length()
  })
  let combine_small = updates.length() > 1 &&
    total_nodes >= workers * SPMD_MIN_NODES_PER_WORKER
  let counts = updates.map(update => {
    if (
        update.contraction.remaining.length() >= MIN_PARALLEL_NODES ||
        (
          updates.length() > 1 &&
          (
            combine_small ||
            update.contraction.remaining.length() >= MIN_PARALLEL_FILTER_NODES
          )
        )
      ) &&
      update.nodes.length() > 0 &&
      (update.nodes.length() >= NODES_PER_WORKER || combine_small) {
      update.nodes.length()
    } else {
      0
    }
  })
  let weights = updates.map(update => {
    update.nodes.map(node => {
      shortcut_count_bound(update.contraction.graph, node).max(1L)
    })
  })
  let (ranges, worker_count, largest) = if updates.length() > 1 && combine_small {
    split_weighted_contraction_ranges(counts, weights, workers)
  } else {
    split_contraction_ranges(
      counts,
      index => {
        updates[index].contraction.remaining.length() >= MIN_PARALLEL_NODES
      },
      workers,
    )
  }
  if ranges.length() <= 1 ||
    (largest.to_int64() * 4L + 8L) * ranges.length().to_int64() >
    @int.MAX_VALUE.to_int64() {
    for update in updates {
      update_priorities_serial(update)
    }
    return
  }
  try {
    for index, update in updates {
      if counts[index] == 0 {
        continue
      }
      update.contraction.timings.begin()
      update.contraction.timings.add_work(
        "priority_nodes",
        update.nodes.length().to_int64(),
      )
      update.contraction.timings.add_work(
        "priority_calculations",
        update.nodes.length().to_int64(),
      )
    }
    let output = @sys.ForkJoinBuffer::new(ranges.length(), largest * 4 + 8)
    defer (output.close() catch { _ => () })
    @sys.fork_join(ranges.length(), output, workers=worker_count, (
      start,
      end,
      output,
    ) => {
      for index in start..<end {
        let range = ranges[index]
        let { contraction, nodes, } = updates[range.contraction_index]
        let { graph, heap, node_data, .. } = contraction
        let counter = contraction.timings.arc_counter()
        for i, node in nodes[range.start:range.end] {
          let priority = simulate_priority(
            graph, node, heap, node_data, counter,
          )
          output.set_int(
            index,
            priority.reinterpret_as_uint().reinterpret_as_int(),
            offset=i * 4,
          )
        }
        if counter is Some(count) {
          output.set_int64(index, count.val, offset=largest * 4)
        }
      }
    })
    for index, range in ranges {
      let { contraction, nodes, } = updates[range.contraction_index]
      if contraction.timings.enabled {
        contraction.timings.add_work(
          "priority_arc_relaxations",
          output.get_int64(index, offset=largest * 4),
        )
      }
      for i, node in nodes[range.start:range.end] {
        contraction.node_data.priorities[node.reinterpret_as_int()] = Float::reinterpret_from_uint(
          output.get_int(index, offset=i * 4).reinterpret_as_uint(),
        )
      }
    }
    for index, update in updates {
      if counts[index] == 0 {
        update_priorities_serial(update)
      } else {
        update.contraction.timings.mark("priority_update")
      }
    }
  } catch {
    _ =>
      // No graph state is published by the worker callback. Recompute every
      // update in the owner after a failed batch so a retry cannot mix results.
      for update in updates {
        update_priorities_serial(update)
      }
  }
}

///|
// Bound shared shortcut storage per fork. A round can use several batches.
const MAX_EDGE_RESULT_BYTES : Int32 = 256 * 1024 * 1024

///|
const EDGE_RESULT_WIDTH : Int32 = 28

///|
// Edge count followed by the range's diagnostic relaxation count.
const EDGE_RESULT_HEADER : Int32 = 12

///|
fn bitmap_size(node_count : Int32) -> Int32 {
  ((node_count.to_int64() + 7L) / 8L).to_int()
}

///|
fn write_edge_result(
  output : @sys.ForkJoinBuffer,
  index : Int32,
  capacity : Int64,
  edges : Array[ContractorEdge],
) -> Unit raise {
  guard edges.length().to_int64() <= capacity else {
    raise @base.exception("shortcut count exceeded its adjacency bound")
  }
  let bytes = FixedArray::make(edges.length() * EDGE_RESULT_WIDTH, b'\x00')
  for i, edge in edges {
    write_shortcut(bytes, i * EDGE_RESULT_WIDTH, edge)
  }
  output.set_bytes(index, EDGE_RESULT_HEADER, Bytes::from_array(bytes[:]))
  output.set_int(index, edges.length())
}

///|
fn read_edge_result(
  output : @sys.ForkJoinBuffer,
  index : Int32,
  edges : Array[ContractorEdge],
) -> Unit raise {
  let count = output.get_int(index)
  let bytes = output.get_bytes(
    index,
    EDGE_RESULT_HEADER,
    count * EDGE_RESULT_WIDTH,
  )
  for i in 0..<count {
    edges.push(read_shortcut(bytes, i * EDGE_RESULT_WIDTH))
  }
}

///|
fn write_shortcut(
  bytes : FixedArray[Byte],
  offset : Int32,
  edge : ContractorEdge,
) -> Unit {
  let { source, target, data, } = edge
  // All edges produced by contract_node are shortcuts, with one direction.
  let original_edges_and_direction = data.original_edges |
    (if data.forward { 0x80000000U } else { 0U })
  bytes.unsafe_write_uint32_le(offset, source)
  bytes.unsafe_write_uint32_le(offset + 4, target)
  bytes.unsafe_write_uint32_le(
    offset + 8,
    data.weight.value().reinterpret_as_uint(),
  )
  bytes.unsafe_write_uint32_le(
    offset + 12,
    data.duration.value().reinterpret_as_uint(),
  )
  bytes.unsafe_write_uint32_le(
    offset + 16,
    data.distance.value().reinterpret_as_uint(),
  )
  bytes.unsafe_write_uint32_le(offset + 20, data.id)
  bytes.unsafe_write_uint32_le(offset + 24, original_edges_and_direction)
}

///|
fn read_shortcut(bytes : Bytes, offset : Int32) -> ContractorEdge {
  let original_edges_and_direction = bytes.unsafe_read_uint32_le(offset + 24)
  let forward = original_edges_and_direction >> 31 != 0U
  {
    source: bytes.unsafe_read_uint32_le(offset),
    target: bytes.unsafe_read_uint32_le(offset + 4),
    data: ContractorEdgeData::new(
      @base.to_alias(
        bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int(),
      ),
      @base.to_alias(
        bytes.unsafe_read_uint32_le(offset + 12).reinterpret_as_int(),
      ),
      @base.to_alias(
        Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(offset + 16)),
      ),
      original_edges_and_direction & 0x7fffffffU,
      bytes.unsafe_read_uint32_le(offset + 20),
      true,
      forward,
      !forward,
    ),
  }
}

///|
fn contract_round_serial(
  contraction : Contraction,
) -> (Array[@base.NodeID], Array[ContractorEdge]) {
  let { graph, remaining, node_data, .. } = contraction
  let independent = []
  let inserted = []
  contraction.timings.begin()
  for node in remaining {
    if is_node_independent(graph, node, node_data.priorities) {
      independent.push(node)
    }
  }
  contraction.timings.mark("independent_selection")
  contraction.timings.add_work(
    "independent_rejected",
    (remaining.length() - independent.length()).to_int64(),
  )
  contraction.prepare_neighbours(independent[:])
  let start = @bench.monotonic_clock_start()
  let arcs = contraction.timings.work
    .get("witness_arc_relaxations")
    .unwrap_or(0L)
  contraction.collect_shortcuts(independent[:], inserted)
  if contraction.timings.enabled {
    contraction.timings.record_worker(
      "serial-W",
      0,
      independent.length(),
      contraction.timings.work.get("witness_arc_relaxations").unwrap_or(0L) -
      arcs,
      @bench.monotonic_clock_end(start).to_int64(),
    )
  }
  contraction.timings.mark("witness_search")
  (independent, inserted)
}

///|
fn select_independent_ranges(
  contractions : Array[Contraction],
  ranges : Array[ContractionRange],
  workers : Int32,
  largest : Int32,
) -> Array[Array[@base.NodeID]] raise {
  let output = @sys.ForkJoinBuffer::new(ranges.length(), bitmap_size(largest))
  defer (output.close() catch { _ => () })
  @sys.fork_join(ranges.length(), output, workers~, (start, end, output) => {
    for index in start..<end {
      let range = ranges[index]
      let { graph, remaining, node_data, .. } = contractions[range.contraction_index]
      let nodes = remaining[range.start:range.end]
      let bitmap = FixedArray::make(bitmap_size(nodes.length()), b'\x00')
      for i, node in nodes {
        if is_node_independent(graph, node, node_data.priorities) {
          let byte = i / 8
          let bit = 1 << (i % 8)
          bitmap[byte] = (bitmap[byte].to_int() | bit).to_byte()
        }
      }
      output.set_bytes(index, 0, Bytes::from_array(bitmap[:]))
    }
  })
  let selected = Array(capacity=ranges.length())
  for index, range in ranges {
    let remaining = contractions[range.contraction_index].remaining
    let nodes = remaining[range.start:range.end]
    let bitmap = output.get_bytes(index, 0, bitmap_size(nodes.length()))
    let independent = []
    for i, node in nodes {
      if (bitmap[i / 8].to_int() & (1 << (i % 8))) != 0 {
        independent.push(node)
      }
    }
    selected.push(independent)
  }
  selected
}

///|
fn shortcut_count_bound(graph : ContractorGraph, node : @base.NodeID) -> Int64 {
  let slots = graph.slots
  let mut incoming = 0L
  let mut outgoing = 0L
  for index in graph.begin_edges(node)..<graph.end_edges(node) {
    if slots.targets[index] == node {
      continue
    }
    let flags = slots.flags[index]
    if (flags & BACKWARD_FLAG) != 0 {
      incoming += 1L
    }
    if (flags & FORWARD_FLAG) != 0 {
      outgoing += 1L
    }
  }
  // Every incoming/outgoing pair emits at most two directed records. Saturate
  // the estimate so malformed or very dense input cannot wrap the scheduler.
  let max_weight = 9223372036854775807L
  if incoming == 0L || outgoing == 0L {
    0L
  } else if outgoing > max_weight / 2L {
    max_weight
  } else {
    let pair_factor = 2L * outgoing
    if incoming > max_weight / pair_factor {
      max_weight
    } else {
      pair_factor * incoming
    }
  }
}

///|
priv struct ShortcutRange {
  contraction_index : Int32
  nodes : ArrayView[@base.NodeID]
  capacity : Int64
}

///|
fn append_shortcut_ranges(
  jobs : Array[ShortcutRange],
  contraction_index : Int32,
  nodes : ArrayView[@base.NodeID],
  slot_capacity : Int64,
  count_bound : (@base.NodeID) -> Int64,
) -> Unit {
  let mut start = 0
  let mut capacity = 0L
  for index, node in nodes {
    let bound = count_bound(node)
    if capacity > 0L && bound > slot_capacity - capacity {
      jobs.push({ contraction_index, nodes: nodes[start:index], capacity, })
      start = index
      capacity = 0L
    }
    capacity += bound
  }
  if capacity > 0L {
    jobs.push({ contraction_index, nodes: nodes[start:], capacity, })
  }
}

///|
fn collect_shortcut_batches(
  contractions : Array[Contraction],
  ranges : Array[ShortcutRange],
  results : Array[(Array[@base.NodeID], Array[ContractorEdge])],
  workers : Int32,
  buffer_bytes : Int32,
) -> Unit raise {
  for start = 0; start < ranges.length(); {
    let first = ranges[start]
    let mut end = start + 1
    let mut capacity = first.capacity
    // Fit a batch of equally sized slots in the shared buffer. A node whose
    // bound alone exceeds the buffer gets its own range.
    while end < ranges.length() && end - start < workers {
      let largest = capacity.max(ranges[end].capacity)
      let slot_bytes = buffer_bytes / (end - start + 1)
      if largest >
        ((slot_bytes - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH).to_int64() {
        break
      }
      capacity = largest
      end += 1
    }
    if end - start == 1 {
      // One range needs no fork or copy, including bounds larger than the buffer.
      let (_, edges) = results[first.contraction_index]
      contractions[first.contraction_index].collect_shortcuts(
        first.nodes,
        edges,
      )
      continue end
    }
    let batch = ranges[start:end]
    let stride = EDGE_RESULT_HEADER + capacity.to_int() * EDGE_RESULT_WIDTH
    let output = @sys.ForkJoinBuffer::new(batch.length(), stride)
    defer (output.close() catch { _ => () })
    @sys.fork_join(batch.length(), output, workers~, (begin, end, output) => {
      for index in begin..<end {
        let range = batch[index]
        let edges = []
        let contraction = contractions[range.contraction_index]
        let counter = contraction.timings.arc_counter()
        for node in range.nodes {
          contraction.collect_node_shortcuts(node, edges, counter)
        }
        if counter is Some(count) {
          output.set_int64(index, count.val, offset=4)
        }
        write_edge_result(output, index, range.capacity, edges)
      }
    })
    // Equal endpoints keep the same order when the parent sorts the shortcuts.
    for index, range in batch {
      let (_, edges) = results[range.contraction_index]
      let timings = contractions[range.contraction_index].timings
      if timings.enabled {
        timings.add_work(
          "witness_arc_relaxations",
          output.get_int64(index, offset=4),
        )
      }
      read_edge_result(output, index, edges)
    }
    continue end
  }
}

///|
fn contract_rounds(
  contractions : Array[Contraction],
  workers : Int32,
  shortcut_buffer_bytes~ : Int32 = MAX_EDGE_RESULT_BYTES,
) -> Array[(Array[@base.NodeID], Array[ContractorEdge])] raise @base.Exception {
  if workers <= 1 {
    return contractions.map(contract_round_serial)
  }
  let total_count = contractions.fold(init=0, (total, contraction) => {
    total + contraction.remaining.length()
  })
  let combine_small = contractions.length() > 1 &&
    total_count >= workers * SPMD_MIN_NODES_PER_WORKER
  let counts = contractions.map(contraction => {
    let count = contraction.remaining.length()
    if count >= MIN_PARALLEL_NODES ||
      (
        contractions.length() > 1 &&
        (combine_small || count >= MIN_PARALLEL_FILTER_NODES)
      ) {
      count
    } else {
      0
    }
  })
  let weights = contractions.map(contraction => {
    contraction.remaining.map(node => {
      shortcut_count_bound(contraction.graph, node).max(1L)
    })
  })
  let (ranges, worker_count, largest) = if contractions.length() > 1 &&
    combine_small {
    split_weighted_contraction_ranges(counts, weights, workers)
  } else {
    split_contraction_ranges(
      counts,
      index => counts[index] >= MIN_PARALLEL_NODES,
      workers,
    )
  }
  if ranges.length() <= 1 ||
    bitmap_size(largest).to_int64() * ranges.length().to_int64() >
    @int.MAX_VALUE.to_int64() {
    return contractions.map(contract_round_serial)
  }
  try {
    let slot_capacity = ((
        shortcut_buffer_bytes / worker_count - EDGE_RESULT_HEADER
      ) /
      EDGE_RESULT_WIDTH)
      .to_int64()
      .max(1L)
    let selected = select_independent_ranges(
      contractions, ranges, worker_count, largest,
    )
    let results = contractions.mapi((index, contraction) => {
      if counts[index] == 0 {
        contract_round_serial(contraction)
      } else {
        ([], [])
      }
    })
    let jobs = []
    for index, range in ranges {
      let graph_index = range.contraction_index
      let graph = contractions[graph_index].graph
      let (independent, _) = results[graph_index]
      let nodes = selected[index]
      independent.append(nodes)
      append_shortcut_ranges(jobs, graph_index, nodes[:], slot_capacity, node => {
        shortcut_count_bound(graph, node)
      })
    }
    for index, contraction in contractions {
      if counts[index] > 0 {
        contraction.timings.add_work(
          "independent_rejected",
          (contraction.remaining.length() - results[index].0.length()).to_int64(),
        )
        contraction.prepare_neighbours(results[index].0[:])
      }
    }
    collect_shortcut_batches(
      contractions, jobs, results, worker_count, shortcut_buffer_bytes,
    )
    results
  } catch {
    @base.Exception(_) as err => raise err
    err =>
      raise @base.exception("could not collect contraction shortcuts: \{err}")
  }
}

///|
priv struct FilterGroups {
  representatives : Array[Array[Bool]]
  group_of : Array[Int32]
  last_use : Array[Int32]
}

///|
// The shared graph is induced by the core. Outside bits only affect the
// original shared edges, which have already been flagged for each filter.
fn group_effective_filters(
  is_shared_core : Array[Bool],
  filters : Array[Array[Bool]],
) -> FilterGroups {
  let representatives : Array[Array[Bool]] = []
  let group_of = []
  let last_use = []
  for index, filter in filters {
    let found = representatives.search_by(representative => {
      for node, in_core in is_shared_core {
        if in_core && filter[node] != representative[node] {
          return false
        }
      }
      true
    })
    match found {
      Some(group) => {
        group_of.push(group)
        last_use[group] = index
      }
      None => {
        group_of.push(representatives.length())
        representatives.push(filter)
        last_use.push(index)
      }
    }
  }
  { representatives, group_of, last_use, }
}

///|
fn contract_filtered_cores(
  shared_core : ContractorGraph,
  is_shared_core : Array[Bool],
  filters : Array[Array[Bool]],
  container : ContractedEdgeContainer,
  workers : Int32,
  on_contraction~ : (ContractTimings) -> Unit = _ => (),
  after_merge~ : (Array[Array[@ch_data.QueryEdge]?]) -> Unit = _ => (),
) -> Unit raise @base.Exception {
  if filters.is_empty() {
    return
  }
  let { representatives, group_of, last_use, } = group_effective_filters(
    is_shared_core, filters,
  )
  let timing = ContractTimings::new()
  timing.label = "filters"
  let new_contraction = (group : Int32, filter : Array[Bool]) => {
    timing.begin()
    let graph = shared_core.filter(node => filter[node.reinterpret_as_int()])
    let contraction = Contraction::new(
      graph,
      is_shared_core.copy(),
      is_shared_core,
      1.0,
    )
    if timing.enabled {
      contraction.timings.label = "filter[\{group}]"
    }
    timing.mark("filter_build")
    on_contraction(contraction.timings)
    contraction
  }
  let batch = if workers > 1 &&
    is_shared_core.fold(init=0, (count, is_core) => {
      count + (if is_core { 1 } else { 0 })
    }) >=
    MIN_PARALLEL_FILTER_NODES {
    let contractions = representatives.mapi(new_contraction)
    timing.begin()
    run_contractions(
      contractions,
      workers,
      DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
    )
    timing.mark("filter_batch")
    Some(contractions)
  } else {
    None
  }

  // Merge assigns the next filter bit and can reorder equal edges. Convert
  // lazily in both paths and retain only results with a later consumer.
  let cache : Array[Array[@ch_data.QueryEdge]?] = Array::make(
    representatives.length(),
    None,
  )
  for index, group in group_of {
    let edges = match cache[group] {
      Some(edges) => edges
      None => {
        let contraction = match batch {
          Some(contractions) => contractions[group]
          None => {
            let contraction = new_contraction(group, representatives[group])
            timing.begin()
            run_contractions(
              [contraction],
              workers,
              DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
            )
            timing.mark("filter_compute")
            contraction
          }
        }
        match contraction.completed_edges {
          Some(edges) => edges
          None => to_edges(contraction.graph)
        }
      }
    }
    if timing.enabled {
      timing.begin()
      container.merge(edges)
      timing.mark("merge[\{index}]")
    } else {
      container.merge(edges)
    }
    cache[group] = if index == last_use[group] { None } else { Some(edges) }
    after_merge(cache)
  }
  timing.report()
}
