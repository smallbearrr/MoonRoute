// MoonRoute infrastructure, no OSRM source.

///|
test "recursive bisection static and level schedules agree on uneven components" {
  let sizes = [2048, 1024, 512, 256, 128, 64, 32, 16]
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[BisectionInputEdge] = []
  let mut component_start = 0
  for component_size in sizes {
    for local_node in 0..<component_size {
      let node = component_start + local_node
      coordinates.push(
        @geo.Coordinate::from_floating(
          @geo.FloatLongitude(
            component_start.to_double() * 0.01 + local_node.to_double() * 0.0001,
          ),
          @geo.FloatLatitude((component_size % 17).to_double() * 0.001),
        ),
      )
      let next = component_start + (local_node + 1) % component_size
      edges.push(
        GraphConstructionWrapper::new(
          node.reinterpret_as_uint(),
          BisectionEdge::new(target=next.reinterpret_as_uint()),
        ),
      )
      edges.push(
        GraphConstructionWrapper::new(
          next.reinterpret_as_uint(),
          BisectionEdge::new(target=node.reinterpret_as_uint()),
        ),
      )
      let chord = component_start +
        (local_node + component_size / 3) % component_size
      if chord != node {
        edges.push(
          GraphConstructionWrapper::new(
            node.reinterpret_as_uint(),
            BisectionEdge::new(target=chord.reinterpret_as_uint()),
          ),
        )
        edges.push(
          GraphConstructionWrapper::new(
            chord.reinterpret_as_uint(),
            BisectionEdge::new(target=node.reinterpret_as_uint()),
          ),
        )
      }
    }
    component_start += component_size
  }
  edges.sort_by((left, right) => left.source.compare(right.source))
  let reference_graph = make_bisection_graph(coordinates, edges)
  let reference = RecursiveBisectionState::new(reference_graph)
  let components = reference.pre_partition_with_scc(1)
  // Traverse breadth first with full compaction, independently of the worker frontier.
  let tasks : Array[BisectionTask] = []
  for index in 0..<(components.length() - 1) {
    tasks.push({
      view: components[index],
      depth: reference.scc_depth().reinterpret_as_int(),
    })
  }
  let mut cursor = 0
  while cursor < tasks.length() {
    let { view, depth, } = tasks[cursor]
    cursor += 1
    let cut = compute_inertial_flow_cut(view, 4, 1.1, 0.25)
    let center = reference_bisection(
      reference_graph,
      reference,
      view.begin(),
      view.end(),
      depth,
      cut.flags[:],
    )
    for (begin, end) in [(view.begin(), center), (center, view.end())] {
      if end - begin >= 256 && depth + 1 < 32 {
        tasks.push({
          view: BisectionGraphView::new_range(reference_graph, begin, end),
          depth: depth + 1,
        })
      }
    }
  }
  assert_true(tasks.length() > sizes.length())
  assert_eq(tasks.length(), 25)
  let ids = reference.bisection_ids()
  let levels = [256, 512, 1024, 2048]
  let (expected, counts) = bisection_to_partition(ids, levels[:])
  for round in 0..<3 {
    for workers in [1, 2, 4, 12] {
      let static_graph = make_bisection_graph(coordinates, edges)
      let static_start = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
      let static_timer = @platform.Timer::start()
      let (static_ids, static_stats) = recursive_bisection_static_schedule(
        static_graph, 256, 1.1, 0.25, 4, 1, workers, false,
      )
      let static_elapsed = @platform.Timer::stop(static_timer).msec()
      let static_cpu = @sys.spmd_cpu_time_microseconds().unwrap_or(0L) -
        static_start
      let production_graph = make_bisection_graph(coordinates, edges)
      let production_start = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
      let production_timer = @platform.Timer::start()
      let production = RecursiveBisection::new(
        production_graph,
        256,
        1.1,
        0.25,
        4,
        1,
        workers~,
      )
      let production_elapsed = @platform.Timer::stop(production_timer).msec()
      let production_cpu = @sys.spmd_cpu_time_microseconds().unwrap_or(0L) -
        production_start
      let state = production.internal_state
      assert_eq(state.slope_workers, @sys.spmd_worker_count(workers).min(4))
      assert_frontier_commits(production.schedule_metrics, workers)
      assert_eq(state.cuts, reference.cuts)
      assert_eq(production.scc_depth(), reference.scc_depth())
      assert_eq(production.bisection_ids().to_owned(), ids.to_owned())
      assert_eq(
        bisection_to_partition(production.bisection_ids(), levels[:]),
        (expected, counts),
      )
      assert_bisection_graph_eq(production_graph, reference_graph)
      println(
        "uneven round=\{round} workers=\{workers} static_cpu_us=\{static_cpu} production_cpu_us=\{production_cpu} calls=\{state.remove_calls} copied=\{state.copied_edges} full_calls=\{reference.remove_calls} full_copied=\{reference.copied_edges}",
      )
      assert_eq(production.bisection_ids().to_owned(), static_ids)
      assert_eq(
        production.schedule_metrics.cuts,
        static_stats.prepare_cuts + static_stats.subtree_cuts,
      )
      assert_true(production.schedule_metrics.frontier_tasks > 0)
      println(
        "recursive schedule round=\{round} workers=\{workers} nodes=\{coordinates.length()} components=\{sizes.length()} static_ms=\{static_elapsed} static_frontier=\{static_stats.frontier_size} static_prepare_ms=\{static_stats.prepare_ms} static_prepare_cuts=\{static_stats.prepare_cuts} static_subtree_ms=\{static_stats.subtree_ms} static_subtree_cuts=\{static_stats.subtree_cuts} static_worker_ms=\{static_stats.worker_ms} static_tail_ms=\{static_stats.tail_ms} production_ms=\{production_elapsed} production_frontier=\{production.schedule_metrics.frontier_tasks} production_prepare_ms=\{production.schedule_metrics.prepare_ms} production_cuts=\{production.schedule_metrics.cuts} production_worker_ms=\{production.schedule_metrics.worker_ms} production_tail_ms=\{production.schedule_metrics.tail_ms}",
      )
    }
  }
}

