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
  let timer = @platform.Timer::start()
  let internal_state = RecursiveBisectionState::new(graph)
  let components = internal_state.pre_partition_with_scc(small_component_size)
  let frontier : Array[BisectionTask] = []
  for index in 0..<(components.length() - 1) {
    if components[index].number_of_nodes() > 0 {
      frontier.push({
        view: components[index],
        depth: internal_state.scc_depth().reinterpret_as_int(),
      })
    }
  }
  let prepare_ms = @platform.Timer::stop(timer).msec()
  let schedule_metrics = process_bisection_frontier(
    graph, internal_state, frontier, worker_count, maximum_cell_size, balance, boundary_factor,
    num_optimizing_cuts,
  )
  schedule_metrics.prepare_ms = prepare_ms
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
  frontier_tasks : Int32
  mut cuts : Int32
  worker_ms : Array[Double]
  mut tail_ms : Double
  mut fallback_rounds : Int32
  mut injected_failures : Int32
}

///|
priv struct SharedBisectionQueue {
  identifier : Int32
  address : Int64
  mutex_size : Int32
}

///|
priv struct ParallelCutBatch {
  cuts : Array[MinCut]
  worker_ms : Array[Double]
  elapsed_ms : Double
}

///|
fn SharedBisectionQueue::new() -> Self raise {
  let mutex_size = @sys.shm_sync_size()
  let identifier = @sys.sysv_shmget(0, mutex_size.to_int64() + 4L, true)
  let address = @sys.sysv_shmat(identifier, false) catch {
    error => {
      ignore(@sys.sysv_shm_remove(identifier))
      raise error
    }
  }
  @sys.shm_mutex_init(address) catch {
    error => {
      @sys.sysv_shmdt(address) catch {
        _ => ()
      }
      ignore(@sys.sysv_shm_remove(identifier) catch { _ => false })
      raise error
    }
  }
  { identifier, address, mutex_size, }
}

///|
fn SharedBisectionQueue::close(self : SharedBisectionQueue) -> Unit {
  @sys.sysv_shmdt(self.address) catch {
    _ => ()
  }
  ignore(@sys.sysv_shm_remove(self.identifier) catch { _ => false })
}

