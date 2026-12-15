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
  reorder_first_last(scratch.ids, terminal_count, (left, right) => {
    scratch.projections[left] < scratch.projections[right]
  })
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
  let node_count = view.number_of_nodes()
  let perfect_balance = node_count / 2
  let allowed_balance = balance * perfect_balance.to_double()
  let mut best : MinCut = { num_nodes_source: 0, num_edges: -1, flags: [], }
  // The initial edge count represents the maximum unsigned size.
  let mut best_score = 0xFFFFFFFFFFFFFFFFUL.to_double()
  let worker_count = workers.unwrap_or(1).min(num_slopes)
  let stride = 8 + node_count * 4
  let shared = if worker_count > 1 && num_slopes > 1 {
    Some(
      @sys.ForkJoinBuffer::new(num_slopes, stride) catch {
        _ =>
          return compute_inertial_flow_cut(
            view, num_slopes, balance, source_sink_rate,
          )
      },
    )
  } else {
    None
  }
  let mut parallel = false
  if shared is Some(output) {
    parallel = @sys.spmd_run(worker_count, (worker, _barrier) => {
      let start = num_slopes * worker / worker_count
      let end = num_slopes * (worker + 1) / worker_count
      let scratch = InertialFlowScratch::new(node_count)
      for round in start..<end {
        let slope = -1.0 + round.to_double() * (2.0 / num_slopes.to_double())
        let cut = inertial_cut_for_slope(view, source_sink_rate, slope, scratch)
        output.set_int(round, cut.num_nodes_source)
        output.set_int(round, cut.num_edges, offset=4)
        for index, flag in cut.flags {
          output.set_int(round, if flag { 1 } else { 0 }, offset=8 + index * 4)
        }
      }
    }) catch {
      _ => false
    }
  }
  let sequential_scratch = InertialFlowScratch::new(node_count)
  for round in 0..<num_slopes {
    let slope = -1.0 + round.to_double() * (2.0 / num_slopes.to_double())
    let cut = if parallel && shared is Some(output) {
      try {
        let num_nodes_source = output.get_int(round)
        let num_edges = output.get_int(round, offset=4)
        let flags = Array::make(node_count, false)
        for index in 0..<node_count {
          flags[index] = output.get_int(round, offset=8 + index * 4) != 0
        }
        { num_nodes_source, num_edges, flags, }
      } catch {
        _ =>
          inertial_cut_for_slope(
            view, source_sink_rate, slope, sequential_scratch,
          )
      }
    } else {
      inertial_cut_for_slope(view, source_sink_rate, slope, sequential_scratch)
    }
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
  if shared is Some(output) {
    output.close() catch {
      _ => ()
    }
  }
  best
}

///|
fn inertial_cut_for_slope(
  view : BisectionGraphView,
  source_sink_rate : Double,
  slope : Double,
  scratch : InertialFlowScratch,
) -> MinCut {
  let (sources, sinks) = inertial_flow_terminals(
    view, source_sink_rate, slope, scratch,
  )
  dinic_call_with_workspace(view, sources, sinks, scratch.flow)
}