///|
fn serial_frontier_reference() -> (
  RecursiveBisectionState,
  Array[(Int64, Int64, Int64)],
) {
  let (graph, state, tasks) = recursive_bisection_failure_fixture()
  let counts = []
  for task in tasks {
    let before = (state.cuts, state.remove_calls, state.copied_edges)
    ignore(
      recursive_bisection_serial_subtree(
        graph,
        state,
        task.view,
        task.depth,
        8,
        1.1,
        0.25,
        4,
      ),
    )
    counts.push(
      (
        state.cuts - before.0,
        state.remove_calls - before.1,
        state.copied_edges - before.2,
      ),
    )
  }
  (state, counts)
}

///|
fn assert_frontier_state(
  state : RecursiveBisectionState,
  expected : RecursiveBisectionState,
) -> Unit raise {
  assert_eq(state.ids, expected.ids)
  assert_eq(state.cuts, expected.cuts)
  assert_eq(state.remove_calls, expected.remove_calls)
  assert_eq(state.copied_edges, expected.copied_edges)
  assert_bisection_graph_eq(state.graph, expected.graph)
}

///|
test "frontier retries missing child records and failed launches without repeating parent cuts" {
  let (expected, counts) = serial_frontier_reference()
  for
    scenario in ["launch failure", "parent completed", "missing child records"] {
    let (graph, state, tasks) = recursive_bisection_failure_fixture()
    let mut attempts = 0
    let metrics = process_bisection_frontier(
      graph,
      state,
      tasks,
      2,
      8,
      1.1,
      0.25,
      4,
      run_workers=(_, callback) => {
        attempts += 1
        if scenario == "launch failure" {
          return false
        }
        ignore(@sys.spmd_run(1, callback))
        if scenario == "parent completed" {
          raise @base.exception("worker failed after parent committed")
        }
        true
      },
    )
    assert_eq(attempts, 1)
    assert_eq(metrics.fallback_rounds, 1)
    assert_eq(metrics.committed_child_tasks, 0)
    if @sys.spmd_worker_count(2) > 1 {
      let parent_cuts = if scenario == "launch failure" {
        0L
      } else {
        counts[0].0 + counts[2].0
      }
      assert_eq(
        metrics.parallel_slope_cuts.to_int64(),
        expected.cuts - parent_cuts,
      )
    }
    assert_frontier_state(state, expected)
  }
}