///|
fn SharedBisectionQueue::claim(self : SharedBisectionQueue) -> Int32 raise {
  @sys.shm_mutex_lock(self.address)
  let bytes = Bytes::make(4, 0)
  @sys.shm_read(self.address + self.mutex_size.to_int64(), 0, bytes, 4)
  let next = bytes[0].to_int() |
    (bytes[1].to_int() << 8) |
    (bytes[2].to_int() << 16) |
    (bytes[3].to_int() << 24)
  let value = if next < 0 { -1 } else { next }
  if next >= 0 {
    let next_bytes = Bytes::from_array([
      ((next + 1) & 255).to_byte(),
      (((next + 1) >> 8) & 255).to_byte(),
      (((next + 1) >> 16) & 255).to_byte(),
      (((next + 1) >> 24) & 255).to_byte(),
    ])
    @sys.shm_write(self.address + self.mutex_size.to_int64(), 0, next_bytes, 4)
  }
  @sys.shm_mutex_unlock(self.address)
  value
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
) -> RecursiveBisectionMetrics {
  let metrics : RecursiveBisectionMetrics = {
    prepare_ms: 0.0,
    frontier_tasks: frontier.length(),
    cuts: 0,
    worker_ms: Array::make(workers.max(1), 0.0),
    tail_ms: 0.0,
    fallback_rounds: 0,
    injected_failures: 0,
  }
  let mut current = frontier
  let mut round = 0
  while !current.is_empty() {
    let worker_count = @sys.spmd_worker_count(
      workers.min(current.length()).max(1),
    )
    let offsets = Array::make(current.length() + 1, 0)
    for index, task in current {
      offsets[index + 1] = offsets[index] + task.view.number_of_nodes()
    }
    let output = Some(
      @sys.ForkJoinBuffer::new(
        current.length() + offsets[current.length()] + worker_count,
        8,
      ),
    ) catch {
      _ => None
    }
    let queue = if worker_count > 1 && output is Some(_) {
      Some(SharedBisectionQueue::new()) catch {
        _ => None
      }
    } else {
      None
    }
    let parallel = worker_count > 1 && output is Some(_) && queue is Some(_)
    let next : Array[BisectionTask] = []
    let mut processed_round = false
    if parallel {
      let shared = output.unwrap()
      let task_queue = queue.unwrap()
      let batch_timer = @platform.Timer::start()
      let succeeded = try {
        ignore(
          @sys.spmd_run(worker_count, (worker, _barrier) => {
            let worker_timer = @platform.Timer::start()
            if fail_round == Some(round) && worker == 0 {
              raise @base.exception(
                "injected recursive bisection worker failure",
              )
            }
            for ;; {
              let index = task_queue.claim()
              if index < 0 || index >= current.length() {
                break
              }
              let task = current[index]
              let cut = compute_inertial_flow_cut(
                task.view,
                num_optimizing_cuts,
                balance,
                boundary_factor,
                workers=1,
              )
              shared.set_int(index, cut.num_nodes_source)
              shared.set_int(index, cut.num_edges, offset=4)
              for flag_index, flag in cut.flags {
                shared.set_int(
                  current.length() + offsets[index] + flag_index,
                  if flag {
                    1
                  } else {
                    0
                  },
                )
              }
            }
            shared.set_int(
              current.length() + offsets[current.length()] + worker,
              @platform.Timer::stop(worker_timer).usec().to_int(),
            )
          }),
        )
        true
      } catch {
        _ => false
      }
      if !succeeded && fail_round == Some(round) {
        metrics.injected_failures += 1
      }
      task_queue.close()
      let batch_ms = @platform.Timer::stop(batch_timer).msec()
      let batch = if succeeded {
        try {
          let cuts = Array::makei(current.length(), index => {
            let task = current[index]
            let flags = Array::makei(task.view.number_of_nodes(), flag_index => {
              shared.get_int(current.length() + offsets[index] + flag_index) !=
              0
            })
            {
              num_nodes_source: shared.get_int(index),
              num_edges: shared.get_int(index, offset=4),
              flags,
            }
          })
          let worker_ms = Array::makei(worker_count, worker => {
            shared
            .get_int(current.length() + offsets[current.length()] + worker)
            .to_double() /
            1000.0
          })
          Some({ cuts, worker_ms, elapsed_ms: batch_ms, })
        } catch {
          _ => None
        }
      } else {
        None
      }
      if batch is Some(batch) {
        let mut maximum_worker_ms = 0.0
        for worker, elapsed in batch.worker_ms {
          metrics.worker_ms[worker] += elapsed
          maximum_worker_ms = maximum_worker_ms.max(elapsed)
        }
        metrics.tail_ms += (batch.elapsed_ms - maximum_worker_ms).max(0.0)
        for index, task in current {
          let center = state.apply_bisection(
            task.view.begin(),
            task.view.end(),
            task.depth,
            batch.cuts[index].flags[:],
          )
          metrics.cuts += 1
          if task.depth + 1 < 32 {
            let left = BisectionGraphView::new_range(
              graph,
              task.view.begin(),
              center,
            )
            let right = BisectionGraphView::new_range(
              graph,
              center,
              task.view.end(),
            )
            if left.number_of_nodes() >= maximum_cell_size {
              next.push({ view: left, depth: task.depth + 1, })
            }
            if right.number_of_nodes() >= maximum_cell_size {
              next.push({ view: right, depth: task.depth + 1, })
            }
          }
        }
        processed_round = true
      }
      shared.close() catch {
        _ => ()
      }
    }
    if !processed_round {
      metrics.fallback_rounds += 1
      for task in current {
        let cut_timer = @platform.Timer::start()
        let cut = compute_inertial_flow_cut(
          task.view,
          num_optimizing_cuts,
          balance,
          boundary_factor,
          workers=1,
        )
        metrics.worker_ms[0] += @platform.Timer::stop(cut_timer).msec()
        let center = state.apply_bisection(
          task.view.begin(),
          task.view.end(),
          task.depth,
          cut.flags[:],
        )
        metrics.cuts += 1
        if task.depth + 1 < 32 {
          let left = BisectionGraphView::new_range(
            graph,
            task.view.begin(),
            center,
          )
          let right = BisectionGraphView::new_range(
            graph,
            center,
            task.view.end(),
          )
          if left.number_of_nodes() >= maximum_cell_size {
            next.push({ view: left, depth: task.depth + 1, })
          }
          if right.number_of_nodes() >= maximum_cell_size {
            next.push({ view: right, depth: task.depth + 1, })
          }
        }
      }
    }
    current = next
    round += 1
  }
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
    cuts += bisect_recursive_component_serial(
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
    cuts += bisect_recursive_component_serial(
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
