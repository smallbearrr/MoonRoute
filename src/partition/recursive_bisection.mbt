// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/recursive_bisection.hpp, src/partitioner/recursive_bisection.cpp

///|
pub struct RecursiveBisection {
  priv internal_state : RecursiveBisectionState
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
  ignore(
    process_bisection_frontier(
      graph, internal_state, frontier, worker_count, maximum_cell_size, balance,
      boundary_factor, num_optimizing_cuts,
    ),
  )
  { internal_state, }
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
  let target_frontier_size = workers.max(1) * 4
  let pending : Array[BisectionTask] = []
  let maximum_depth = 32
  let component_cut = compute_inertial_flow_cut(
    component,
    num_optimizing_cuts,
    balance,
    boundary_factor,
    workers~,
  )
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
    let cut = compute_inertial_flow_cut(
      task.view,
      num_optimizing_cuts,
      balance,
      boundary_factor,
      workers~,
    )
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
fn process_bisection_frontier(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  frontier : Array[BisectionTask],
  workers : Int32,
  maximum_cell_size : Int32,
  balance : Double,
  boundary_factor : Double,
  num_optimizing_cuts : Int32,
) -> Int32 {
  let worker_count = workers.min(frontier.length()).max(1)
  let run_task = (task : BisectionTask) => {
    bisect_recursive_component_serial(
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
  if worker_count == 1 {
    for task in frontier {
      run_task(task)
    }
    return 1
  }
  let output = @sys.ForkJoinBuffer::new(
    graph.number_of_nodes() + worker_count,
    4,
  ) catch {
    _ => {
      for task in frontier {
        run_task(task)
      }
      return 1
    }
  }
  // Worker zero runs in the caller and commits its graph updates directly.
  let mut completed_parent_tasks = 0
  let parallel_succeeded = @sys.spmd_run(worker_count, (worker, _barrier) => {
    output.set_int(graph.number_of_nodes() + worker, @sys.shm_process_id())
    let mut task_index = worker
    while task_index < frontier.length() {
      let task = frontier[task_index]
      run_task(task)
      if worker == 0 {
        completed_parent_tasks += 1
      } else {
        for node in task.view.nodes() {
          let original_id = node.value.original_id
          output.set_int(
            original_id.reinterpret_as_int(),
            state.get_bisection_id(original_id).reinterpret_as_int(),
          )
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
      let process_id = output.get_int(graph.number_of_nodes() + worker) catch {
        _ => -1
      }
      if !process_ids.contains(process_id) {
        process_ids.push(process_id)
      }
    }
    for index, task in frontier {
      if index % worker_count == 0 {
        continue
      }
      for node in task.view.nodes() {
        let original_id = node.value.original_id
        let id = (output.get_int(original_id.reinterpret_as_int()) catch {
          _ => state.get_bisection_id(original_id).reinterpret_as_int()
        }).reinterpret_as_uint()
        state.set_bisection_id(original_id, id)
      }
    }
    output.close() catch {
      _ => ()
    }
    return process_ids.length()
  } else {
    for index, task in frontier {
      if index % worker_count != 0 ||
        index / worker_count >= completed_parent_tasks {
        run_task(task)
      }
    }
  }
  output.close() catch {
    _ => ()
  }
  1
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
) -> Unit {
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
  let next_depth = depth + 1
  let maximum_depth = 32
  let left = BisectionGraphView::new_range(graph, view.begin(), center)
  let right = BisectionGraphView::new_range(graph, center, view.end())
  if left.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component_serial(
      graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts,
    )
  }
  if right.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component_serial(
      graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts,
    )
  }
}
