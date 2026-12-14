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
  workers? : Int32,
) -> Self {
  let worker_count = workers.unwrap_or(1)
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
      worker_count,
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
  workers : Int32,
) -> Unit {
  let cut = compute_inertial_flow_cut(
    view,
    num_optimizing_cuts,
    balance,
    boundary_factor,
    workers~,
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
  if workers > 1 &&
    left.number_of_nodes() >= maximum_cell_size &&
    right.number_of_nodes() >= maximum_cell_size &&
    next_depth < maximum_depth {
    let output = @sys.ForkJoinBuffer::new(graph.number_of_nodes(), 4) catch {
      _ => {
        bisect_recursive_component(
          graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
          num_optimizing_cuts, 1,
        )
        bisect_recursive_component(
          graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
          num_optimizing_cuts, 1,
        )
        return
      }
    }
    let child_views = [left, right]
    let parallel_succeeded = try {
      @sys.fork_join(2, output, workers=workers.min(2), (start, end, output) => {
        for child_index in start..<end {
          let child = child_views[child_index]
          bisect_recursive_component(
            graph, state, child, next_depth, maximum_cell_size, balance, boundary_factor,
            num_optimizing_cuts, 1,
          )
          for node in child.nodes() {
            let original_id = node.value.original_id
            output.set_int(
              original_id.reinterpret_as_int(),
              state.get_bisection_id(original_id).reinterpret_as_int(),
            )
          }
        }
      })
      true
    } catch {
      _ => false
    }
    if parallel_succeeded {
      for child in child_views {
        for node in child.nodes() {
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
      return
    }
    output.close() catch {
      _ => ()
    }
    bisect_recursive_component(
      graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, 1,
    )
    bisect_recursive_component(
      graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, 1,
    )
    return
  }
  if left.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component(
      graph, state, left, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, workers,
    )
  }
  if right.number_of_nodes() >= maximum_cell_size && next_depth < maximum_depth {
    bisect_recursive_component(
      graph, state, right, next_depth, maximum_cell_size, balance, boundary_factor,
      num_optimizing_cuts, workers,
    )
  }
}
