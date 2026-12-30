// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/direct_shortest_path.hpp, src/engine/routing_algorithms/direct_shortest_path.cpp

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] direct_shortest_path_search_ch_with_node_count(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
) -> (@engine_types.InternalRouteResult, Int32) raise @base.Exception {
  @engine_types.CHSearchEngineData::initialize_or_clear_first_thread_local_storage(
    engine_working_data,
    @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(facade).to_int(),
  )
  let forward_heap = engine_working_data.forward_heap_1.unwrap()
  let reverse_heap = engine_working_data.reverse_heap_1.unwrap()
  forward_heap.clear()
  reverse_heap.clear()
  insert_candidate_nodes_in_heaps(
    forward_heap, reverse_heap, endpoint_candidates,
  )
  let packed_leg : Array[@base.NodeID] = []
  let weight = search_ch(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    packed_leg,
    get_force_step_nodes(endpoint_candidates)[:],
  )
  let nodes = []
  let edges : Array[@base.EdgeID] = []
  if !packed_leg.is_empty() {
    nodes.push(packed_leg[0])
    unpack_path_ch_with_callback(facade, packed_leg[:], (first, second, edge) => {
      @base.assertion(
        first == nodes[nodes.length() - 1],
        "Unpacked path is discontinuous",
      )
      nodes.push(second)
      edges.push(edge)
    })
  }
  (
    extract_route(facade, weight, endpoint_candidates, nodes[:], edges[:]),
    packed_leg.length(),
  )
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] direct_shortest_path_search_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  let (route, _) = direct_shortest_path_search_ch_with_node_count(
    engine_working_data, facade, endpoint_candidates,
  )
  route
}

///|
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] direct_shortest_path_search_mld_with_node_count(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
  on_recursive_search~ : () -> Unit = () => (),
  on_step~ : (Bool) -> Unit = _ => (),
) -> (@engine_types.InternalRouteResult, Int32) raise @base.Exception {
  let nodes_number = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
    facade,
  ).to_int()
  let border_nodes_number = (@engine_datafacade.MLDAlgorithmDataFacade::get_max_border_node_id(
    facade,
  ) +
  1).to_int()
  @engine_types.MLDSearchEngineData::initialize_or_clear_first_thread_local_storage(
    engine_working_data, nodes_number, border_nodes_number,
  )
  @engine_types.MLDSearchEngineData::initialize_unpacking_cache(
    engine_working_data,
    nodes_number,
    @engine_datafacade.AlgorithmDataFacade::get_number_of_edges(facade).to_int(),
  )
  let forward_heap = engine_working_data.forward_heap_1.unwrap()
  let reverse_heap = engine_working_data.reverse_heap_1.unwrap()
  insert_candidate_nodes_in_heaps(
    forward_heap, reverse_heap, endpoint_candidates,
  )
  let path = search_mld_with_recursive_observer(
    engine_working_data,
    facade,
    forward_heap,
    reverse_heap,
    get_force_step_nodes(endpoint_candidates)[:],
    @base.invalid_edge_weight,
    EndpointCandidates(endpoint_candidates),
    on_recursive_search,
    on_step~,
  )
  (
    extract_route_mld(
      facade,
      path.weight,
      endpoint_candidates,
      path.nodes[:],
      path.edges[:],
    ),
    path.nodes.length(),
  )
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] direct_shortest_path_search_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  endpoint_candidates : @engine_types.PhantomEndpointCandidates,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  let (route, _) = direct_shortest_path_search_mld_with_node_count(
    engine_working_data, facade, endpoint_candidates,
  )
  route
}
