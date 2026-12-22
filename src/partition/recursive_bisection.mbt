// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/recursive_bisection.hpp, src/partitioner/recursive_bisection.cpp

///|
pub struct RecursiveBisection {
  priv internal_state : RecursiveBisectionState
  priv schedule_metrics : RecursiveBisectionMetrics
}

///|
pub fn RecursiveBisection::new(
  graph : BisectionGraph,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  small_component_size : Int32,
  workers? : Int32,
) -> Self {
  let worker_count = @sys.spmd_worker_count(workers.unwrap_or(1))
  let prepare_timer = @platform.Timer::start()
  let internal_state = RecursiveBisectionState::new(graph)
  let components = internal_state.pre_partition_with_scc(small_component_size)
  let frontier : Array[BisectionTask] = []
  for index in 0..<(components.length() - 1) {
    let component = components[index]
    prepare_bisection_frontier(
      graph,
      internal_state,
      component,
      internal_state.scc_depth().reinterpret_as_int(),
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
      worker_count,
      frontier,
    )
  }
  let prepare_ms = @platform.Timer::stop(prepare_timer).msec()
  let schedule_metrics = process_bisection_frontier(
    graph, internal_state, frontier, worker_count, maximum_cell_size, balance, boundary_factor,
    num_optimizing_cuts,
  )
  schedule_metrics.prepare_ms = prepare_ms
  schedule_metrics.frontier_tasks = frontier.length().max(1)
  { internal_state, schedule_metrics, }
}

///|
pub fn RecursiveBisection::bisection_ids(
  self : RecursiveBisection,
) -> ArrayView[@base.BisectionID] {
  self.internal_state.bisection_ids()
}

///|
pub fn RecursiveBisection::scc_depth(self : RecursiveBisection) -> UInt32 {
  self.internal_state.scc_depth()
}

///|
priv struct BisectionTask {
  view : BisectionGraphView
  depth : Int32
}

///|
priv struct RecursiveBisectionMetrics {
  mut prepare_ms : Double
  mut frontier_tasks : Int32
  mut cuts : Int32
  worker_ms : Array[Double]
  tail_ms : Double
  mut fallback_rounds : Int32
  mut injected_failures : Int32
  mut worker_processes : Int32
  mut committed_child_tasks : Int32
  mut parallel_slope_cuts : Int32
}

///|
fn prepare_bisection_frontier(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  component : BisectionGraphView,
  component_depth : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  workers : Int32,
  frontier : Array[BisectionTask],
) -> Unit {
  let target_frontier_size = workers.max(1)
  let pending : Array[BisectionTask] = []
  let maximum_depth = 32
  let (component_cut, slope_workers) = inertial_flow_cut_with_workers(
    component, num_optimizing_cuts, balance, boundary_factor, workers,
  )
  // Report the smallest team that completed any preparation cut.
  state.slope_workers = if state.cuts == 0L {
    slope_workers
  } else {
    state.slope_workers.min(slope_workers)
  }
  let component_center = state.apply_bisection(
    component.begin(),
    component.end(),
    component_depth,
    component_cut.flags[:],
  )
  let next_depth = component_depth + 1
  let component_left = BisectionGraphView::new_range(
    graph,
    component.begin(),
    component_center,
  )
  let component_right = BisectionGraphView::new_range(
    graph,
    component_center,
    component.end(),
  )
  if next_depth >= maximum_depth ||
    component.number_of_nodes() < maximum_cell_size {
    return
  }
  if component_left.number_of_nodes() == component.number_of_nodes() {
    frontier.push({ view: component_left, depth: next_depth, })
  } else if component_right.number_of_nodes() == component.number_of_nodes() {
    frontier.push({ view: component_right, depth: next_depth, })
  } else {
    if component_left.number_of_nodes() >= maximum_cell_size &&
      next_depth < maximum_depth {
      pending.push({ view: component_left, depth: next_depth, })
    }
    if component_right.number_of_nodes() >= maximum_cell_size &&
      next_depth < maximum_depth {
      pending.push({ view: component_right, depth: next_depth, })
    }
  }
  while frontier.length() + pending.length() < target_frontier_size &&
        !pending.is_empty() {
    let task = pending[0]
    ignore(pending.remove(0))
    let (cut, slope_workers) = inertial_flow_cut_with_workers(
      task.view,
      num_optimizing_cuts,
      balance,
      boundary_factor,
      workers,
    )
    state.slope_workers = state.slope_workers.min(slope_workers)
    let center = state.apply_bisection(
      task.view.begin(),
      task.view.end(),
      task.depth,
      cut.flags[:],
    )
    let next_depth = task.depth + 1
    let left = BisectionGraphView::new_range(graph, task.view.begin(), center)
    let right = BisectionGraphView::new_range(graph, center, task.view.end())
    if next_depth >= maximum_depth {
      continue
    }
    if left.number_of_nodes() == task.view.number_of_nodes() {
      frontier.push({ view: left, depth: next_depth, })
    } else if right.number_of_nodes() == task.view.number_of_nodes() {
      frontier.push({ view: right, depth: next_depth, })
    } else {
      if left.number_of_nodes() >= maximum_cell_size &&
        next_depth < maximum_depth {
        pending.push({ view: left, depth: next_depth, })
      }
      if right.number_of_nodes() >= maximum_cell_size &&
        next_depth < maximum_depth {
        pending.push({ view: right, depth: next_depth, })
      }
    }
  }
  for task in pending {
    frontier.push(task)
  }
}

