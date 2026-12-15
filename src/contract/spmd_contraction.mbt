// MoonRoute infrastructure, no OSRM source.

///|
priv struct SpmdContractionContext {
  barrier : @sys.SpmdBarrier
  shared : @sys.ForkJoinBuffer
  capacity : Int32
  workers : Int32
  contractions : Array[Contraction]
  mut failed : Bool
}

///|
const SPMD_STOP : Int32 = 0

///|
const SPMD_PRIORITIES : Int32 = 1

///|
const SPMD_COLLECT : Int32 = 2

///|
const SPMD_APPLY : Int32 = 3

///|
const SPMD_COMPACT : Int32 = 4

///|
const SPMD_HEADER_BYTES : Int32 = 16

///|
const SPMD_SHARED_BYTES : Int32 = 256 * 1024 * 1024

///|
fn SpmdContractionContext::write(
  self : SpmdContractionContext,
  offset : Int32,
  value : Int32,
) -> Unit raise {
  self.shared.set_int(0, value, offset~)
}

///|
fn SpmdContractionContext::read(
  self : SpmdContractionContext,
  offset : Int32,
) -> Int32 raise {
  self.shared.get_int(0, offset~)
}

///|
fn SpmdContractionContext::publish(
  self : SpmdContractionContext,
  command : Int32,
  contraction_index : Int32,
  nodes : ArrayView[@base.NodeID],
  edge_count : Int32,
) -> Unit raise {
  self.write(0, command)
  self.write(4, contraction_index)
  self.write(8, nodes.length())
  self.write(12, edge_count)
  for index, node in nodes {
    self.write(SPMD_HEADER_BYTES + index * 4, node.reinterpret_as_int())
  }
}

///|
fn SpmdContractionContext::range_offset(
  self : SpmdContractionContext,
  count : Int32,
  worker : Int32,
) -> Int32 {
  (count.to_int64() * worker.to_int64() / self.workers.to_int64()).to_int()
}

///|
fn SpmdContractionContext::node_at(
  self : SpmdContractionContext,
  index : Int32,
) -> @base.NodeID raise {
  self.read(SPMD_HEADER_BYTES + index * 4).reinterpret_as_uint()
}

///|
fn SpmdContractionContext::calculate_priorities(
  self : SpmdContractionContext,
  contraction : Contraction,
  count : Int32,
  worker : Int32,
) -> Unit raise {
  let { graph, heap, node_data, .. } = contraction
  let result_offset = SPMD_HEADER_BYTES + count * 4
  let start = self.range_offset(count, worker)
  let end = self.range_offset(count, worker + 1)
  for index in start..<end {
    let node = self.node_at(index)
    let priority = simulate_priority(graph, node, heap, node_data)
    self.write(
      result_offset + index * 4,
      priority.reinterpret_as_uint().reinterpret_as_int(),
    )
  }
}

///|
fn SpmdContractionContext::update_priorities(
  self : SpmdContractionContext,
  update : PriorityUpdate,
) -> Bool raise {
  let { contraction, nodes, } = update
  let count = nodes.length()
  if SPMD_HEADER_BYTES.to_int64() + count.to_int64() * 8L >
    self.capacity.to_int64() {
    // A neighbour list may contain duplicates and exceed the node count.
    update_priorities_serial(update)
    return true
  }
  self.publish(SPMD_PRIORITIES, contraction.graph_index, nodes[:], 0)
  if !self.barrier.wait() {
    return false
  }
  self.calculate_priorities(contraction, count, 0)
  if !self.barrier.wait() {
    return false
  }
  let result_offset = SPMD_HEADER_BYTES + count * 4
  for index, node in nodes {
    contraction.node_data.priorities[node.reinterpret_as_int()] = Float::reinterpret_from_uint(
      self.read(result_offset + index * 4).reinterpret_as_uint(),
    )
  }
  true
}

///|
fn update_round_priorities(
  update : PriorityUpdate,
  context : SpmdContractionContext?,
) -> Unit {
  guard !update.nodes.is_empty() else { return }
  if context is Some(context) && !context.failed {
    let completed = context.update_priorities(update) catch { _ => false }
    if completed {
      return
    }
    context.barrier.abort()
    context.failed = true
  }
  update_priorities_serial(update)
}

///|
fn SpmdContractionContext::shortcut_slot_size(
  self : SpmdContractionContext,
  count : Int32,
) -> Int32 {
  (self.capacity - SPMD_HEADER_BYTES - count * 4) / (self.workers - 1)
}