///|
test "a lone nonshrinking frontier uses the slope team through depth 31" {
  let size = 4096
  let coordinates = Array::makei(size, i => {
    metrics_partition_test_coordinate(i, 0, 0.001)
  })
  let edges : Array[BisectionInputEdge] = []
  for i in 0..<size {
    metrics_push_partition_test_edge(edges, i, (i + 1) % size)
    metrics_push_partition_test_edge(edges, i, (i + size - 1) % size)
  }
  let serial = make_bisection_graph(coordinates, edges)
  let (ids, stats) = recursive_bisection_static_schedule(
    serial, 128, 1.1, 0.0, 4, 1, 1, false,
  )
  assert_eq(stats.prepare_cuts + stats.subtree_cuts, 31)
  for workers in [1, 4] {
    let graph = make_bisection_graph(coordinates, edges)
    let result = RecursiveBisection::new(graph, 128, 1.1, 0.0, 4, 1, workers~)
    let metrics = result.schedule_metrics
    let team = @sys.spmd_worker_count(workers)
    assert_eq(metrics.frontier_tasks, 1)
    assert_eq(metrics.cuts, 31)
    assert_eq(result.internal_state.slope_workers, team)
    assert_eq(metrics.parallel_slope_cuts, if team > 1 { 30 } else { 0 })
    assert_eq(result.internal_state.remove_calls, 0L)
    assert_eq(result.internal_state.copied_edges, 0L)
    assert_eq(result.bisection_ids().to_owned(), ids)
    assert_bisection_graph_eq(graph, serial)
  }
}

///|
test "nonpositive slope worker requests agree with a single worker and the default" {
  let (_, _, tasks) = recursive_bisection_failure_fixture()
  let view = tasks[1].view
  for slopes in [4, 0] {
    let expected = compute_inertial_flow_cut(view, slopes, 1.1, 0.25)
    if slopes == 0 {
      assert_eq(expected.num_nodes_source, 0)
      assert_eq(expected.num_edges, -1)
      assert_true(expected.flags.is_empty())
    } else {
      assert_eq(expected.flags.length(), view.number_of_nodes())
      assert_true(expected.num_edges > 0)
    }
    for workers in [0, -3, 1] {
      let cut = compute_inertial_flow_cut(view, slopes, 1.1, 0.25, workers~)
      assert_eq(cut.num_nodes_source, expected.num_nodes_source)
      assert_eq(cut.num_edges, expected.num_edges)
      assert_eq(cut.flags, expected.flags)
    }
  }
}

///|
fn assert_frontier_commits(
  metrics : RecursiveBisectionMetrics,
  workers : Int32,
) -> Unit raise {
  let tasks = metrics.frontier_tasks
  let team = @sys.spmd_worker_count(workers).min(tasks).max(1)
  assert_eq(metrics.worker_processes, team)
  assert_eq(metrics.fallback_rounds, 0)
  assert_eq(metrics.committed_child_tasks, tasks - (tasks + team - 1) / team)
  if team > 1 {
    assert_eq(metrics.parallel_slope_cuts, 0)
  }
}

