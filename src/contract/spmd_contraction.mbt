// MoonRoute infrastructure, no OSRM source.

///|
priv struct SpmdContractionContext {
  shared : @sys.ForkJoinBuffer
  capacity : Int32
  workers : Int32
  group : @sys.SpmdGroup?
  mut failed : Bool
  after_worker_phase : (Int32) -> Unit raise
  on_worker_failure : (String) -> Unit
}

///|
const SPMD_SHARED_BYTES : Int32 = 256 * 1024 * 1024

///|
const SPMD_MIN_NODES_PER_WORKER : Int32 = 64

///|
const SPMD_GROUP_ROUND_LIMIT : Int32 = 300

///|
const SPMD_HEADER_BYTES : Int32 = 16

///|
// Per-worker metadata: compute us, arcs, range bounds, completed nodes,
// and encoding us. Kept outside both phase payloads.
const SPMD_WORKER_BYTES : Int32 = 40

///|
const PRIORITY_BLOCK_SIZE : Int32 = 16

///|
// Small contiguous blocks preserve locality and distribute expensive
// neighbourhoods across the team. Each priority keeps its original index.
fn priority_block_count(
  count : Int32,
  workers : Int32,
  worker : Int32,
) -> Int32 {
  let block = PRIORITY_BLOCK_SIZE.to_int64()
  let stride = block * workers.to_int64()
  let length = (count.to_int64() - worker.to_int64() * block).max(0L)
  (length / stride * block + (length % stride).min(block)).to_int()
}

///|
fn worth_parallel_search(
  graph : ContractorGraph,
  nodes : Array[@base.NodeID],
  workers : Int32,
) -> Bool {
  let count = nodes.length().to_int64()
  let team = workers.to_int64()
  if count >= team * SPMD_MIN_NODES_PER_WORKER.to_int64() {
    return true
  }
  if count < team * PRIORITY_BLOCK_SIZE.to_int64() {
    return false
  }
  let mut work = 0L
  for node in nodes {
    let degree = graph.get_out_degree(node).to_int64()
    work += degree * degree
    if work >= team * 4096L {
      return true
    }
  }
  false
}

///|
fn SpmdContractionContext::phase_offset(
  self : SpmdContractionContext,
  worker : Int32,
) -> Int32 {
  self.capacity + worker * SPMD_WORKER_BYTES
}

///|
fn SpmdContractionContext::worker_range(
  self : SpmdContractionContext,
  worker : Int32,
) -> (Int32, Int32) raise {
  (
    self.shared.get_int(0, offset=self.phase_offset(worker) + 16),
    self.shared.get_int(0, offset=self.phase_offset(worker) + 20),
  )
}

///|
fn set_weighted_ranges(
  context : SpmdContractionContext,
  count : Int32,
  weights : Array[Int64],
) -> Unit raise {
  let mut total = 0L
  for weight in weights {
    let value = weight.max(1L).min(@int.MAX_VALUE.to_int64())
    total += value
  }
  let mut start = 0
  let mut consumed = 0L
  for worker in 0..<context.workers {
    let end = if worker + 1 == context.workers {
      count
    } else {
      let worker_number = (worker + 1).to_int64()
      let worker_total = context.workers.to_int64()
      let target = total / worker_total * worker_number +
        total % worker_total * worker_number / worker_total
      let mut next = start
      while next < count &&
            weights[next].max(1L).min(@int.MAX_VALUE.to_int64()) <=
            target - consumed {
        consumed += weights[next].max(1L).min(@int.MAX_VALUE.to_int64())
        next += 1
      }
      if next == start && start < count {
        consumed += weights[start].max(1L).min(@int.MAX_VALUE.to_int64())
        next += 1
      }
      next.min(count)
    }
    context.shared.set_int(0, start, offset=context.phase_offset(worker) + 16)
    context.shared.set_int(0, end, offset=context.phase_offset(worker) + 20)
    start = end
  }
}

