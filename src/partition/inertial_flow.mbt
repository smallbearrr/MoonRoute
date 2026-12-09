// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/inertial_flow.hpp, src/partitioner/inertial_flow.cpp

///|
fn inertial_flow_terminals(
  view : BisectionGraphView,
  ratio : Double,
  slope : Double,
) -> (SourceSinkNodes, SourceSinkNodes) {
  let nodes = view.nodes()
  let node_count = nodes.length()
  let terminal_count = (ratio * node_count.to_double()).to_int()
  let latitude_weight = 1.0 - slope.abs()
  let projections = FixedArray::makei(node_count, id => {
    let coordinate = nodes[id].value.coordinate
    slope * coordinate.lon.0.to_double() +
    latitude_weight * coordinate.lat.0.to_double()
  })
  let ids = Array::makei(node_count, id => id)
  reorder_first_last(ids, terminal_count, (left, right) => {
    projections[left] < projections[right]
  })
  let sources : SourceSinkNodes = Set([])
  let sinks : SourceSinkNodes = Set([])
  for index in 0..<terminal_count {
    sources.insert(ids[index].reinterpret_as_uint())
  }
  for index in (node_count - terminal_count)..<node_count {
    sinks.insert(ids[index].reinterpret_as_uint())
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
) -> MinCut {
  let node_count = view.number_of_nodes()
  let perfect_balance = node_count / 2
  let allowed_balance = balance * perfect_balance.to_double()
  let mut best : MinCut = { num_nodes_source: 0, num_edges: -1, flags: [], }
  // The initial edge count represents the maximum unsigned size.
  let mut best_score = 0xFFFFFFFFFFFFFFFFUL.to_double()
  let max_flow = DinicMaxFlow::new()
  for round in 0..<num_slopes {
    let slope = -1.0 + round.to_double() * (2.0 / num_slopes.to_double())
    let (sources, sinks) = inertial_flow_terminals(
      view, source_sink_rate, slope,
    )
    let cut = max_flow.call(view, sources, sinks)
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
  best
}
