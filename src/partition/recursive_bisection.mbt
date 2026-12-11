// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/recursive_bisection.hpp, src/partitioner/recursive_bisection.cpp

///|
pub struct RecursiveBisection {
  priv graph : BisectionGraph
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
) -> Self {
  let internal_state = RecursiveBisectionState::new(graph)
  let components = internal_state.pre_partition_with_scc(small_component_size)
  for index in 0..<(components.length() - 1) {
    bisect_recursive_component(
      graph,
      internal_state,
      components[index],
      internal_state.scc_depth().reinterpret_as_int(),
      maximum_cell_size,
      balance,
      boundary_factor,
      num_optimizing_cuts,
    )
  }
  { graph, internal_state, }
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
fn bisect_recursive_component(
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
    view, num_optimizing_cuts, balance, boundary_factor,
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
  if left.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component(
      graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts,
    )
  }
  let right = BisectionGraphView::new_range(graph, center, view.end())
  if right.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component(
      graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts,
    )
  }
}
