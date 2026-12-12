// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms.hpp

///|
pub(open) trait RoutingAlgorithmsInterface {
  fn alternative_path_search(
    Self,
    endpoint_candidates : @engine_types.PhantomEndpointCandidates,
    number_of_alternatives : UInt32,
  ) -> @engine_types.InternalManyRoutesResult raise @base.Exception
  fn shortest_path_search(
    Self,
    waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
    continue_straight_at_waypoint : Bool?,
  ) -> @engine_types.InternalRouteResult raise @base.Exception
  fn direct_shortest_path_search(
    Self,
    endpoint_candidates : @engine_types.PhantomEndpointCandidates,
  ) -> @engine_types.InternalRouteResult raise @base.Exception
  fn many_to_many_search(
    Self,
    candidates_list : ArrayView[@engine_types.PhantomNodeCandidates],
    source_indices : ArrayView[Int32],
    target_indices : ArrayView[Int32],
    calculate_distance : Bool,
  ) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) raise @base.Exception
  fn map_matching(
    Self,
    candidates_list : CandidateLists,
    trace_coordinates : ArrayView[@geo.Coordinate],
    trace_timestamps : ArrayView[UInt32],
    trace_gps_precision : ArrayView[Double?],
    allow_splitting : Bool,
  ) -> SubMatchingList raise @base.Exception
  fn get_tile_turns(
    Self,
    edges : ArrayView[RTreeLeaf],
    sorted_edge_indexes : ArrayView[Int32],
  ) -> Array[TurnData] raise
  fn get_facade(Self) -> @engine_datafacade.DataFacadeBase raise @base.Exception
  fn has_alternative_path_search(Self) -> Bool
  fn has_shortest_path_search(Self) -> Bool
  fn has_direct_shortest_path_search(Self) -> Bool
  fn has_map_matching(Self) -> Bool
  fn has_many_to_many_search(Self) -> Bool
  fn supports_distance_annotation_type(Self) -> Bool
  fn has_get_tile_turns(Self) -> Bool
  fn has_exclude_flags(Self) -> Bool
  fn is_valid(Self) -> Bool
}

///|
priv enum RoutingBackend {
  CH(
    @engine_types.CHSearchEngineData,
    @engine_datafacade.DataFacade[
      @engine_datafacade.ContiguousInternalMemoryCHAlgorithmDataFacade,
    ],
  )
  MLD(
    @engine_types.MLDSearchEngineData,
    @engine_datafacade.DataFacade[
      @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
    ],
  )
}

///|
/// Wraps the selected routing algorithm for a request.
pub struct RoutingAlgorithms {
  priv algorithm : @engine_types.Algorithm
  priv backend : RoutingBackend?
}

///|
let ch_routing_algorithm : @engine_types.Algorithm = @engine_types.algorithms()
  .iter()
  .find_first(algorithm => algorithm is CH)
  .unwrap()

///|
let mld_routing_algorithm : @engine_types.Algorithm = @engine_types.algorithms()
  .iter()
  .find_first(algorithm => algorithm is MLD)
  .unwrap()

///|
pub fn RoutingAlgorithms::new_ch(
  heaps : @engine_types.CHSearchEngineData,
  facade : @engine_datafacade.DataFacade[
    @engine_datafacade.ContiguousInternalMemoryCHAlgorithmDataFacade,
  ]?,
) -> RoutingAlgorithms {
  {
    algorithm: ch_routing_algorithm,
    backend: facade.map(facade => CH(heaps, facade)),
  }
}

///|
pub fn RoutingAlgorithms::new_mld(
  heaps : @engine_types.MLDSearchEngineData,
  facade : @engine_datafacade.DataFacade[
    @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
  ]?,
) -> RoutingAlgorithms {
  {
    algorithm: mld_routing_algorithm,
    backend: facade.map(facade => MLD(heaps, facade)),
  }
}

