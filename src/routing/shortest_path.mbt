// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/shortest_path.hpp, src/engine/routing_algorithms/shortest_path.cpp, include/engine/routing_algorithms/shortest_path_impl.hpp

///|
priv struct ShortestPathState {
  target_index : Int32
  target_reverse : Bool
  source : @engine_types.PhantomNode
  route : @engine_types.InternalRouteResult
  node_count : Int32
}

///|
fn append_shortest_path_leg(
  route : @engine_types.InternalRouteResult,
  leg : @engine_types.InternalRouteResult,
) -> Unit {
  route.shortest_path_weight = route.shortest_path_weight +
    leg.shortest_path_weight
  route.unpacked_path_segments.push(leg.unpacked_path_segments[0])
  route.leg_endpoints.push(leg.leg_endpoints[0])
  route.source_traversed_in_reverse.push(leg.source_traversed_in_reverse[0])
  route.target_traversed_in_reverse.push(leg.target_traversed_in_reverse[0])
}

///|
fn phantom_for_target_direction(
  phantom : @engine_types.PhantomNode,
  reverse : Bool,
) -> @engine_types.PhantomNode {
  {
    ..phantom,
    is_valid_forward_target: !reverse && phantom.is_valid_forward_target,
    is_valid_reverse_target: reverse && phantom.is_valid_reverse_target,
  }
}

///|
fn phantom_for_source_direction(
  phantom : @engine_types.PhantomNode,
  reverse : Bool,
) -> @engine_types.PhantomNode {
  {
    ..phantom,
    is_valid_forward_source: !reverse && phantom.is_valid_forward_source,
    is_valid_reverse_source: reverse && phantom.is_valid_reverse_source,
  }
}

///|
fn add_shortest_path_state(
  states : Array[ShortestPathState],
  candidate : ShortestPathState,
) -> Unit {
  for index in 0..<states.length() {
    let current = states[index]
    if current.target_index == candidate.target_index &&
      current.target_reverse == candidate.target_reverse {
      if candidate.route.shortest_path_weight <
        current.route.shortest_path_weight ||
        (
          candidate.route.shortest_path_weight ==
          current.route.shortest_path_weight &&
          candidate.node_count < current.node_count
        ) {
        states[index] = candidate
      }
      return
    }
  }
  states.push(candidate)
}

