// MoonRoute infrastructure, no OSRM source.

///|
test "recursive bisection frontier starts each requested worker" {
  let node_count = 16
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[BisectionInputEdge] = []
  for node in 0..<node_count {
    let component = node / 2
    let longitude = component.to_double() * 0.1 + (node % 2).to_double() * 0.01
    coordinates.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(longitude),
        @geo.FloatLatitude(0.0),
      ),
    )
    if node % 2 == 0 {
      edges.push(
        GraphConstructionWrapper::new(
          node.to_uint(),
          BisectionEdge::new(target=(node + 1).to_uint()),
        ),
      )
    } else {
      edges.push(
        GraphConstructionWrapper::new(
          node.to_uint(),
          BisectionEdge::new(target=(node - 1).to_uint()),
        ),
      )
    }
  }
  let graph = make_bisection_graph(coordinates, edges)
  let result = RecursiveBisection::new(graph, 2, 1.1, 0.25, 2, 1, workers=8)
  assert_true(result.schedule_metrics.cuts >= 8)
  assert_eq(result.schedule_metrics.frontier_tasks, 8)
  assert_eq(result.schedule_metrics.worker_ms.length(), 8)
  assert_true(result.schedule_metrics.worker_ms[0] > 0.0)
  assert_frontier_commits(result.schedule_metrics, 8)
}

///|
test "child workers reorder nodes while keeping each original adjacency start" {
  let (expected, _) = serial_frontier_reference()
  let serial = expected.graph
  for workers in [2, 4] {
    let (graph, state, frontier) = recursive_bisection_failure_fixture()
    let child = frontier[1].view
    let nodes = child.nodes().to_owned()
    let begins = nodes.map(node => node.edges_begin)
    let ends = nodes.map(node => node.edges_end)
    let metrics = process_bisection_frontier(
      graph, state, frontier, workers, 8, 1.1, 0.25, 4,
    )
    assert_frontier_commits(metrics, workers)
    assert_true(metrics.committed_child_tasks >= 2)
    let mut reordered = false
    let mut removed = false
    for i, node in nodes {
      let position = node.graph_index
      assert_true(position >= child.begin() && position < child.end())
      assert_true(physical_equal(graph.nodes[position], node))
      assert_eq(
        node.value.original_id,
        serial.nodes[position].value.original_id,
      )
      assert_eq(node.edges_begin, begins[i])
      assert_eq(node.edges_end, serial.nodes[position].edges_end)
      assert_true(
        state.get_bisection_id(node.value.original_id) != node.value.original_id,
      )
      if begins[position - child.begin()] != begins[i] {
        reordered = true
      }
      if node.edges_end < ends[i] {
        removed = true
      }
    }
    assert_true(reordered)
    assert_true(removed)
    assert_frontier_state(state, expected)
  }
}

///|
test "child failure after publishing the entire subtree retries only child work" {
  let workers = @sys.spmd_worker_count(4)
  guard workers > 1 else { return }
  let (expected, counts) = serial_frontier_reference()
  let (graph, state, tasks) = recursive_bisection_failure_fixture()
  assert_eq(tasks.length(), workers)
  let completed = @sys.ForkJoinBuffer::new(workers, 28)
  let mut joined : Bool? = None
  let metrics = process_bisection_frontier(
    graph,
    state,
    tasks,
    workers,
    8,
    1.1,
    0.25,
    4,
    run_workers=(n, callback) => {
      let success = @sys.spmd_run(n, (worker, barrier) => {
        callback(worker, barrier)
        completed.set_int(worker, @sys.shm_process_id())
        completed.set_int64(worker, state.cuts, offset=4)
        completed.set_int64(worker, state.remove_calls, offset=12)
        completed.set_int64(worker, state.copied_edges, offset=20)
        if barrier.wait() && worker == 1 {
          raise @base.exception("child failure after publishing its subtree")
        }
      })
      joined = Some(success)
      success
    },
  )
  assert_eq(joined, Some(false))
  assert_eq(completed.get_int(0), @sys.shm_process_id())
  for worker in 0..<workers {
    let pid = completed.get_int(worker)
    assert_true(pid > 0)
    if worker > 0 {
      assert_true(pid != @sys.shm_process_id())
    }
    assert_eq(
      (
        completed.get_int64(worker, offset=4),
        completed.get_int64(worker, offset=12),
        completed.get_int64(worker, offset=20),
      ),
      counts[worker],
    )
  }
  completed.close()
  assert_eq(metrics.committed_child_tasks, 0)
  assert_eq(metrics.fallback_rounds, 1)
  assert_eq(metrics.parallel_slope_cuts.to_int64(), expected.cuts - counts[0].0)
  assert_frontier_state(state, expected)
}
