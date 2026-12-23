// MoonRoute infrastructure, no OSRM source.

///|
// A complete query edge is transferred so the parent can commit a graph only
// after every independent contraction has succeeded.
const WHOLE_GRAPH_EDGE_WIDTH : Int32 = 36

///|
const WHOLE_GRAPH_HEADER : Int32 = 112

///|
const WHOLE_GRAPH_RESULT_BUDGET : Int64 = 512L * 1024L * 1024L

///|
const WHOLE_GRAPH_MIN_NODES : Int32 = 2_048

///|
// All concurrent round buffers share the allowance of one ordinary SPMD run.
fn whole_graph_group_capacity(
  contractions : Array[Contraction],
  workers : Int32,
) -> Int32? {
  let groups = contractions.length()
  if workers <= groups {
    return None
  }
  let worker_bytes = workers.to_int64() * SPMD_WORKER_BYTES.to_int64()
  let capacity = (SPMD_SHARED_BYTES.to_int64() - worker_bytes) /
    groups.to_int64()
  for index, contraction in contractions {
    let quota = workers / groups +
      (if index < workers % groups { 1 } else { 0 })
    let nodes = contraction.remaining.length().to_int64()
    if quota > 1 &&
      (
        nodes < quota.to_int64() * SPMD_MIN_NODES_PER_WORKER.to_int64() ||
        capacity <
        nodes * 4L +
        SPMD_HEADER_BYTES.to_int64() +
        (quota - 1).to_int64() * EDGE_RESULT_HEADER.to_int64()
      ) {
      return None
    }
  }
  Some(capacity.to_int())
}

///|
fn whole_graph_work_keys() -> Array[String] {
  [
    "priority_nodes", "priority_calculations", "priority_arc_relaxations", "independent_nodes",
    "independent_rejected", "witness_edges", "witness_arc_relaxations", "cache_edges",
    "spmd_fallback_rounds", "group_workers", "priority_block_rounds", "parallel_witness_rounds",
  ]
}

///|
fn whole_graph_edge_capacity(graph : ContractorGraph) -> Int64? {
  let edges = graph.get_number_of_edges().to_int64()
  let nodes = graph.get_number_of_nodes().to_int64()
  let maximum = @int.MAX_VALUE.to_int64()
  let node_term = nodes * 4L
  if node_term > maximum - 1L || edges > (maximum - node_term - 1L) / 8L {
    None
  } else {
    // This bound follows the input graph size. A result that exceeds it
    // causes a complete fallback before the parent publishes anything.
    Some(edges * 8L + node_term + 1L)
  }
}

///|
fn whole_graph_timing_value(timings : ContractTimings, key : String) -> Int64 {
  timings.work.get(key).unwrap_or(0L)
}

///|
fn whole_graph_write_edge(
  bytes : FixedArray[Byte],
  offset : Int32,
  edge : @ch_data.QueryEdge,
) -> Unit {
  let data = edge.data
  bytes.unsafe_write_uint32_le(offset, edge.source)
  bytes.unsafe_write_uint32_le(offset + 4, edge.target)
  bytes.unsafe_write_uint32_le(offset + 8, data.turn_id)
  bytes.unsafe_write_uint32_le(offset + 12, if data.shortcut { 1U } else { 0U })
  bytes.unsafe_write_uint32_le(
    offset + 16,
    data.weight.value().reinterpret_as_uint(),
  )
  bytes.unsafe_write_uint32_le(offset + 20, data.duration.reinterpret_as_uint())
  bytes.unsafe_write_uint32_le(offset + 24, data.forward)
  bytes.unsafe_write_uint32_le(offset + 28, data.backward)
  bytes.unsafe_write_uint32_le(
    offset + 32,
    data.distance.value().reinterpret_as_uint(),
  )
}

///|
fn whole_graph_read_edge(
  bytes : Bytes,
  offset : Int32,
  node_count : Int32,
) -> @ch_data.QueryEdge raise {
  let source = bytes.unsafe_read_uint32_le(offset)
  let target = bytes.unsafe_read_uint32_le(offset + 4)
  guard source < node_count.reinterpret_as_uint() &&
    target < node_count.reinterpret_as_uint() else {
    raise @base.exception("whole graph result contains an invalid endpoint")
  }
  let shortcut_word = bytes.unsafe_read_uint32_le(offset + 12)
  let forward = bytes.unsafe_read_uint32_le(offset + 24)
  let backward = bytes.unsafe_read_uint32_le(offset + 28)
  guard shortcut_word <= 1U && forward <= 1U && backward <= 1U else {
    raise @base.exception("whole graph result contains an invalid edge flag")
  }
  @ch_data.QueryEdge::new(
    source,
    target,
    @ch_data.EdgeData::new(
      bytes.unsafe_read_uint32_le(offset + 8),
      shortcut_word == 1U,
      @base.to_alias(
        bytes.unsafe_read_uint32_le(offset + 16).reinterpret_as_int(),
      ),
      @base.to_alias(
        bytes.unsafe_read_uint32_le(offset + 20).reinterpret_as_int(),
      ),
      @base.to_alias(
        Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(offset + 32)),
      ),
      forward == 1U,
      backward == 1U,
    ),
  )
}