///|
fn SpmdContractionContext::record_phase_time(
  self : SpmdContractionContext,
  worker : Int32,
  start : @bench.Timestamp,
) -> Unit raise {
  let elapsed = @bench.monotonic_clock_end(start)
  self.shared.set_int64(0, elapsed.to_int64(), offset=self.phase_offset(worker))
}

///|
fn SpmdContractionContext::max_phase_time(
  self : SpmdContractionContext,
) -> Int64 raise {
  let mut maximum = 0L
  for worker in 0..<self.workers {
    maximum = maximum.max(
      self.shared.get_int64(0, offset=self.phase_offset(worker)),
    )
  }
  maximum
}

///|
fn SpmdContractionContext::shared_node(
  self : SpmdContractionContext,
  index : Int32,
) -> @base.NodeID raise {
  self.shared
  .get_int(0, offset=SPMD_HEADER_BYTES + index * 4)
  .reinterpret_as_uint()
}

///|
fn SpmdContractionContext::collect_shortcut_range(
  self : SpmdContractionContext,
  contraction : Contraction,
  worker : Int32,
  slot : Int32,
  slot_size : Int32,
) -> Unit raise {
  let (start, end) = self.worker_range(worker)
  let edges = []
  let counter = contraction.timings.arc_counter()
  let limit = (slot_size - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH
  let compute = @bench.monotonic_clock_start()
  let mut completed = 0
  let mut overflow = false
  for index in start..<end {
    let node = self.shared_node(index)
    contraction.collect_node_shortcuts(node, edges, counter)
    completed += 1
    if edges.length() > limit {
      overflow = true
      break
    }
  }
  if counter is Some(total) {
    self.record_phase_time(worker, compute)
    self.shared.set_int(0, completed, offset=self.phase_offset(worker) + 24)
    self.shared.set_int64(0, total.val, offset=slot + 4)
    self.shared.set_int64(0, 0L, offset=self.phase_offset(worker) + 32)
  }
  if overflow {
    self.shared.set_int(0, -1, offset=slot)
    return
  }
  let encode = @bench.monotonic_clock_start()
  let payload = FixedArray::make(edges.length() * EDGE_RESULT_WIDTH, b'\x00')
  for index, edge in edges {
    write_shortcut(payload, index * EDGE_RESULT_WIDTH, edge)
  }
  self.shared.set_bytes(
    0,
    slot + EDGE_RESULT_HEADER,
    Bytes::from_array(payload[:]),
  )
  self.shared.set_int(0, edges.length(), offset=slot)
  if contraction.timings.enabled {
    self.shared.set_int64(
      0,
      @bench.monotonic_clock_end(encode).to_int64(),
      offset=self.phase_offset(worker) + 32,
    )
  }
}

///|
fn SpmdContractionContext::publish_witness_plan(
  self : SpmdContractionContext,
  graph : ContractorGraph,
  nodes : Array[@base.NodeID],
) -> Bool raise {
  let count = nodes.length()
  if count > (self.capacity - SPMD_HEADER_BYTES) / 4 ||
    self.witness_slot_size(count) < EDGE_RESULT_HEADER ||
    !worth_parallel_search(graph, nodes, self.workers) {
    self.shared.set_int(0, 0)
    return false
  }
  set_weighted_ranges(
    self,
    count,
    nodes.map(node => {
      shortcut_count_bound(graph, node).max(
        graph.get_out_degree(node).to_int64(),
      )
    }),
  )
  let size = self.witness_slot_size(count)
  for worker in 1..<self.workers {
    self.shared.set_int(0, -2, offset=witness_slot(count, worker, size))
  }
  for index, node in nodes {
    self.shared.set_int(
      0,
      node.reinterpret_as_int(),
      offset=SPMD_HEADER_BYTES + index * 4,
    )
  }
  self.shared.set_int(0, count)
  true
}

///|
fn SpmdContractionContext::witness_slot_size(
  self : SpmdContractionContext,
  count : Int32,
) -> Int32 {
  (self.capacity - SPMD_HEADER_BYTES - count * 4) / (self.workers - 1)
}

///|
fn witness_slot(count : Int32, worker : Int32, size : Int32) -> Int32 {
  SPMD_HEADER_BYTES + count * 4 + (worker - 1) * size
}

///|
fn SpmdContractionContext::gather_shortcuts(
  self : SpmdContractionContext,
  contraction : Contraction,
  independent : Array[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Unit raise {
  let count = independent.length()
  let size = self.witness_slot_size(count)
  let limit = (size - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH
  let counts = Array::make(self.workers, 0)
  for worker in 1..<self.workers {
    let n = self.shared.get_int(0, offset=witness_slot(count, worker, size))
    guard n >= -1 && n <= limit else {
      raise @base.exception("incomplete or out-of-bounds witness result")
    }
    counts[worker] = n
  }
  for worker in 1..<self.workers {
    let slot = witness_slot(count, worker, size)
    let n = counts[worker]
    let (start, end) = self.worker_range(worker)
    let timings = contraction.timings
    if timings.enabled {
      let arcs = self.shared.get_int64(0, offset=slot + 4)
      let offset = self.phase_offset(worker)
      let completed = self.shared.get_int(0, offset=offset + 24)
      let compute = self.shared.get_int64(0, offset~)
      let encode = self.shared.get_int64(0, offset=offset + 32)
      timings.record_worker(
        if n == -1 {
          "W-overflow"
        } else {
          "W"
        },
        worker,
        completed,
        arcs,
        compute,
      )
      timings.record_worker("W-encode", worker, n.max(0), 0L, encode)
      timings.add_elapsed(
        "witness_encode_worker_sum",
        encode.to_double() / 1000.0,
      )
      if n == -1 {
        timings.add_work("witness_discarded_nodes", completed.to_int64())
        timings.add_work("witness_discarded_arcs", arcs)
      } else {
        timings.add_work("witness_arc_relaxations", arcs)
      }
    }
    if n == -1 {
      timings.add_work("witness_capacity_retries", 1L)
      let before = timings.work.get("witness_arc_relaxations").unwrap_or(0L)
      let retry = @bench.monotonic_clock_start()
      contraction.collect_shortcuts(independent[start:end], inserted)
      if timings.enabled {
        let us = @bench.monotonic_clock_end(retry)
        let arcs = timings.work.get("witness_arc_relaxations").unwrap_or(0L) -
          before
        timings.record_worker("W-retry", 0, end - start, arcs, us.to_int64())
        timings.add_elapsed("witness_capacity_retry", us / 1000.0)
      }
    } else {
      let bytes = self.shared.get_bytes(
        0,
        slot + EDGE_RESULT_HEADER,
        n * EDGE_RESULT_WIDTH,
      )
      for index in 0..<n {
        inserted.push(read_shortcut(bytes, index * EDGE_RESULT_WIDTH))
      }
    }
  }
}

///|
fn SpmdContractionContext::update_priority_blocks(
  self : SpmdContractionContext,
  contraction : Contraction,
  worker : Int32,
) -> Unit raise {
  let { graph, heap, node_data, priorities_to_update: nodes, timings, .. } = contraction
  let start = @bench.monotonic_clock_start()
  let counter = timings.arc_counter()
  let block_size = PRIORITY_BLOCK_SIZE.to_int64()
  let stride = block_size * self.workers.to_int64()
  for block = worker.to_int64() * block_size
      block < nodes.length().to_int64()
      block = block + stride {
    let end = (block + block_size).min(nodes.length().to_int64()).to_int()
    for index in block.to_int()..<end {
      let priority = simulate_priority(
        graph,
        nodes[index],
        heap,
        node_data,
        counter,
      )
      self.shared.set_int(
        0,
        priority.reinterpret_as_uint().reinterpret_as_int(),
        offset=index * 4,
      )
    }
  }
  if counter is Some(arcs) {
    self.shared.set_int64(0, arcs.val, offset=self.phase_offset(worker) + 8)
    self.record_phase_time(worker, start)
  }
}

///|
fn spmd_contract_round(
  context : SpmdContractionContext,
  contraction : Contraction,
) -> (Array[@base.NodeID], Array[ContractorEdge], Bool) {
  let { graph, priorities_to_update: priority_nodes, timings, node_data, .. } = contraction
  let priority_count = priority_nodes.length()
  if priority_count > context.capacity / 4 ||
    !worth_parallel_search(graph, priority_nodes, context.workers) {
    update_priorities_serial({ contraction, nodes: priority_nodes, })
    priority_nodes.clear()
    let (independent, inserted) = contract_round_serial(contraction)
    return (independent, inserted, true)
  }

  timings.add_work("priority_nodes", priority_count.to_int64())
  let independent : Array[@base.NodeID] = []
  let inserted : Array[ContractorEdge] = []
  let mut parallel_witness = false
  let launch = @bench.monotonic_clock_start()
  let mut owner_return = launch
  let mut witness_release = launch
  let round = (worker : Int32, barrier : @sys.SpmdBarrier) => {
    if worker == 0 {
      timings.add_elapsed(
        "spmd_launch",
        @bench.monotonic_clock_end(launch) / 1000.0,
      )
    }
    context.update_priority_blocks(contraction, worker)
    (context.after_worker_phase)(worker)
    let priority_wait = @bench.monotonic_clock_start()
    guard barrier.wait() else { return }
    if worker == 0 {
      timings.add_elapsed(
        "spmd_priority_wait",
        @bench.monotonic_clock_end(priority_wait) / 1000.0,
      )
      timings.begin()
      for index, node in priority_nodes {
        let bits = context.shared
          .get_int(0, offset=index * 4)
          .reinterpret_as_uint()
        node_data.priorities[node.reinterpret_as_int()] = Float::reinterpret_from_uint(
          bits,
        )
      }
      timings.mark("priority_parent")
      if timings.enabled {
        for participant in 0..<context.workers {
          let offset = context.phase_offset(participant)
          let arcs = context.shared.get_int64(0, offset=offset + 8)
          timings.add_work("priority_arc_relaxations", arcs)
          timings.record_worker(
            "P",
            participant,
            priority_block_count(priority_count, context.workers, participant),
            arcs,
            context.shared.get_int64(0, offset~),
          )
        }
        timings.add_elapsed(
          "priority_workers",
          context.max_phase_time().to_double() / 1000.0,
        )
      }
      timings.add_work("priority_calculations", priority_count.to_int64())
      timings.add_work("priority_block_rounds", 1L)
      timings.begin()
      for node in contraction.remaining {
        if is_node_independent(graph, node, node_data.priorities) {
          independent.push(node)
        }
      }
      timings.mark("independent_selection")
      timings.add_work(
        "independent_rejected",
        (contraction.remaining.length() - independent.length()).to_int64(),
      )
      parallel_witness = context.publish_witness_plan(graph, independent)
      timings.mark("witness_plan")
      witness_release = @bench.monotonic_clock_start()
    }
    // All witness searches read graph adjacency directly. The graph is
    // inherited at fork and remains read-only until the owner applies the
    // round. The plan is the only data needed from the owner for this phase.
    guard barrier.wait() else { return }
    if worker == 0 {
      timings.add_elapsed(
        "spmd_witness_release",
        @bench.monotonic_clock_end(witness_release) / 1000.0,
      )
      let (start, end) = if parallel_witness {
        context.worker_range(0)
      } else {
        (0, independent.length())
      }
      let before = timings.work.get("witness_arc_relaxations").unwrap_or(0L)
      let search = @bench.monotonic_clock_start()
      contraction.collect_shortcuts(independent[start:end], inserted)
      if timings.enabled {
        let elapsed = @bench.monotonic_clock_end(search)
        let arcs = timings.work.get("witness_arc_relaxations").unwrap_or(0L) -
          before
        timings.record_worker(
          if parallel_witness {
            "W"
          } else {
            "serial-W"
          },
          0,
          end - start,
          arcs,
          elapsed.to_int64(),
        )
        if parallel_witness {
          context.shared.set_int64(
            0,
            elapsed.to_int64(),
            offset=context.phase_offset(0),
          )
        } else {
          timings.add_elapsed("witness_search", elapsed / 1000.0)
        }
      }
    } else {
      let count = context.shared.get_int(0)
      if count > 0 {
        let size = context.witness_slot_size(count)
        context.collect_shortcut_range(
          contraction,
          worker,
          witness_slot(count, worker, size),
          size,
        )
        (context.after_worker_phase)(worker)
      }
    }
    // In diagnostic runs all participants mark the end of computation and
    // encoding before exiting. This makes the owner's remaining work wait
    // observable separately from the subsequent process exit and reap.
    if timings.enabled {
      let wait = @bench.monotonic_clock_start()
      guard barrier.wait() else { return }
      if worker == 0 {
        let us = @bench.monotonic_clock_end(wait)
        timings.add_elapsed("spmd_witness_wait", us / 1000.0)
        timings.record_worker("W-wait", 0, 0, 0L, us.to_int64())
      }
    }
    if worker == 0 {
      owner_return = @bench.monotonic_clock_start()
    }
  }
  let mut failure_reason : String? = None
  let succeeded = try {
    let joined = match context.group {
      Some(group) => group.run(round)
      None => @sys.spmd_run(context.workers, round)
    }
    if joined {
      if timings.enabled {
        let us = @bench.monotonic_clock_end(owner_return)
        timings.add_elapsed("spmd_exit_reap", us / 1000.0)
        timings.record_worker("exit-reap", 0, 0, 0L, us.to_int64())
      }
      if parallel_witness {
        let gather = @bench.monotonic_clock_start()
        context.gather_shortcuts(contraction, independent, inserted)
        if timings.enabled {
          timings.add_elapsed(
            "witness_workers",
            context.max_phase_time().to_double() / 1000.0,
          )
        }
        timings.add_elapsed(
          "witness_parent",
          @bench.monotonic_clock_end(gather) / 1000.0,
        )
        timings.add_elapsed(
          "witness_search",
          @bench.monotonic_clock_end(witness_release) / 1000.0,
        )
        timings.add_work("parallel_witness_rounds", 1L)
      }
    }
    joined
  } catch {
    error => {
      failure_reason = Some(
        match error {
          @base.Exception(_) as known => @base.what(known)
          _ => error.to_string()
        },
      )
      false
    }
  }
  if succeeded {
    // This cache feeds apply_round/post_process and update_neighbours only.
    // Build it from the still-unmodified graph before applying any edits.
    contraction.prepare_neighbours(independent[:])
    priority_nodes.clear()
    timings.parallel_rounds += 1
    if !independent.is_empty() {
      contraction.did_parallel_round = true
    }
    (independent, inserted, true)
  } else {
    timings.add_work("spmd_fallback_rounds", 1L)
    let reason = failure_reason.unwrap_or("worker exited or barrier aborted")
    (context.on_worker_failure)(reason)
    @base.Log::new(LogWarning)
    .write(
      "SPMD contraction failed (\{reason}); recomputing the round serially",
    )
    .flush()
    graph.disable_shared()
    update_priorities_serial({ contraction, nodes: priority_nodes, })
    priority_nodes.clear()
    let (serial_independent, serial_inserted) = contract_round_serial(
      contraction,
    )
    (serial_independent, serial_inserted, false)
  }
}