///|
test "recursive bisection retries only an uncommitted level after worker failure" {
  let (reference_graph, reference_state, reference_frontier) = recursive_bisection_failure_fixture()
  let reference_metrics = process_bisection_frontier(
    reference_graph, reference_state, reference_frontier, 4, 8, 1.1, 0.25, 4,
  )

  let (failed_graph, failed_state, failed_frontier) = recursive_bisection_failure_fixture()
  let failed_metrics = process_bisection_frontier(
    failed_graph,
    failed_state,
    failed_frontier,
    4,
    8,
    1.1,
    0.25,
    4,
    fail_round=1,
  )

  assert_eq(reference_frontier.length(), 4)
  assert_true(failed_metrics.fallback_rounds > 0)
  if @sys.spmd_worker_count(4) > 1 {
    assert_eq(failed_metrics.injected_failures, 1)
  }
  assert_eq(failed_metrics.cuts, reference_metrics.cuts)
  assert_eq(
    failed_state.bisection_ids().to_owned(),
    reference_state.bisection_ids().to_owned(),
  )
}

///|
fn recursive_bisection_failure_fixture() -> (
  BisectionGraph,
  RecursiveBisectionState,
  Array[BisectionTask],
) {
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[BisectionInputEdge] = []
  let component_count = 4
  let component_size = 64
  for component in 0..<component_count {
    let start = component * component_size
    for local_node in 0..<component_size {
      let node = start + local_node
      coordinates.push(
        @geo.Coordinate::from_floating(
          @geo.FloatLongitude(
            component.to_double() + local_node.to_double() * 0.01,
          ),
          @geo.FloatLatitude((local_node % 9).to_double() * 0.01),
        ),
      )
      let next = start + (local_node + 1) % component_size
      let chord = start + (local_node + component_size / 3) % component_size
      edges.push(
        GraphConstructionWrapper::new(
          node.reinterpret_as_uint(),
          BisectionEdge::new(target=next.reinterpret_as_uint()),
        ),
      )
      edges.push(
        GraphConstructionWrapper::new(
          next.reinterpret_as_uint(),
          BisectionEdge::new(target=node.reinterpret_as_uint()),
        ),
      )
      if chord != node {
        edges.push(
          GraphConstructionWrapper::new(
            node.reinterpret_as_uint(),
            BisectionEdge::new(target=chord.reinterpret_as_uint()),
          ),
        )
        edges.push(
          GraphConstructionWrapper::new(
            chord.reinterpret_as_uint(),
            BisectionEdge::new(target=node.reinterpret_as_uint()),
          ),
        )
      }
    }
  }
  edges.sort_by((left, right) => left.source.compare(right.source))
  let graph = make_bisection_graph(coordinates, edges)
  let state = RecursiveBisectionState::new(graph)
  let components = state.pre_partition_with_scc(1)
  let frontier : Array[BisectionTask] = []
  for index in 0..<(components.length() - 1) {
    if components[index].number_of_nodes() > 0 {
      frontier.push({
        view: components[index],
        depth: state.scc_depth().reinterpret_as_int(),
      })
    }
  }
  (graph, state, frontier)
}

///|
fn recursive_bisection_static_schedule(
  graph : BisectionGraph,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  small_component_size : Int32,
  workers : Int32,
  lpt : Bool,
) -> (Array[@base.BisectionID], StaticScheduleMetrics) raise {
  let state = RecursiveBisectionState::new(graph)
  let components = state.pre_partition_with_scc(small_component_size)
  let frontier : Array[BisectionTask] = []
  let prepare_timer = @platform.Timer::start()
  let mut prepare_cuts = 0
  for index in 0..<(components.length() - 1) {
    prepare_cuts += schedule_test_prepare_frontier(
      graph,
      state,
      components[index],
      state.scc_depth().reinterpret_as_int(),
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
      workers,
      frontier,
    )
  }
  let prepare_ms = @platform.Timer::stop(prepare_timer).msec()
  let subtree_timer = @platform.Timer::start()
  let (subtree_cuts, worker_ms, tail_ms) = recursive_bisection_static_workers(
    graph, state, frontier, workers, maximum_cell_size, balance, boundary_factor,
    num_optimizing_cuts, lpt,
  )
  let subtree_ms = @platform.Timer::stop(subtree_timer).msec()
  (
    state.bisection_ids().to_owned(),
    {
      frontier_size: frontier.length(),
      prepare_cuts,
      prepare_ms,
      subtree_cuts,
      subtree_ms,
      worker_ms,
      tail_ms,
    },
  )
}