///|
fn whole_graph_restore_timings(
  timings : ContractTimings,
  output : @sys.ForkJoinBuffer,
  index : Int32,
) -> Unit raise {
  if timings.enabled {
    timings.rounds = output.get_int(index, offset=8)
    timings.parallel_rounds = output.get_int(index, offset=12)
    for position, key in whole_graph_work_keys() {
      timings.work[key] = output.get_int64(index, offset=16 + position * 8)
    }
  }
}

///|
fn whole_graph_eligible(
  contractions : Array[Contraction],
  workers : Int32,
) -> Bool {
  if contractions.length() < 2 || workers <= 1 {
    return false
  }
  let process_count = @sys.spmd_worker_count(workers.min(contractions.length()))
  if process_count <= 1 {
    return false
  }
  let mut smallest = @int.MAX_VALUE.to_int64()
  let mut largest = 0L
  let mut total = 0L
  for contraction in contractions {
    let count = contraction.remaining.length()
    if count < WHOLE_GRAPH_MIN_NODES {
      return false
    }
    let count64 = count.to_int64()
    smallest = smallest.min(count64)
    largest = largest.max(count64)
    if total > @int.MAX_VALUE.to_int64() - count64 {
      return false
    }
    total += count64
  }
  if largest > smallest * 4L ||
    total < process_count.to_int64() * WHOLE_GRAPH_MIN_NODES.to_int64() {
    return false
  }
  true
}

///|
fn run_whole_graph_owners(
  length : Int32,
  workers : Int32,
  output : @sys.ForkJoinBuffer,
  run : (Int32, @sys.SpmdGroup?, Int32) -> Unit raise,
) -> Bool raise {
  let owner = @sys.shm_process_id()
  @sys.fork_join(length, output, workers~, (start, end, _) => {
    // The caller owns the original graph. Only child owners may mutate it.
    guard @sys.shm_process_id() != owner else {
      raise @base.exception("whole graph worker retry requires fallback")
    }
    for index in start..<end {
      run(index, None, 0)
    }
  })
  true
}

