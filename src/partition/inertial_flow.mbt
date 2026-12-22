// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/inertial_flow.hpp, src/partitioner/inertial_flow.cpp

///|
priv struct InertialFlowScratch {
  projections : FixedArray[Double]
  ids : Array[Int32]
  sources : SourceSinkNodes
  sinks : SourceSinkNodes
  flow : DinicWorkspace
}

///|
fn InertialFlowScratch::new(node_count : Int32) -> Self {
  {
    projections: FixedArray::make(node_count, 0.0),
    ids: Array::makei(node_count, id => id),
    sources: SourceSinkNodes::new(node_count),
    sinks: SourceSinkNodes::new(node_count),
    flow: DinicWorkspace::new(node_count),
  }
}

///|
fn inertial_reorder_ids(
  ids : Array[Int32],
  count : Int32,
  projections : FixedArray[Double],
) -> Unit {
  let length = ids.length()
  if count == 0 || length < 2 {
    return
  }
  // Keep the pivot and swap order of reorder_first_last for tied projections.
  inertial_select_nth(ids, projections, 0, length, count - 1)
  inertial_select_nth(ids, projections, count, length, length - count)
}

///|
fn inertial_select_nth(
  ids : Array[Int32],
  projections : FixedArray[Double],
  start : Int32,
  end : Int32,
  target : Int32,
) -> Unit {
  let mut lower = start
  let mut upper = end
  while lower < upper {
    let pivot = projections[ids[lower + (upper - lower) / 2]]
    let mut less_end = lower
    let mut scan = lower
    let mut greater_start = upper
    while scan < greater_start {
      let value = projections[ids[scan]]
      if value < pivot {
        let displaced = ids[less_end]
        ids[less_end] = ids[scan]
        ids[scan] = displaced
        less_end += 1
        scan += 1
      } else if pivot < value {
        greater_start -= 1
        let displaced = ids[greater_start]
        ids[greater_start] = ids[scan]
        ids[scan] = displaced
      } else {
        scan += 1
      }
    }
    if target < less_end {
      upper = less_end
    } else if target >= greater_start {
      lower = greater_start
    } else {
      return
    }
  }
}

///|
fn inertial_flow_terminals(
  view : BisectionGraphView,
  ratio : Double,
  slope : Double,
  scratch : InertialFlowScratch,
) -> (SourceSinkNodes, SourceSinkNodes) {
  let nodes = view.nodes()
  let node_count = nodes.length()
  let terminal_count = (ratio * node_count.to_double()).to_int()
  let latitude_weight = 1.0 - slope.abs()
  for id in 0..<node_count {
    let coordinate = nodes[id].value.coordinate
    scratch.projections[id] = slope * coordinate.lon.0.to_double() +
      latitude_weight * coordinate.lat.0.to_double()
    scratch.ids[id] = id
  }
  inertial_reorder_ids(scratch.ids, terminal_count, scratch.projections)
  let sources = scratch.sources
  let sinks = scratch.sinks
  sources.clear()
  sinks.clear()
  for index in 0..<terminal_count {
    sources.insert(scratch.ids[index].reinterpret_as_uint())
  }
  for index in (node_count - terminal_count)..<node_count {
    sinks.insert(scratch.ids[index].reinterpret_as_uint())
  }
  (sources, sinks)
}

///|
/// Evaluates cuts along evenly spaced slopes. The terminal rate must select
/// disjoint groups, and the returned flags are indexed within the view.
pub fn compute_inertial_flow_cut(
  view : BisectionGraphView,
  num_slopes : Int32,
  balance : Double,
  source_sink_rate : Double,
  workers? : Int32,
) -> MinCut {
  inertial_flow_cut_with_workers(
    view,
    num_slopes,
    balance,
    source_sink_rate,
    workers.unwrap_or(1),
  ).0
}

