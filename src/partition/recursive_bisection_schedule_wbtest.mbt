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
  for round in 0..<3 {
    for workers in [1, 2, 4, 12] {
      let static_graph = make_bisection_graph(coordinates, edges)
      let static_timer = @platform.Timer::start()
      let (static_ids, static_stats) = recursive_bisection_static_schedule(
        static_graph, 256, 1.1, 0.25, 4, 1, workers, false,
      )
      let static_elapsed = @platform.Timer::stop(static_timer).msec()
      let production_graph = make_bisection_graph(coordinates, edges)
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