///|
// The header carries three counters.
const SUBTREE_HEADER_BYTES : Int32 = 24

///|
// Original ID, bisection ID, final position, adjacency begin and end, then one target
// for every slot in this node's original range, including removed edges.
const SUBTREE_NODE_BYTES : Int32 = 20

///|
fn subtree_output_offsets(
  frontier : Array[BisectionTask],
  workers : Int32,
) -> FixedArray[Int32] raise {
  let offsets = FixedArray::make(frontier.length() + 1, 0)
  let mut size = workers.to_int64() * 4L
  for index, task in frontier {
    offsets[index] = size.to_int()
    if index % workers != 0 {
      size += SUBTREE_HEADER_BYTES.to_int64()
      for node in task.view.nodes() {
        size += SUBTREE_NODE_BYTES.to_int64() +
          4L * (node.edges_end - node.edges_begin).to_int64()
      }
      guard size <= 2147483647L else {
        raise @base.exception("bisection result exceeds shared buffer capacity")
      }
    }
  }
  offsets[frontier.length()] = size.to_int()
  offsets
}

///|
fn run_child_subtree(
  task : BisectionTask,
  run_task : (BisectionTask) -> Unit,
  state : RecursiveBisectionState,
  size : Int32,
) -> Bytes {
  // Node objects survive stable regrouping. Keep their original order and
  // bounds so the parent can read the same slots, including removed edges.
  let nodes = task.view.nodes().to_owned()
  let begins = FixedArray::makei(nodes.length(), i => nodes[i].edges_begin)
  let ends = FixedArray::makei(nodes.length(), i => nodes[i].edges_end)
  let cuts = state.cuts
  let calls = state.remove_calls
  let copied = state.copied_edges
  run_task(task)
  let bytes = FixedArray::make(size, b'\x00')
  bytes.unsafe_write_uint64_le(0, (state.cuts - cuts).reinterpret_as_uint64())
  bytes.unsafe_write_uint64_le(
    8,
    (state.remove_calls - calls).reinterpret_as_uint64(),
  )
  bytes.unsafe_write_uint64_le(
    16,
    (state.copied_edges - copied).reinterpret_as_uint64(),
  )
  let mut offset = SUBTREE_HEADER_BYTES
  for i, node in nodes {
    bytes.unsafe_write_uint32_le(offset, node.value.original_id)
    bytes.unsafe_write_uint32_le(
      offset + 4,
      state.get_bisection_id(node.value.original_id),
    )
    bytes.unsafe_write_uint32_le(
      offset + 8,
      node.graph_index.reinterpret_as_uint(),
    )
    bytes.unsafe_write_uint32_le(
      offset + 12,
      node.edges_begin.reinterpret_as_uint(),
    )
    bytes.unsafe_write_uint32_le(
      offset + 16,
      node.edges_end.reinterpret_as_uint(),
    )
    offset += SUBTREE_NODE_BYTES
    for slot in begins[i]..<ends[i] {
      bytes.unsafe_write_uint32_le(offset, state.graph.edges[slot].value.target)
      offset += 4
    }
  }
  Bytes::from_array(bytes[:])
}