///|
fn schedule_test_prepare_frontier(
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
) -> Int32 {
  let target = workers.max(1)
  let pending : Array[BisectionTask] = []
  let cut = compute_inertial_flow_cut(
    component,
    num_optimizing_cuts,
    balance,
    boundary_factor,
    workers~,
  )
  let center = state.apply_bisection(
    component.begin(),
    component.end(),
    component_depth,
    cut.flags[:],
  )
  let mut cuts = 1
  let depth = component_depth + 1
  let left = BisectionGraphView::new_range(graph, component.begin(), center)
  let right = BisectionGraphView::new_range(graph, center, component.end())
  if depth >= 32 || component.number_of_nodes() < maximum_cell_size {
    return cuts
  }
  if left.number_of_nodes() >= maximum_cell_size {
    pending.push({ view: left, depth, })
  }
  if right.number_of_nodes() >= maximum_cell_size {
    pending.push({ view: right, depth, })
  }
  while frontier.length() + pending.length() < target && !pending.is_empty() {
    let task = pending[0]
    ignore(pending.remove(0))
    cuts += schedule_test_prepare_frontier(
      graph,
      state,
      task.view,
      task.depth,
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
      workers,
      frontier,
    )
  }
  for task in pending {
    frontier.push(task)
  }
  cuts
}

///|
priv struct StaticScheduleMetrics {
  frontier_size : Int32
  prepare_cuts : Int32
  prepare_ms : Double
  subtree_cuts : Int32
  subtree_ms : Double
  worker_ms : Array[Double]
  tail_ms : Double
}

///|
fn recursive_bisection_static_workers(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  frontier : Array[BisectionTask],
  workers : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
  lpt : Bool,
) -> (Int32, Array[Double], Double) raise {
  let node_count = graph.number_of_nodes()
  let worker_count = @sys.spmd_worker_count(workers.min(frontier.length()))
  let output = @sys.ForkJoinBuffer::new(node_count + worker_count * 2, 4)
  let task_order = if lpt {
    schedule_bisection_tasks(frontier, worker_count)
  } else {
    Array::makei(frontier.length(), index => index)
  }
  let task_owner = Array::make(frontier.length(), 0)
  for worker in 0..<worker_count {
    if lpt {
      let start = frontier.length() * worker / worker_count
      let end = frontier.length() * (worker + 1) / worker_count
      for position in start..<end {
        task_owner[task_order[position]] = worker
      }
    } else {
      let mut task_index = worker
      while task_index < frontier.length() {
        task_owner[task_index] = worker
        task_index += worker_count
      }
    }
  }
  let wall_timer = @platform.Timer::start()
  let succeeded = @sys.spmd_run(worker_count, (worker, _barrier) => {
    let worker_timer = @platform.Timer::start()
    let mut cuts = 0
    let mut position = if lpt {
      frontier.length() * worker / worker_count
    } else {
      worker
    }
    let position_end = if lpt {
      frontier.length() * (worker + 1) / worker_count
    } else {
      frontier.length()
    }
    while position < position_end {
      let task_index = task_order[position]
      let task = frontier[task_index]
      cuts += recursive_bisection_serial_subtree(
        graph,
        state,
        task.view,
        task.depth,
        maximum_cell_size,
        balance,
        boundary_factor,
        num_optimizing_cuts,
      )
      if worker != 0 {
        for node in task.view.nodes() {
          let original_id = node.value.original_id
          output.set_int(
            original_id.reinterpret_as_int(),
            state.get_bisection_id(original_id).reinterpret_as_int(),
          )
        }
      }
      position += if lpt { 1 } else { worker_count }
    }
    output.set_int(
      node_count + worker,
      @platform.Timer::stop(worker_timer).usec().to_int(),
    )
    output.set_int(node_count + worker_count + worker, cuts)
  })
  let wall_ms = @platform.Timer::stop(wall_timer).msec()
  let worker_ms = Array::make(worker_count, 0.0)
  let mut subtree_cuts = 0
  let mut max_worker_ms = 0.0
  for worker in 0..<worker_count {
    worker_ms[worker] = output.get_int(node_count + worker).to_double() / 1000.0
    subtree_cuts += output.get_int(node_count + worker_count + worker)
    max_worker_ms = max_worker_ms.max(worker_ms[worker])
  }
  if succeeded {
    for task_index in 0..<frontier.length() {
      if task_owner[task_index] == 0 {
        continue
      }
      for node in frontier[task_index].view.nodes() {
        let original_id = node.value.original_id
        state.set_bisection_id(
          original_id,
          output.get_int(original_id.reinterpret_as_int()).reinterpret_as_uint(),
        )
      }
    }
  } else {
    subtree_cuts = 0
    worker_ms.fill(0.0)
    for task in frontier {
      subtree_cuts += recursive_bisection_serial_subtree(
        graph,
        state,
        task.view,
        task.depth,
        maximum_cell_size,
        balance,
        boundary_factor,
        num_optimizing_cuts,
      )
    }
    worker_ms[0] = wall_ms
    max_worker_ms = wall_ms
  }
  output.close()
  (subtree_cuts, worker_ms, (wall_ms - max_worker_ms).max(0.0))
}

