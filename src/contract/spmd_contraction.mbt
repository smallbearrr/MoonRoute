// MoonRoute infrastructure, no OSRM source.

///|
priv struct SpmdContractionContext {
  shared : @sys.ForkJoinBuffer
  capacity : Int32
  workers : Int32
  mut failed : Bool
  after_worker_phase : (Int32) -> Unit raise
  on_worker_failure : () -> Unit
}

///|
const SPMD_SHARED_BYTES : Int32 = 256 * 1024 * 1024

///|
const SPMD_MAX_WORKERS : Int32 = 8

///|
const SPMD_MIN_NODES_PER_WORKER : Int32 = 512

///|
const SPMD_HEADER_BYTES : Int32 = 16

///|
fn SpmdContractionContext::range_offset(
  self : SpmdContractionContext,
  count : Int32,
  worker : Int32,
) -> Int32 {
  (count.to_int64() * worker.to_int64() / self.workers.to_int64()).to_int()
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
  let start = self.range_offset(count, worker)
  let end = self.range_offset(count, worker + 1)
  let nodes = Array::makei(end - start, index => self.shared_node(start + index))
  let edges = []
  let limit = (slot_size - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH
  for node in nodes {
    contraction.collect_node_shortcuts(node, edges)
    if edges.length() > limit {
      self.shared.set_int(0, -1, offset=slot)
      return
    }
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
  if contraction.did_parallel_round {
    update_priorities_serial({ contraction, nodes: priority_nodes, })
    contraction.priorities_to_update.clear()
    let (independent, inserted) = contract_round_serial(contraction)
    return (independent, inserted, true)
  }
  if priority_count < context.workers * SPMD_MIN_NODES_PER_WORKER ||
    priority_count > context.capacity / 4 {
    update_priorities_serial({ contraction, nodes: priority_nodes, })
    contraction.priorities_to_update.clear()
    let (independent, inserted) = contract_round_serial(contraction)
    (independent, inserted, true)
  } else {
    let independent : Array[@base.NodeID] = []
    let inserted : Array[ContractorEdge] = []
    let succeeded = @sys.spmd_run(context.workers, (worker, barrier) => {
      let { graph, heap, node_data, .. } = contraction
      let priority_start = context.range_offset(priority_count, worker)
      let priority_end = context.range_offset(priority_count, worker + 1)
      for index in priority_start..<priority_end {
        let priority = simulate_priority(
          graph,
          priority_nodes[index],
          heap,
          node_data,
        )
        context.shared.set_int(
          0,
          priority.reinterpret_as_uint().reinterpret_as_int(),
          offset=index * 4,
        )
      }
      if worker != 0 {
        (context.after_worker_phase)(worker)
      }
      if barrier.wait() {
        if worker == 0 {
          for index, node in priority_nodes {
            let bits = context.shared
              .get_int(0, offset=index * 4)
              .reinterpret_as_uint()
            node_data.priorities[node.reinterpret_as_int()] = Float::reinterpret_from_uint(
              bits,
            )
          }
          independent.append(
            contraction.remaining.filter(node => {
              is_node_independent(graph, node, node_data.priorities)
            }),
          )
          contraction.priorities_to_update.clear()
          let count = independent.length()
          let slot_data_offset = SPMD_HEADER_BYTES + count * 4
          let slot_size = (context.capacity - slot_data_offset) /
            (context.workers - 1)
          let collect_in_parallel = count >=
            context.workers * SPMD_MIN_NODES_PER_WORKER &&
            slot_size >= EDGE_RESULT_HEADER
          context.shared.set_int(0, if collect_in_parallel { count } else { 0 })
          for index, node in independent {
            context.shared.set_int(
              0,
              node.reinterpret_as_int(),
              offset=SPMD_HEADER_BYTES + index * 4,
            )
          }
          if collect_in_parallel {
            let first_end = context.range_offset(count, 1)
            contraction.collect_shortcuts(independent[:first_end], inserted)
          } else if count > 0 {
            contraction.collect_shortcuts(independent[:], inserted)
          }
        }
        if barrier.wait() {
          let count = context.shared.get_int(0)
          if count > 0 {
            let slot_data_offset = SPMD_HEADER_BYTES + count * 4
            let slot_size = (context.capacity - slot_data_offset) /
              (context.workers - 1)
            if worker == 0 {
              if barrier.wait() {
                for worker_index in 1..<context.workers {
                  let slot = slot_data_offset + (worker_index - 1) * slot_size
                  let edge_count = context.shared.get_int(0, offset=slot)
                  if edge_count < 0 {
                    let start = context.range_offset(count, worker_index)
                    let end = context.range_offset(count, worker_index + 1)
                    contraction.collect_shortcuts(
                      independent[start:end],
                      inserted,
                    )
                  } else {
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
              }
            } else {
              let slot = slot_data_offset + (worker - 1) * slot_size
              context.collect_shortcut_range(
                contraction, count, worker, slot, slot_size,
              )
              (context.after_worker_phase)(worker)
              ignore(barrier.wait())
            }
          }
        }
      }
    }) catch {
      _ => false
    }
    if succeeded {
      if independent.length() > 0 {
        contraction.did_parallel_round = true
      }
      (independent, inserted, true)
    } else {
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