///|
// Regrouping moves whole nodes. Compaction can only shorten each original
// adjacency range. Check every record before changing even the first node.
fn valid_child_subtree(view : BisectionGraphView, bytes : Bytes) -> Bool {
  guard bytes.length() >= SUBTREE_HEADER_BYTES &&
    bytes.unsafe_read_uint64_le(0).reinterpret_as_int64() > 0L &&
    bytes.unsafe_read_uint64_le(8).reinterpret_as_int64() >= 0L &&
    bytes.unsafe_read_uint64_le(16).reinterpret_as_int64() >= 0L else {
    return false
  }
  let seen_positions = FixedArray::make(view.number_of_nodes(), false)
  let mut offset = SUBTREE_HEADER_BYTES
  for node in view.nodes() {
    guard bytes.length() - offset >= SUBTREE_NODE_BYTES else { return false }
    let original_id = bytes.unsafe_read_uint32_le(offset)
    let position = bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int()
    let first = bytes.unsafe_read_uint32_le(offset + 12).reinterpret_as_int()
    let last = bytes.unsafe_read_uint32_le(offset + 16).reinterpret_as_int()
    guard original_id == node.value.original_id &&
      position >= view.begin() &&
      position < view.end() &&
      !seen_positions[position - view.begin()] &&
      first == node.edges_begin &&
      first >= 0 &&
      first <= last &&
      last <= node.edges_end &&
      node.edges_end <= view.graph.edges.length() else {
      return false
    }
    seen_positions[position - view.begin()] = true
    offset += SUBTREE_NODE_BYTES
    let count = node.edges_end - node.edges_begin
    guard count <= (bytes.length() - offset) / 4 else { return false }
    for _ in 0..<count {
      guard bytes.unsafe_read_uint32_le(offset) <
        view.number_of_nodes().reinterpret_as_uint() else {
        return false
      }
      offset += 4
    }
  }
  offset == bytes.length()
}

///|
fn try_commit_child_subtree(
  task : BisectionTask,
  state : RecursiveBisectionState,
  bytes : Bytes,
) -> Bool {
  guard valid_child_subtree(task.view, bytes) else { return false }
  let graph = state.graph
  state.cuts += bytes.unsafe_read_uint64_le(0).reinterpret_as_int64()
  state.remove_calls += bytes.unsafe_read_uint64_le(8).reinterpret_as_int64()
  state.copied_edges += bytes.unsafe_read_uint64_le(16).reinterpret_as_int64()
  let mut offset = SUBTREE_HEADER_BYTES
  for node in task.view.nodes().to_owned() {
    let old_begin = node.edges_begin
    let old_end = node.edges_end
    state.set_bisection_id(
      node.value.original_id,
      bytes.unsafe_read_uint32_le(offset + 4),
    )
    node.graph_index = bytes
      .unsafe_read_uint32_le(offset + 8)
      .reinterpret_as_int()
    node.edges_begin = bytes
      .unsafe_read_uint32_le(offset + 12)
      .reinterpret_as_int()
    node.edges_end = bytes
      .unsafe_read_uint32_le(offset + 16)
      .reinterpret_as_int()
    graph.nodes[node.graph_index] = node
    offset += SUBTREE_NODE_BYTES
    for slot in old_begin..<old_end {
      let target = bytes.unsafe_read_uint32_le(offset)
      graph.edges[slot] = {
        value: BisectionEdge::new(target~),
        graph_index: slot,
      }
      offset += 4
    }
  }
  true
}