///|
// A successful parallel reduction consumed results from every nonempty slope chunk.
fn inertial_flow_cut_with_workers(
  view : BisectionGraphView,
  num_slopes : Int32,
  balance : Double,
  source_sink_rate : Double,
  workers : Int32,
) -> (MinCut, Int32) {
  let node_count = view.number_of_nodes()
  let perfect_balance = node_count / 2
  let allowed_balance = balance * perfect_balance.to_double()
  let mut best : MinCut = { num_nodes_source: 0, num_edges: -1, flags: [], }
  // The initial edge count represents the maximum unsigned size.
  let mut best_score = 0xFFFFFFFFFFFFFFFFUL.to_double()
  let worker_count = workers.min(num_slopes).max(1)
  let stride = 8 + node_count
  let shared = if worker_count > 1 && num_slopes > 1 {
    Some(
      @sys.ForkJoinBuffer::new(num_slopes, stride) catch {
        _ =>
          return inertial_flow_cut_with_workers(
            view, num_slopes, balance, source_sink_rate, 1,
          )
      },
    )
  } else {
    None
  }
  // All slopes (including a serial retry) see the same immutable adjacency.
  // The next bisection builds its own snapshot after the graph is remapped.
  let index = DinicIndex::new(view)
  let mut parallel = false
  if shared is Some(output) {
    parallel = @sys.spmd_run(worker_count, (worker, _barrier) => {
      let start = num_slopes * worker / worker_count
      let end = num_slopes * (worker + 1) / worker_count
      let scratch = InertialFlowScratch::new(node_count)
      for round in start..<end {
        let slope = -1.0 + round.to_double() * (2.0 / num_slopes.to_double())
        let cut = inertial_cut_for_slope(
          view, index, source_sink_rate, slope, scratch,
        )
        output.set_int(round, cut.num_nodes_source)
        output.set_int(round, cut.num_edges, offset=4)
        let flags = Array::make(node_count, b'\x00')
        for index, flag in cut.flags {
          flags[index] = if flag { b'\x01' } else { b'\x00' }
        }
        output.set_bytes(round, 8, Bytes::from_array(flags[:]))
      }
    }) catch {
      _ => false
    }
  }
  let mut parallel_best : MinCut? = None
  if parallel && shared is Some(output) {
    parallel_best = try {
      let mut best_round = -1
      let mut best_num_nodes_source = 0
      let mut best_num_edges = -1
      for round in 0..<num_slopes {
        let num_nodes_source = output.get_int(round)
        let num_edges = output.get_int(round, offset=4)
        let bigger_side = num_nodes_source.max(node_count - num_nodes_source)
        let cut_balance = if bigger_side.to_double() > allowed_balance {
          bigger_side.to_double() / allowed_balance
        } else {
          1.0
        }
        let edges = num_edges.to_double()
        if edges * cut_balance < best_score ||
          (
            num_edges == best_num_edges &&
            (perfect_balance - num_nodes_source).abs() <
            (perfect_balance - best_num_nodes_source).abs()
          ) {
          // The retained balance weight is integral. The candidate uses its full weight.
          best_score = edges * cut_balance.to_int().to_double()
          best_round = round
          best_num_nodes_source = num_nodes_source
          best_num_edges = num_edges
        }
      }
      if best_round < 0 {
        Some(best)
      } else {
        let flags = output.get_bytes(best_round, 8, node_count)
        Some({
          num_nodes_source: best_num_nodes_source,
          num_edges: best_num_edges,
          flags: Array::makei(node_count, index => flags[index] != b'\x00'),
        })
      }
    } catch {
      _ => None
    }
  }
  if parallel_best is Some(cut) {
    best = cut
  } else {
    let sequential_scratch = InertialFlowScratch::new(node_count)
    best_score = 0xFFFFFFFFFFFFFFFFUL.to_double()
    best = { num_nodes_source: 0, num_edges: -1, flags: [], }
    for round in 0..<num_slopes {
      let slope = -1.0 + round.to_double() * (2.0 / num_slopes.to_double())
      let cut = inertial_cut_for_slope(
        view, index, source_sink_rate, slope, sequential_scratch,
      )
      let bigger_side = cut.num_nodes_source.max(
        node_count - cut.num_nodes_source,
      )
      let cut_balance = if bigger_side.to_double() > allowed_balance {
        bigger_side.to_double() / allowed_balance
      } else {
        1.0
      }
      let edges = cut.num_edges.to_double()
      if edges * cut_balance < best_score ||
        (
          cut.num_edges == best.num_edges &&
          (perfect_balance - cut.num_nodes_source).abs() <
          (perfect_balance - best.num_nodes_source).abs()
        ) {
        // The retained balance weight is integral. The candidate uses its full weight.
        best_score = edges * cut_balance.to_int().to_double()
        best = cut
      }
    }
  }
  if shared is Some(output) {
    output.close() catch {
      _ => ()
    }
  }
  (best, if parallel_best is Some(_) { worker_count } else { 1 })
}

///|
fn inertial_cut_for_slope(
  view : BisectionGraphView,
  index : DinicIndex,
  source_sink_rate : Double,
  slope : Double,
  scratch : InertialFlowScratch,
) -> MinCut {
  let (sources, sinks) = inertial_flow_terminals(
    view, source_sink_rate, slope, scratch,
  )
  dinic_run(index, sources, sinks, scratch.flow, false)
}