///|
fn recursive_bisection_serial_subtree(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  view : BisectionGraphView,
  depth : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
) -> Int32 {
  let cut = compute_inertial_flow_cut(
    view,
    num_optimizing_cuts,
    balance,
    boundary_factor,
    workers=1,
  )
  let center = state.apply_bisection(
    view.begin(),
    view.end(),
    depth,
    cut.flags[:],
  )
  if depth + 1 >= 32 {
    return 1
  }
  let left = BisectionGraphView::new_range(graph, view.begin(), center)
  let right = BisectionGraphView::new_range(graph, center, view.end())
  let mut cuts = 1
  if left.number_of_nodes() >= maximum_cell_size {
    cuts += recursive_bisection_serial_subtree(
      graph,
      state,
      left,
      depth + 1,
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
    )
  }
  if right.number_of_nodes() >= maximum_cell_size {
    cuts += recursive_bisection_serial_subtree(
      graph,
      state,
      right,
      depth + 1,
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
    )
  }
  cuts
}

///|
fn assert_bisection_graph_eq(
  actual : BisectionGraph,
  expected : BisectionGraph,
) -> Unit raise {
  assert_eq(actual.nodes.length(), expected.nodes.length())
  for index, node in actual.nodes {
    let other = expected.nodes[index]
    assert_eq(node.graph_index, other.graph_index)
    assert_eq(node.value.original_id, other.value.original_id)
    assert_eq(node.value.coordinate, other.value.coordinate)
    assert_eq(node.edges_begin, other.edges_begin)
    assert_eq(node.edges_end, other.edges_end)
  }
  assert_eq(actual.edges.length(), expected.edges.length())
  for index, edge in actual.edges {
    assert_eq(edge.graph_index, expected.edges[index].graph_index)
    assert_eq(edge.value.target, expected.edges[index].value.target)
  }
}