///|
fn SpmdContractionContext::collect_shortcuts(
  self : SpmdContractionContext,
  contraction : Contraction,
  count : Int32,
  worker : Int32,
) -> Unit raise {
  let start = self.range_offset(count, worker)
  let end = self.range_offset(count, worker + 1)
  let edges = []
  let slot_size = self.shortcut_slot_size(count)
  let slot = SPMD_HEADER_BYTES + count * 4 + (worker - 1) * slot_size
  let limit = (slot_size - EDGE_RESULT_HEADER) / EDGE_RESULT_WIDTH
  for index in start..<end {
    contraction.collect_node_shortcuts(self.node_at(index), edges)
    if edges.length() > limit {
      self.write(slot, -1)
      return
    }
  }
  self.write(slot, edges.length())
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
fn SpmdContractionContext::collect_round(
  self : SpmdContractionContext,
  contraction : Contraction,
  independent : Array[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Bool raise {
  let count = independent.length()
  if count < 2 ||
    SPMD_HEADER_BYTES.to_int64() +
    count.to_int64() * 4L +
    (self.workers - 1).to_int64() * EDGE_RESULT_HEADER.to_int64() >
    self.capacity.to_int64() {
    contraction.collect_shortcuts(independent[:], inserted)
    return true
  }
  self.publish(SPMD_COLLECT, contraction.graph_index, independent[:], 0)
  if !self.barrier.wait() {
    return false
  }
  let first_end = self.range_offset(count, 1)
  contraction.collect_shortcuts(independent[:first_end], inserted)
  if !self.barrier.wait() {
    return false
  }
  let slot_size = self.shortcut_slot_size(count)
  // Preserve the same order as collecting each selected node in sequence.
  for worker in 1..<self.workers {
    let slot = SPMD_HEADER_BYTES + count * 4 + (worker - 1) * slot_size
    let edge_count = self.read(slot)
    if edge_count < 0 {
      let start = self.range_offset(count, worker)
      let end = self.range_offset(count, worker + 1)
      contraction.collect_shortcuts(independent[start:end], inserted)
    } else {
      let bytes = self.shared.get_bytes(
        0,
        slot + EDGE_RESULT_HEADER,
        edge_count * EDGE_RESULT_WIDTH,
      )
      for index in 0..<edge_count {
        inserted.push(read_shortcut(bytes, index * EDGE_RESULT_WIDTH))
      }
    }
  }
  true
}

///|
fn spmd_collect_round(
  context : SpmdContractionContext,
  contraction : Contraction,
) -> (Array[@base.NodeID], Array[ContractorEdge]) {
  let independent = contraction.remaining.filter(node => {
    is_node_independent(
      contraction.graph,
      node,
      contraction.node_data.priorities,
    )
  })
  let inserted = []
  if !(context.collect_round(contraction, independent, inserted) catch {
      _ => false
    }) {
    context.barrier.abort()
    context.failed = true
    inserted.clear()
    contraction.collect_shortcuts(independent[:], inserted)
  }
  (independent, inserted)
}

///|
fn spmd_apply_round(
  context : SpmdContractionContext,
  contraction : Contraction,
  independent : Array[@base.NodeID],
  inserted : Array[ContractorEdge],
) -> Unit raise @base.Exception {
  let offset = SPMD_HEADER_BYTES.to_int64() +
    independent.length().to_int64() * 4L
  let required = offset +
    inserted.length().to_int64() * EDGE_RESULT_WIDTH.to_int64()
  let synced = if required > context.capacity.to_int64() {
    false
  } else {
    try {
      context.publish(
        SPMD_APPLY,
        contraction.graph_index,
        independent[:],
        inserted.length(),
      )
      let bytes = FixedArray::make(
        inserted.length() * EDGE_RESULT_WIDTH,
        b'\x00',
      )
      for index, edge in inserted {
        write_shortcut(bytes, index * EDGE_RESULT_WIDTH, edge)
      }
      context.shared.set_bytes(0, offset.to_int(), Bytes::from_array(bytes[:]))
      context.barrier.wait()
    } catch {
      _ => false
    }
  }
  // Always commit locally. A failed worker can only affect its own graph.
  contraction.apply_round(independent, inserted)
  if !synced || !context.barrier.wait() {
    context.barrier.abort()
    context.failed = true
  }
}

///|
fn spmd_publish_compact(
  context : SpmdContractionContext,
  contraction_index : Int32,
) -> Bool {
  let synced = try {
    context.publish(SPMD_COMPACT, contraction_index, [], 0)
    context.barrier.wait() && context.barrier.wait()
  } catch {
    _ => false
  }
  if !synced {
    context.barrier.abort()
  }
  synced
}

///|
fn spmd_stop(context : SpmdContractionContext) -> Bool raise {
  context.write(0, SPMD_STOP)
  context.barrier.wait()
}

///|
fn spmd_contraction_worker_loop(
  worker : Int32,
  context : SpmdContractionContext,
  after_replay : (Int32) -> Unit,
) -> Unit raise {
  while context.barrier.wait() {
    let command = context.read(0)
    if command == SPMD_STOP {
      return
    }
    let contraction = context.contractions[context.read(4)]
    let count = context.read(8)
    match command {
      SPMD_PRIORITIES =>
        context.calculate_priorities(contraction, count, worker)
      SPMD_COLLECT => context.collect_shortcuts(contraction, count, worker)
      SPMD_APPLY => {
        let independent = Array::makei(count, index => context.node_at(index))
        let edge_count = context.read(12)
        let bytes = context.shared.get_bytes(
          0,
          SPMD_HEADER_BYTES + count * 4,
          edge_count * EDGE_RESULT_WIDTH,
        )
        let inserted = Array::makei(edge_count, index => {
          read_shortcut(bytes, index * EDGE_RESULT_WIDTH)
        })
        contraction.apply_round(independent, inserted, report_progress=false)
        after_replay(worker)
      }
      SPMD_COMPACT => contraction.graph.compact()
      _ => raise @base.exception("invalid SPMD contraction command")
    }
    if !context.barrier.wait() {
      return
    }
  }
}