///|
fn shortest_path_search(
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  continue_straight_at_waypoint : Bool?,
  continue_straight_default : Bool,
  search_leg : (@engine_types.PhantomNode, @engine_types.PhantomNode) -> (
    @engine_types.InternalRouteResult,
    Int32,
  ) raise @base.Exception,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  if waypoint_candidates.length() < 2 {
    return @engine_types.InternalRouteResult::new()
  }
  let allow_uturn = !continue_straight_at_waypoint.unwrap_or(
    continue_straight_default,
  )
  if allow_uturn {
    let route = @engine_types.InternalRouteResult::new()
    route.shortest_path_weight = @base.to_alias(0)
    for leg_index in 0..<(waypoint_candidates.length() - 1) {
      let mut best = @engine_types.InternalRouteResult::new()
      for source in waypoint_candidates[leg_index] {
        for target in waypoint_candidates[leg_index + 1] {
          let (candidate, _) = search_leg(source, target)
          if candidate.is_valid() &&
            (
              !best.is_valid() ||
              candidate.shortest_path_weight < best.shortest_path_weight
            ) {
            best = candidate
          }
        }
      }
      if !best.is_valid() {
        return @engine_types.InternalRouteResult::new()
      }
      append_shortest_path_leg(route, best)
    }
    return route
  }

  let states : Array[ShortestPathState] = []
  for source in waypoint_candidates[0] {
    if source.is_valid_forward_source || source.is_valid_reverse_source {
      let route = @engine_types.InternalRouteResult::new()
      route.shortest_path_weight = @base.to_alias(0)
      states.push({
        target_index: -1,
        target_reverse: false,
        source,
        route,
        node_count: 0,
      })
    }
  }

  for leg_index in 0..<(waypoint_candidates.length() - 1) {
    let next_states : Array[ShortestPathState] = []
    for state in states {
      for target_index in 0..<waypoint_candidates[leg_index + 1].length() {
        let target_candidate = waypoint_candidates[leg_index + 1][target_index]
        for reverse in [false, true] {
          let target = phantom_for_target_direction(target_candidate, reverse)
          if !target.is_valid_forward_target && !target.is_valid_reverse_target {
            continue
          }
          let (leg, leg_node_count) = search_leg(state.source, target)
          if !leg.is_valid() {
            continue
          }
          let route = @engine_types.InternalRouteResult::new()
          route.shortest_path_weight = state.route.shortest_path_weight
          for old_leg in state.route.unpacked_path_segments {
            route.unpacked_path_segments.push(old_leg)
          }
          for endpoints in state.route.leg_endpoints {
            route.leg_endpoints.push(endpoints)
          }
          for traversed in state.route.source_traversed_in_reverse {
            route.source_traversed_in_reverse.push(traversed)
          }
          for traversed in state.route.target_traversed_in_reverse {
            route.target_traversed_in_reverse.push(traversed)
          }
          append_shortest_path_leg(route, leg)
          let next_source = phantom_for_source_direction(
            target_candidate, reverse,
          )
          add_shortest_path_state(next_states, {
            target_index,
            target_reverse: reverse,
            source: next_source,
            route,
            node_count: state.node_count + leg_node_count,
          })
        }
      }
    }
    if next_states.is_empty() {
      return @engine_types.InternalRouteResult::new()
    }
    states.clear()
    states.append(next_states[:])
  }

  let mut best = @engine_types.InternalRouteResult::new()
  let mut best_node_count = 0
  for state in states {
    if !best.is_valid() ||
      state.route.shortest_path_weight < best.shortest_path_weight ||
      (
        state.route.shortest_path_weight == best.shortest_path_weight &&
        state.node_count < best_node_count
      ) {
      best = state.route
      best_node_count = state.node_count
    }
  }
  best
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] shortest_path_search_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  continue_straight_at_waypoint : Bool?,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  shortest_path_search(
    waypoint_candidates,
    continue_straight_at_waypoint,
    @engine_datafacade.BaseDataFacade::get_continue_straight_default(facade),
    (source, target) => {
      direct_shortest_path_search_ch_with_node_count(
        engine_working_data,
        facade,
        { source_phantoms: [source], target_phantoms: [target], },
      )
    },
  )
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] shortest_path_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  continue_straight_at_waypoint : Bool?,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  if shortest_path_search_observation.val is Some(probe) {
    return shortest_path_search_mld_observed(
      engine_working_data, facade, waypoint_candidates, continue_straight_at_waypoint,
      probe,
    )
  }
  shortest_path_search_mld_observed(
    engine_working_data,
    facade,
    waypoint_candidates,
    continue_straight_at_waypoint,
    (),
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] shortest_path_search_mld_observed(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  continue_straight_at_waypoint : Bool?,
  probe : Probe,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  let default = facade.get_continue_straight_default()
  if waypoint_candidates.length() >= 3 &&
    continue_straight_at_waypoint.unwrap_or(default) &&
    shortest_path_search_mld_continue(
      engine_working_data, facade, waypoint_candidates, probe,
    )
    is Some(route) {
    return route
  }
  shortest_path_search_mld_pairwise(
    engine_working_data, facade, waypoint_candidates, continue_straight_at_waypoint,
    probe,
  )
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  Probe : ShortestPathSearchProbe,
] shortest_path_search_mld_pairwise(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  continue_straight_at_waypoint : Bool?,
  probe : Probe,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  shortest_path_search(
    waypoint_candidates,
    continue_straight_at_waypoint,
    @engine_datafacade.BaseDataFacade::get_continue_straight_default(facade),
    (source, target) => {
      probe.search(1)
      let (route, count) = direct_shortest_path_search_mld_with_node_count(
        engine_working_data,
        facade,
        { source_phantoms: [source], target_phantoms: [target], },
        on_recursive_search=() => probe.recursive_search(),
        on_step=direction => probe.step(direction),
      )
      if route.is_valid() {
        probe.unpack()
        probe.annotation()
      }
      (route, count)
    },
  )
}