///|
test "child snapshot validates the whole permutation and original adjacency ranges before commit" {
  for crossing in [false, true] {
    let (child, child_state, tasks) = recursive_bisection_failure_fixture()
    let task = tasks[1]
    let offsets = subtree_output_offsets(tasks, 2)
    let flags = Array::makei(task.view.number_of_nodes(), i => {
      !crossing || i % 4 < 2
    })
    let snapshot = run_child_subtree(
      task,
      t => {
        ignore(
          child_state.apply_bisection(
            t.view.begin(),
            t.view.end(),
            t.depth,
            flags[:],
          ),
        )
      },
      child_state,
      offsets[2] - offsets[1],
    )
    let (graph, state, frontier) = recursive_bisection_failure_fixture()
    let (original, original_state, _) = recursive_bisection_failure_fixture()
    let view = frontier[1].view
    let last = graph.nodes[view.end() - 1]
    let record = snapshot.length() -
      SUBTREE_NODE_BYTES -
      4 * (last.edges_end - last.edges_begin)
    assert_eq(
      snapshot.unsafe_read_uint32_le(record + 12),
      last.edges_begin.reinterpret_as_uint(),
    )
    assert_eq(snapshot.unsafe_read_uint32_le(record), last.value.original_id)
    assert_eq(
      snapshot.unsafe_read_uint32_le(record + 4),
      child_state.get_bisection_id(last.value.original_id),
    )
    assert_true(
      snapshot.unsafe_read_uint32_le(record + 4) != last.value.original_id,
    )
    let duplicate = snapshot.unsafe_read_uint32_le(SUBTREE_HEADER_BYTES + 8)
    // Corrupt the last record after a valid prefix. No earlier IDs, nodes,
    // slots or counters may have been applied when a retry starts.
    let invalid = [
      snapshot[:snapshot.length() - 1].to_owned(),
      snapshot + b"\x00",
    ]
    for
      (field, value) in [
        (0, view.nodes()[0].value.original_id),
        (0, last.value.original_id + 1U),
        (8, duplicate),
        (8, view.end().reinterpret_as_uint()),
        (8, (view.begin() - 1).reinterpret_as_uint()),
        (12, (last.edges_begin - 1).reinterpret_as_uint()),
        (16, (last.edges_begin - 1).reinterpret_as_uint()),
        (16, (last.edges_end + 1).reinterpret_as_uint()),
        (SUBTREE_NODE_BYTES, view.number_of_nodes().reinterpret_as_uint()),
      ] {
      let damaged = snapshot.to_fixedarray()
      damaged.unsafe_write_uint32_le(record + field, value)
      invalid.push(Bytes::from_array(damaged[:]))
    }
    for bytes in invalid {
      assert_false(try_commit_child_subtree(frontier[1], state, bytes))
      assert_eq(state.ids, original_state.ids)
      assert_eq(state.cuts, 0L)
      assert_eq(state.remove_calls, 0L)
      assert_eq(state.copied_edges, 0L)
      assert_bisection_graph_eq(graph, original)
    }
    assert_true(try_commit_child_subtree(frontier[1], state, snapshot))
    assert_eq(state.ids, child_state.ids)
    assert_eq(state.cuts, 1L)
    assert_eq(state.remove_calls > 0L, crossing)
    assert_eq(state.copied_edges, child_state.copied_edges)
    assert_bisection_graph_eq(graph, child)
  }
}

///|
// Build the static frontier in FIFO order, then finish each independent
// subtree locally with unconditional stable compaction.
fn sparse_static_reference(
  graph : BisectionGraph,
  workers : Int32,
) -> (RecursiveBisectionState, Int32) {
  let state = RecursiveBisectionState::new(graph)
  let components = state.pre_partition_with_scc(1)
  let frontier : Array[BisectionTask] = []
  let split = (task : BisectionTask, pending : Array[BisectionTask]) => {
    let { view, depth, } = task
    let cut = compute_inertial_flow_cut(view, 12, 1.2, 0.25)
    let center = reference_bisection(
      graph,
      state,
      view.begin(),
      view.end(),
      depth,
      cut.flags[:],
    )
    for (first, last) in [(view.begin(), center), (center, view.end())] {
      if last - first >= 128 && depth + 1 < 32 {
        pending.push({
          view: BisectionGraphView::new_range(graph, first, last),
          depth: depth + 1,
        })
      }
    }
  }
  for index in 0..<(components.length() - 1) {
    let pending = []
    split(
      {
        view: components[index],
        depth: state.scc_depth().reinterpret_as_int(),
      },
      pending,
    )
    while !pending.is_empty() && frontier.length() + pending.length() < workers {
      let first = pending[0]
      ignore(pending.remove(0))
      split(first, pending)
    }
    for task in pending {
      frontier.push(task)
    }
  }
  for task in frontier {
    let stack = [task]
    while stack.pop() is Some(next) {
      split(next, stack)
    }
  }
  (state, frontier.length())
}