///|
// Run one complete contraction per representative. The parent receives only
// immutable result records, then publishes all of them together.
fn run_contractions_whole_graph(
  contractions : Array[Contraction],
  workers : Int32,
  edge_list_compaction_threshold : UInt64,
  grouped~ : Bool = true,
  after_worker_phase~ : (Int32, Int32) -> Unit raise = (_, _) => (),
) -> Bool {
  if !whole_graph_eligible(contractions, workers) {
    return false
  }
  let capacities : Array[Int64] = []
  let mut maximum_capacity = 0L
  for contraction in contractions {
    let capacity = match whole_graph_edge_capacity(contraction.graph) {
      Some(value) => value
      None => return false
    }
    capacities.push(capacity)
    maximum_capacity = maximum_capacity.max(capacity)
  }
  let maximum = @int.MAX_VALUE.to_int64()
  if maximum_capacity >
    (maximum - WHOLE_GRAPH_HEADER.to_int64()) /
    WHOLE_GRAPH_EDGE_WIDTH.to_int64() {
    return false
  }
  let stride64 = WHOLE_GRAPH_HEADER.to_int64() +
    maximum_capacity * WHOLE_GRAPH_EDGE_WIDTH.to_int64()
  let total_bytes = stride64 * contractions.length().to_int64()
  if stride64 > maximum ||
    total_bytes > maximum ||
    total_bytes > WHOLE_GRAPH_RESULT_BUDGET {
    return false
  }
  let stride = stride64.to_int()
  let process_count = @sys.spmd_worker_count(workers.min(contractions.length()))
  let output = @sys.ForkJoinBuffer::new(contractions.length(), stride) catch {
    _ => return false
  }
  let run = (index : Int32, group : @sys.SpmdGroup?, capacity : Int32) => {
    let contraction = contractions[index]
    let quota = group.map(scope => scope.worker_count()).unwrap_or(1)
    contraction.timings.add_work("group_workers", quota.to_int64())
    if quota > 1 {
      let shared = @sys.ForkJoinBuffer::new(
        1,
        capacity + quota * SPMD_WORKER_BYTES,
      )
      defer (shared.close() catch { _ => () })
      let context : SpmdContractionContext = {
        shared,
        capacity,
        workers: quota,
        group,
        failed: false,
        after_worker_phase: worker => after_worker_phase(index, worker),
        on_worker_failure: _ => (),
      }
      run_contractions_inner(
        [contraction],
        quota,
        edge_list_compaction_threshold,
        context,
      )
    } else {
      run_contractions([contraction], 1, edge_list_compaction_threshold)
    }
    let edges : Array[@ch_data.QueryEdge] = to_edges(contraction.graph)
    guard edges.length().to_int64() <= capacities[index] else {
      raise @base.exception("whole graph result exceeded its checked capacity")
    }
    let bytes = FixedArray::make(
      edges.length() * WHOLE_GRAPH_EDGE_WIDTH,
      b'\x00',
    )
    for edge_index, edge in edges {
      whole_graph_write_edge(bytes, edge_index * WHOLE_GRAPH_EDGE_WIDTH, edge)
    }
    output.set_int(index, edges.length())
    output.set_int(index, 1, offset=4)
    output.set_int(index, contraction.timings.rounds, offset=8)
    output.set_int(index, contraction.timings.parallel_rounds, offset=12)
    for position, key in whole_graph_work_keys() {
      output.set_int64(
        index,
        whole_graph_timing_value(contraction.timings, key),
        offset=16 + position * 8,
      )
    }
    output.set_bytes(index, WHOLE_GRAPH_HEADER, Bytes::from_array(bytes[:]))
  }
  let completed = try {
    let capacity = if grouped {
      whole_graph_group_capacity(contractions, workers)
    } else {
      None
    }
    if capacity is Some(capacity) {
      let succeeded = @sys.spmd_run_groups(
        contractions.length(),
        workers,
        output,
        (index, group, _) => run(index, Some(group), capacity),
      )
      if !succeeded {
        @base.Log::new(LogWarning)
        .write(
          "grouped contraction unavailable or failed; using whole graph owners",
        )
        .flush()
      }
      succeeded ||
      run_whole_graph_owners(contractions.length(), process_count, output, run)
    } else {
      run_whole_graph_owners(contractions.length(), process_count, output, run)
    }
  } catch {
    error => {
      @base.Log::new(LogWarning)
      .write(
        "whole graph contraction unavailable: {error}; using batched contraction",
      )
      .flush()
      false
    }
  }
  if !completed {
    output.close() catch {
      _ => ()
    }
    return false
  }
  let decoded : Array[Array[@ch_data.QueryEdge]] = []
  let valid = try {
    for index, contraction in contractions {
      let status = output.get_int(index, offset=4)
      let count = output.get_int(index)
      guard status == 1 && count >= 0 else {
        raise @base.exception("whole graph result is incomplete")
      }
      let capacity = capacities[index]
      guard count.to_int64() <= capacity else {
        raise @base.exception("whole graph result count is out of bounds")
      }
      let bytes = output.get_bytes(
        index,
        WHOLE_GRAPH_HEADER,
        count * WHOLE_GRAPH_EDGE_WIDTH,
      )
      let edges : Array[@ch_data.QueryEdge] = []
      for edge_index in 0..<count {
        edges.push(
          whole_graph_read_edge(
            bytes,
            edge_index * WHOLE_GRAPH_EDGE_WIDTH,
            contraction.graph.get_number_of_nodes(),
          ),
        )
      }
      decoded.push(edges)
    }
    true
  } catch {
    error => {
      @base.Log::new(LogWarning)
      .write(
        "whole graph result validation failed: {error}; using batched contraction",
      )
      .flush()
      false
    }
  }
  if !valid {
    output.close() catch {
      _ => ()
    }
    for contraction in contractions {
      contraction.completed_edges = None
    }
    return false
  }
  let restored = try {
    for index, contraction in contractions {
      whole_graph_restore_timings(contraction.timings, output, index)
    }
    true
  } catch {
    error => {
      @base.Log::new(LogWarning)
      .write(
        "whole graph timing result validation failed: {error}; using batched contraction",
      )
      .flush()
      false
    }
  }
  if !restored {
    output.close() catch {
      _ => ()
    }
    for contraction in contractions {
      contraction.completed_edges = None
    }
    return false
  }
  for index, contraction in contractions {
    contraction.completed_edges = Some(decoded[index])
  }
  output.close() catch {
    _ => ()
  }
  true
}
