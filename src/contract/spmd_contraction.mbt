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
// Keep per-worker time and priority work outside both phase payloads.
const SPMD_WORKER_BYTES : Int32 = 32

///|
fn SpmdContractionContext::range_offset(
  self : SpmdContractionContext,
  count : Int32,
  worker : Int32,
) -> Int32 {
  (count.to_int64() * worker.to_int64() / self.workers.to_int64()).to_int()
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
  let max_weight = 9223372036854775807L
  let mut total = 0L
  for weight in weights {
    let value = weight.max(1L)
    total = if total > max_weight - value { max_weight } else { total + value }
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
      while next < count && weights[next].max(1L) <= target - consumed {
        consumed += weights[next].max(1L)
        next += 1
      }
      if next == start && start < count {
        consumed += weights[start].max(1L)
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
  count : Int32,
  worker : Int32,
  slot : Int32,
  slot_size : Int32,
) -> Unit raise {
  let (start, end) = self.worker_range(worker)
  let nodes = Array::makei(end - start, index => self.shared_node(start + index))
  let edges = []
  let counter = contraction.timings.arc_counter()
  let limit = (slot_size - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH
  for node in nodes {
    contraction.collect_node_shortcuts(node, edges, counter)
    if edges.length() > limit {
      self.shared.set_int(0, -1, offset=slot)
      return
    }
  }
  if counter is Some(total) {
    self.shared.set_int64(0, total.val, offset=slot + 4)
  }
  self.shared.set_int(0, edges.length(), offset=slot)
  let payload = FixedArray::make(edges.length() * EDGE_RESULT_WIDTH, b'\x00')
  for index, edge in edges {
    write_shortcut(payload, index * EDGE_RESULT_WIDTH, edge)
  }
  self.shared.set_bytes(
    0,
    slot + EDGE_RESULT_HEADER,
    Bytes::from_array(payload[:]),
  )
}

///|
fn spmd_contract_round(
  context : SpmdContractionContext,
  contraction : Contraction,
) -> (Array[@base.NodeID], Array[ContractorEdge], Bool) raise @base.Exception {
  let priority_nodes = contraction.priorities_to_update
  let priority_count = priority_nodes.length()
  if priority_count < context.workers * SPMD_MIN_NODES_PER_WORKER ||
    priority_count > context.capacity / 4 {
    update_priorities_serial({ contraction, nodes: priority_nodes, })
    contraction.priorities_to_update.clear()
    let (independent, inserted) = contract_round_serial(contraction)
    (independent, inserted, true)
  } else {
    contraction.timings.add_work("priority_nodes", priority_count.to_int64())
    let independent : Array[@base.NodeID] = []
    let inserted : Array[ContractorEdge] = []
    contraction.timings.begin()
    let mut failure_reason : String? = None
    let round = (worker : Int32, barrier : @sys.SpmdBarrier) => {
      let { graph, heap, node_data, .. } = contraction
      let priority_start_time = @bench.monotonic_clock_start()
      let priority_start = context.range_offset(priority_count, worker)
      let priority_end = context.range_offset(priority_count, worker + 1)
      let counter = contraction.timings.arc_counter()
      for index in priority_start..<priority_end {
        let priority = simulate_priority(
          graph,
          priority_nodes[index],
          heap,
          node_data,
          counter,
        )
        context.shared.set_int(
          0,
          priority.reinterpret_as_uint().reinterpret_as_int(),
          offset=index * 4,
        )
      }
      if counter is Some(total) {
        context.shared.set_int64(
          0,
          total.val,
          offset=context.phase_offset(worker) + 8,
        )
      }
      context.record_phase_time(worker, priority_start_time)
      (context.after_worker_phase)(worker)
      let priority_sync_start = if worker == 0 {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      let priority_barrier = barrier.wait()
      if worker == 0 && priority_barrier {
        if contraction.timings.enabled {
          let mut arcs = 0L
          for participant in 0..<context.workers {
            if contraction.timings.sample.val is Some(sample) {
              let sample_start = context.range_offset(
                priority_count, participant,
              )
              let sample_end = context.range_offset(
                priority_count,
                participant + 1,
              )
              sample(
                "P",
                participant,
                sample_end - sample_start,
                context.shared.get_int64(
                  0,
                  offset=context.phase_offset(participant) + 8,
                ),
                context.shared.get_int64(
                  0,
                  offset=context.phase_offset(participant),
                ),
              )
            }
            arcs += context.shared.get_int64(
              0,
              offset=context.phase_offset(participant) + 8,
            )
          }
          contraction.timings.add_work(
            "priority_calculations",
            priority_count.to_int64(),
          )
          contraction.timings.add_work("priority_arc_relaxations", arcs)
        }
        let priority_worker_time = context.max_phase_time().to_double() / 1000.0
        contraction.timings.add_elapsed(
          "priority_workers", priority_worker_time,
        )
        contraction.timings.add_elapsed(
          "spmd_sync",
          @bench.monotonic_clock_end(priority_sync_start.unwrap()) / 1000.0,
        )
      }
      if priority_barrier {
        if worker == 0 {
          let priority_gather_start = @bench.monotonic_clock_start()
          for index, node in priority_nodes {
            let bits = context.shared
              .get_int(0, offset=index * 4)
              .reinterpret_as_uint()
            node_data.priorities[node.reinterpret_as_int()] = Float::reinterpret_from_uint(
              bits,
            )
          }
          contraction.timings.add_elapsed(
            "priority_parent",
            @bench.monotonic_clock_end(priority_gather_start) / 1000.0,
          )
          contraction.timings.mark("priority_update")
          let selection_start = @bench.monotonic_clock_start()
          independent.append(
            contraction.remaining.filter(node => {
              is_node_independent(graph, node, node_data.priorities)
            }),
          )
          contraction.timings.add_elapsed(
            "independent_selection",
            @bench.monotonic_clock_end(selection_start) / 1000.0,
          )
          contraction.timings.add_work(
            "independent_rejected",
            (contraction.remaining.length() - independent.length()).to_int64(),
          )
          contraction.prepare_neighbours(independent[:])
          let count = independent.length()
          let slot_data_offset = SPMD_HEADER_BYTES + count * 4
          let slot_size = (context.capacity - slot_data_offset) /
            (context.workers - 1)
          let collect_in_parallel = count >=
            context.workers * SPMD_MIN_NODES_PER_WORKER &&
            slot_size >= EDGE_RESULT_HEADER
          if collect_in_parallel {
            // Publish the ranges before any optional timing reads. Workers
            // always use these bounds for the witness phase.
            set_weighted_ranges(
              context,
              count,
              independent.map(node => shortcut_count_bound(graph, node).max(1L)),
            )
          }
          context.shared.set_int(0, if collect_in_parallel { count } else { 0 })
          if collect_in_parallel {
            for index, node in independent {
              context.shared.set_int(
                0,
                node.reinterpret_as_int(),
                offset=SPMD_HEADER_BYTES + index * 4,
              )
            }
          }
          let arcs = contraction.timings.work
            .get("witness_arc_relaxations")
            .unwrap_or(0L)
          let witness_start = @bench.monotonic_clock_start()
          if collect_in_parallel {
            let (first_start, first_end) = context.worker_range(0)
            contraction.collect_shortcuts(
              independent[first_start:first_end],
              inserted,
            )
          } else if count > 0 {
            contraction.collect_shortcuts(independent[:], inserted)
          }
          if contraction.timings.sample.val is Some(sample) {
            sample(
              if collect_in_parallel {
                "W"
              } else {
                "serial-W"
              },
              0,
              if collect_in_parallel {
                context.range_offset(count, 1)
              } else {
                count
              },
              contraction.timings.work
              .get("witness_arc_relaxations")
              .unwrap_or(0L) -
              arcs,
              @bench.monotonic_clock_end(witness_start).to_int64(),
            )
          }
          if collect_in_parallel {
            context.record_phase_time(0, witness_start)
          }
          if count > 0 && !collect_in_parallel {
            contraction.timings.mark("witness_search")
          }
        }
        let independent_sync_start = if worker == 0 {
          Some(@bench.monotonic_clock_start())
        } else {
          None
        }
        let independent_barrier = barrier.wait()
        if worker == 0 {
          contraction.timings.add_elapsed(
            "spmd_sync",
            @bench.monotonic_clock_end(independent_sync_start.unwrap()) / 1000.0,
          )
        }
        if independent_barrier {
          let count = context.shared.get_int(0)
          if count > 0 {
            let slot_data_offset = SPMD_HEADER_BYTES + count * 4
            let slot_size = (context.capacity - slot_data_offset) /
              (context.workers - 1)
            if worker == 0 {
              let sync_start = @bench.monotonic_clock_start()
              let witness_barrier = barrier.wait()
              if witness_barrier {
                contraction.timings.add_elapsed(
                  "spmd_sync",
                  @bench.monotonic_clock_end(sync_start) / 1000.0,
                )
                let gather_start = @bench.monotonic_clock_start()
                for worker_index in 1..<context.workers {
                  let slot = slot_data_offset + (worker_index - 1) * slot_size
                  let edge_count = context.shared.get_int(0, offset=slot)
                  if contraction.timings.sample.val is Some(sample) {
                    let (sample_start, sample_end) = context.worker_range(
                      worker_index,
                    )
                    sample(
                      "W",
                      worker_index,
                      sample_end - sample_start,
                      context.shared.get_int64(0, offset=slot + 4),
                      context.shared.get_int64(
                        0,
                        offset=context.phase_offset(worker_index),
                      ),
                    )
                  }
                  if edge_count < 0 {
                    let (start, end) = context.worker_range(worker_index)
                    contraction.collect_shortcuts(
                      independent[start:end],
                      inserted,
                    )
                  } else {
                    if contraction.timings.enabled {
                      contraction.timings.add_work(
                        "witness_arc_relaxations",
                        context.shared.get_int64(0, offset=slot + 4),
                      )
                    }
                    let bytes = context.shared.get_bytes(
                      0,
                      slot + EDGE_RESULT_HEADER,
                      edge_count * EDGE_RESULT_WIDTH,
                    )
                    for index in 0..<edge_count {
                      inserted.push(
                        read_shortcut(bytes, index * EDGE_RESULT_WIDTH),
                      )
                    }
                  }
                }
                let worker_time = context.max_phase_time()
                let gather_time = @bench.monotonic_clock_end(gather_start).to_int64()
                // Worker zero collects before releasing the other workers.
                // Measure the entire interval, including the result gather.
                contraction.timings.mark("witness_search")
                contraction.timings.add_elapsed(
                  "witness_workers",
                  worker_time.to_double() / 1000.0,
                )
                contraction.timings.add_elapsed(
                  "witness_parent",
                  gather_time.to_double() / 1000.0,
                )
              }
            } else {
              let slot = slot_data_offset + (worker - 1) * slot_size
              let shortcut_start = @bench.monotonic_clock_start()
              context.collect_shortcut_range(
                contraction, count, worker, slot, slot_size,
              )
              context.record_phase_time(worker, shortcut_start)
              (context.after_worker_phase)(worker)
              ignore(barrier.wait())
            }
          }
        }
      }
    }
    let succeeded = try {
      match context.group {
        Some(group) => group.run(round)
        None => @sys.spmd_run(context.workers, round)
      }
    } catch {
      error => {
        let reason = match error {
          @base.Exception(_) as known => @base.what(known)
          _ => error.to_string()
        }
        failure_reason = Some(reason)
        @base.Log::new(LogWarning)
        .write("contraction workers failed: \{reason}")
        .flush()
        false
      }
    }
    if succeeded {
      contraction.priorities_to_update.clear()
      contraction.timings.parallel_rounds += 1
      if independent.length() > 0 {
        contraction.did_parallel_round = true
      }
      (independent, inserted, true)
    } else {
      contraction.timings.add_work("spmd_fallback_rounds", 1L)
      let reason = failure_reason.unwrap_or("worker exited or barrier aborted")
      (context.on_worker_failure)(reason)
      @base.Log::new(LogWarning)
      .write(
        "SPMD contraction failed (\{reason}); recomputing the round serially",
      )
      .flush()
      contraction.graph.disable_shared()
      update_priorities_serial({ contraction, nodes: priority_nodes, })
      contraction.priorities_to_update.clear()
      let (serial_independent, serial_inserted) = contract_round_serial(
        contraction,
      )
      (serial_independent, serial_inserted, false)
    }
  }
}