///|
fn RoutingAlgorithms::require_backend(
  self : RoutingAlgorithms,
) -> RoutingBackend raise @base.Exception {
  guard self.backend is Some(backend) else {
    raise @base.exception("Routing data facade is unavailable")
  }
  backend
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn alternative_path_search(
  self,
  endpoint_candidates,
  number_of_alternatives,
) {
  match self.require_backend() {
    CH(heaps, facade) =>
      alternative_path_search_ch(
        heaps, facade, endpoint_candidates, number_of_alternatives,
      )
    MLD(heaps, facade) =>
      alternative_path_search_mld(
        heaps, facade, endpoint_candidates, number_of_alternatives,
      )
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn shortest_path_search(
  self,
  waypoint_candidates,
  continue_straight_at_waypoint,
) {
  match self.require_backend() {
    CH(heaps, facade) =>
      shortest_path_search_ch(
        heaps, facade, waypoint_candidates, continue_straight_at_waypoint,
      )
    MLD(heaps, facade) =>
      shortest_path_search_mld(
        heaps, facade, waypoint_candidates, continue_straight_at_waypoint,
      )
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn direct_shortest_path_search(
  self,
  endpoint_candidates,
) {
  match self.require_backend() {
    CH(heaps, facade) =>
      direct_shortest_path_search_ch(heaps, facade, endpoint_candidates)
    MLD(heaps, facade) =>
      direct_shortest_path_search_mld(heaps, facade, endpoint_candidates)
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn many_to_many_search(
  self,
  candidates_list,
  source_indices,
  target_indices,
  calculate_distance,
) {
  guard !candidates_list.is_empty() else {
    raise @base.exception(
      "Many-to-many search requires at least one candidate list",
    )
  }
  let source_indices = if source_indices.is_empty() {
    Array::makei(candidates_list.length(), index => index)[:]
  } else {
    source_indices
  }
  let target_indices = if target_indices.is_empty() {
    Array::makei(candidates_list.length(), index => index)[:]
  } else {
    target_indices
  }
  match self.require_backend() {
    CH(heaps, facade) =>
      many_to_many_search_ch(
        heaps, facade, candidates_list, source_indices, target_indices, calculate_distance,
      )
    MLD(heaps, facade) =>
      many_to_many_search_mld(
        heaps, facade, candidates_list, source_indices, target_indices, calculate_distance,
      )
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn map_matching(
  self,
  candidates_list,
  trace_coordinates,
  trace_timestamps,
  trace_gps_precision,
  allow_splitting,
) {
  match self.require_backend() {
    CH(heaps, facade) =>
      map_matching_ch(
        heaps, facade, candidates_list, trace_coordinates, trace_timestamps, trace_gps_precision,
        allow_splitting,
      )
    MLD(heaps, facade) =>
      map_matching_mld(
        heaps, facade, candidates_list, trace_coordinates, trace_timestamps, trace_gps_precision,
        allow_splitting,
      )
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn get_tile_turns(
  self,
  edges,
  sorted_edge_indexes,
) {
  match self.require_backend() {
    CH(_, facade) => get_tile_turns_ch(facade, edges, sorted_edge_indexes)
    MLD(_, facade) => get_tile_turns_mld(facade, edges, sorted_edge_indexes)
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn get_facade(
  self,
) {
  match self.require_backend() {
    CH(_, facade) => facade.base
    MLD(_, facade) => facade.base
  }
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_alternative_path_search(
  self,
) {
  @engine_types.has_alternative_path_search(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_shortest_path_search(
  self,
) {
  @engine_types.has_shortest_path_search(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_direct_shortest_path_search(
  self,
) {
  @engine_types.has_direct_shortest_path_search(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_map_matching(
  self,
) {
  @engine_types.has_map_matching(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_many_to_many_search(
  self,
) {
  @engine_types.has_many_to_many_search(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn supports_distance_annotation_type(
  self,
) {
  @engine_types.supports_distance_annotation_type(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_get_tile_turns(
  self,
) {
  @engine_types.has_get_tile_turns(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn has_exclude_flags(
  self,
) {
  @engine_types.has_exclude_flags(self.algorithm)
}

///|
pub impl RoutingAlgorithmsInterface for RoutingAlgorithms with fn is_valid(self) {
  self.backend is Some(_)
}

///|
pub extend RoutingAlgorithms with RoutingAlgorithmsInterface::{
  alternative_path_search,
  shortest_path_search,
  direct_shortest_path_search,
  many_to_many_search,
  map_matching,
  get_tile_turns,
  get_facade,
  has_alternative_path_search,
  has_shortest_path_search,
  has_direct_shortest_path_search,
  has_map_matching,
  has_many_to_many_search,
  supports_distance_annotation_type,
  has_get_tile_turns,
  has_exclude_flags,
  is_valid,
}