///|
fn process_bisection_frontier(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  frontier : Array[BisectionTask],
  workers : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  fail_round? : Int32,
  run_workers~ : (Int32, (Int32, @sys.SpmdBarrier) -> Unit raise) -> Bool raise = @sys.spmd_run,
) -> RecursiveBisectionMetrics {
  let worker_count = workers.min(frontier.length()).max(1)
  let metrics : RecursiveBisectionMetrics = {
    prepare_ms: 0.0,
    frontier_tasks: frontier.length(),
    cuts: 0,
    worker_ms: Array::make(workers.max(1), 0.0),
    tail_ms: 0.0,
    fallback_rounds: 0,
    injected_failures: 0,
    worker_processes: 1,
    committed_child_tasks: 0,
    parallel_slope_cuts: 0,
  }
  let timer = @platform.Timer::start()
  let run_task = (task : BisectionTask, slope_workers : Int32) => {
    bisect_recursive_component_serial(
      graph,
      state,
      task.view,
      task.depth,
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
      slope_workers,
      metrics,
    )
  }
  if worker_count == 1 {
    for task in frontier {
      run_task(task, workers)
    }
    metrics.worker_ms[0] = @platform.Timer::stop(timer).msec()
    metrics.cuts = state.cuts.to_int()
    return metrics
  }
  let (offsets, output) = try {
    let offsets = subtree_output_offsets(frontier, worker_count)
    (offsets, @sys.ForkJoinBuffer::new(1, offsets[frontier.length()]))
  } catch {
    _ => {
      for task in frontier {
        run_task(task, workers)
      }
      metrics.worker_ms[0] = @platform.Timer::stop(timer).msec()
      metrics.cuts = state.cuts.to_int()
      metrics.fallback_rounds = 1
      return metrics
    }
  }
  // Worker zero runs in the caller and commits its graph updates directly.
  // While the frontier team is live, no worker starts a nested slope team.
  let run_local = (task : BisectionTask) => run_task(task, 1)
  let mut completed_parent_tasks = 0
  let parallel_succeeded = run_workers(worker_count, (worker, _barrier) => {
    output.set_int(0, @sys.shm_process_id(), offset=worker * 4)
    let mut task_index = worker
    while task_index < frontier.length() {
      let task = frontier[task_index]
      if worker == 0 {
        run_local(task)
        completed_parent_tasks += 1
      } else {
        let start = offsets[task_index]
        let size = offsets[task_index + 1] - start
        let bytes = run_child_subtree(task, run_local, state, size)
        output.set_bytes(0, start, bytes)
        // The white-box failure hook runs after one child has produced a
        // complete payload, so fallback can prove that uncommitted child work
        // is retried without importing a partial result.
        if fail_round == Some(1) && worker == 1 {
          raise @base.exception("injected recursive bisection worker failure")
        }
      }
      task_index += worker_count
    }
  }) catch {
    _ => false
  }
  if parallel_succeeded {
    let process_ids : Array[Int32] = []
    for worker in 0..<worker_count {
      let process_id = output.get_int(0, offset=worker * 4) catch { _ => -1 }
      if process_id > 0 && !process_ids.contains(process_id) {
        process_ids.push(process_id)
      }
    }
    metrics.worker_processes = process_ids.length()
    for index, task in frontier {
      if index % worker_count == 0 {
        continue
      }
      // Fetch the entire result before changing this subtree. A failed
      // read leaves its original range intact for a serial retry.
      let start = offsets[index]
      let bytes = output.get_bytes(0, start, offsets[index + 1] - start) catch {
        _ => {
          metrics.fallback_rounds = 1
          run_task(task, workers)
          continue
        }
      }
      if try_commit_child_subtree(task, state, bytes) {
        metrics.committed_child_tasks += 1
      } else {
        metrics.fallback_rounds = 1
        run_task(task, workers)
      }
    }
    output.close() catch {
      _ => ()
    }
    metrics.worker_ms[0] = @platform.Timer::stop(timer).msec()
    metrics.cuts = state.cuts.to_int()
    return metrics
  } else {
    if fail_round == Some(1) {
      metrics.injected_failures = 1
    }
    metrics.fallback_rounds = 1
    for index, task in frontier {
      if index % worker_count != 0 ||
        index / worker_count >= completed_parent_tasks {
        run_task(task, workers)
      }
    }
  }
  output.close() catch {
    _ => ()
  }
  metrics.worker_ms[0] = @platform.Timer::stop(timer).msec()
  metrics.cuts = state.cuts.to_int()
  metrics
}

///|
fn bisect_recursive_component_serial(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  view : BisectionGraphView,
  depth : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  workers : Int32,
  metrics : RecursiveBisectionMetrics,
) -> Unit {
  let (cut, slope_workers) = inertial_flow_cut_with_workers(
    view, num_optimizing_cuts, balance, boundary_factor, workers,
  )
  if slope_workers > 1 {
    metrics.parallel_slope_cuts += 1
  }
  let center = state.apply_bisection(
    view.begin(),
    view.end(),
    depth,
    cut.flags[:],
  )
  let next_depth = depth + 1
  let maximum_depth = 32
  let left = BisectionGraphView::new_range(graph, view.begin(), center)
  let right = BisectionGraphView::new_range(graph, center, view.end())
  if left.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component_serial(
      graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, workers, metrics,
    )
  }
  if right.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component_serial(
      graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, workers, metrics,
    )
  }
}

///|
fn schedule_bisection_tasks(
  frontier : Array[BisectionTask],
  workers : Int32,
) -> Array[Int32] {
  let count = frontier.length()
  let worker_count = workers.min(count).max(1)
  let order = Array::makei(count, index => index)
  order.sort_by((left, right) => {
    let left_size = frontier[left].view.number_of_nodes()
    let right_size = frontier[right].view.number_of_nodes()
    if left_size == right_size {
      left.compare(right)
    } else {
      right_size.compare(left_size)
    }
  })
  let bins : Array[Array[Int32]] = Array::makei(worker_count, _ => [])
  let loads = Array::make(worker_count, 0)
  let capacities = Array::makei(worker_count, worker => {
    count * (worker + 1) / worker_count - count * worker / worker_count
  })
  for task_index in order {
    let mut selected = -1
    for worker in 0..<worker_count {
      if bins[worker].length() >= capacities[worker] {
        continue
      }
      if selected < 0 || loads[worker] < loads[selected] {
        selected = worker
      }
    }
    bins[selected].push(task_index)
    loads[selected] += frontier[task_index].view.number_of_nodes()
  }
  let scheduled : Array[Int32] = []
  for bin in bins {
    for task_index in bin {
      scheduled.push(task_index)
    }
  }
  scheduled
}