///|
test "sparse team uses the full slope and subtree teams and preserves every edge" {
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[BisectionInputEdge] = []
  for size in [32768, 4096, 1024, 16] {
    let start = coordinates.length()
    for i in 0..<size {
      let node = start + i
      coordinates.push(
        @geo.Coordinate::new(
          @geo.FixedLongitude(i * 1000),
          @geo.FixedLatitude(start * 500 + i % 13),
        ),
      )
      if i > 0 {
        metrics_push_partition_test_edge(edges, node, node - 1)
        if i % 7 == 0 {
          metrics_push_partition_test_edge(edges, node, node - 1)
        }
      }
      if i + 1 < size {
        metrics_push_partition_test_edge(edges, node, node + 1)
        if (i + 1) % 7 == 0 {
          metrics_push_partition_test_edge(edges, node, node + 1)
        }
      }
    }
  }
  let levels = [128, 4096, 16384]
  let mut serial_ids : Array[UInt32] = []
  let mut serial_counts = (0L, 0L)
  for workers in [1, 12] {
    let team = @sys.spmd_worker_count(workers)
    let reference_graph = make_bisection_graph(coordinates, edges)
    let (reference, frontier_size) = sparse_static_reference(
      reference_graph, team,
    )
    let ids = reference.bisection_ids().to_owned()
    if workers == 1 {
      serial_ids = ids
    }
    assert_eq(ids, serial_ids)
    assert_true(frontier_size >= team)
    let expected = bisection_to_partition(ids[:], levels[:])
    for round in 0..<3 {
      let graph = make_bisection_graph(coordinates, edges)
      let cpu_start = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
      let timer = @platform.Timer::start()
      let result = RecursiveBisection::new(
        graph,
        128,
        1.2,
        0.25,
        12,
        1,
        workers~,
      )
      let wall = timer.stop().usec()
      let cpu = @sys.spmd_cpu_time_microseconds().unwrap_or(0L) - cpu_start
      let state = result.internal_state
      assert_eq(state.slope_workers, team)
      assert_eq(result.schedule_metrics.frontier_tasks, frontier_size)
      assert_frontier_commits(result.schedule_metrics, workers)
      assert_eq(state.cuts, reference.cuts)
      if workers == 1 && round == 0 {
        serial_counts = (state.remove_calls, state.copied_edges)
      }
      assert_eq((state.remove_calls, state.copied_edges), serial_counts)
      assert_true(
        state.remove_calls > 0L && state.remove_calls < reference.remove_calls,
      )
      assert_true(
        state.copied_edges > 0L && state.copied_edges < reference.copied_edges,
      )
      assert_eq(result.bisection_ids().to_owned(), ids)
      assert_eq(
        bisection_to_partition(result.bisection_ids(), levels[:]),
        expected,
      )
      assert_bisection_graph_eq(graph, reference_graph)
      println(
        "sparse team round=\{round} workers=\{workers} slopes=\{state.slope_workers} processes=\{result.schedule_metrics.worker_processes} full_calls=\{reference.remove_calls} full_copied=\{reference.copied_edges} calls=\{state.remove_calls} copied=\{state.copied_edges} wall_us=\{wall} cpu_us=\{cpu}",
      )
    }
  }
}
