// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base.hpp, src/engine/routing_algorithms/routing_base.cpp
// Original copyright notice retained below.

///|
pub const FORWARD_DIRECTION : Bool = true

///|
pub const REVERSE_DIRECTION : Bool = false

///|
fn requires_forward_force(
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
) -> Bool {
  source.is_valid_forward_source() &&
  target.is_valid_forward_target() &&
  source.forward_segment_id.id == target.forward_segment_id.id &&
  source.get_forward_weight_plus_offset() >
  target.get_forward_weight_plus_offset()
}

///|
fn requires_backward_force(
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
) -> Bool {
  source.is_valid_reverse_source() &&
  target.is_valid_reverse_target() &&
  source.reverse_segment_id.id == target.reverse_segment_id.id &&
  source.get_reverse_weight_plus_offset() >
  target.get_reverse_weight_plus_offset()
}

///|
pub fn get_forward_force_nodes(
  candidates : @engine_types.PhantomEndpointCandidates,
) -> Array[@base.NodeID] {
  [
    for source in candidates.source_phantoms if candidates.target_phantoms.any(target => {
      requires_forward_force(source, target)
    }) => source.forward_segment_id.id
  ]
}

///|
pub fn get_forward_force_nodes_to_target(
  candidates : @engine_types.PhantomCandidatesToTarget,
) -> Array[@base.NodeID] {
  [
    for source in candidates.source_phantoms if requires_forward_force(
      source,
      candidates.target_phantom,
    ) => source.forward_segment_id.id
  ]
}

///|
pub fn get_backward_force_nodes(
  candidates : @engine_types.PhantomEndpointCandidates,
) -> Array[@base.NodeID] {
  [
    for source in candidates.source_phantoms if candidates.target_phantoms.any(target => {
      requires_backward_force(source, target)
    }) => source.reverse_segment_id.id
  ]
}

///|
pub fn get_backward_force_nodes_to_target(
  candidates : @engine_types.PhantomCandidatesToTarget,
) -> Array[@base.NodeID] {
  [
    for source in candidates.source_phantoms if requires_backward_force(
      source,
      candidates.target_phantom,
    ) => source.reverse_segment_id.id
  ]
}

///|
pub fn get_force_step_nodes(
  candidates : @engine_types.PhantomEndpointCandidates,
) -> Array[@base.NodeID] {
  let nodes = get_forward_force_nodes(candidates)
  for node in get_backward_force_nodes(candidates) {
    nodes.push(node)
  }
  nodes
}

///|
pub fn endpoints_from_candidates(
  candidates : @engine_types.PhantomEndpointCandidates,
  path : ArrayView[@base.NodeID],
) -> @engine_types.PhantomEndpoints raise @base.Exception {
  guard !path.is_empty() else { raise @base.exception("Empty route path") }
  let source_node = path[0]
  let target_node = path[path.length() - 1]
  guard candidates.source_phantoms
    .iter()
    .find_first(source => {
      (
        source.is_valid_forward_source() &&
        source.forward_segment_id.id == source_node
      ) ||
      (
        source.is_valid_reverse_source() &&
        source.reverse_segment_id.id == source_node
      )
    })
    is Some(source) else {
    raise @base.exception("Route path has no matching source candidate")
  }
  guard candidates.target_phantoms
    .iter()
    .find_first(target => {
      (
        target.is_valid_forward_target() &&
        target.forward_segment_id.id == target_node
      ) ||
      (
        target.is_valid_reverse_target() &&
        target.reverse_segment_id.id == target_node
      )
    })
    is Some(target) else {
    raise @base.exception("Route path has no matching target candidate")
  }
  { source_phantom: { ..source, }, target_phantom: { ..target, }, }
}

///|
pub(open) trait HeapParent {
  fn parent(Self) -> @base.NodeID
}

///|
pub impl HeapParent for @engine_types.HeapData with fn parent(self) {
  self.parent
}

///|
pub impl HeapParent for @engine_types.MultiLayerDijkstraHeapData with fn parent(
  self,
) {
  self.parent
}

///|
pub impl HeapParent for @engine_types.MapMatchingMultiLayerDijkstraHeapData with fn parent(
  self,
) {
  self.parent
}

///|
pub impl HeapParent for @engine_types.ManyToManyHeapData with fn parent(self) {
  self.parent
}

///|
pub impl HeapParent for @engine_types.ManyToManyMultiLayerDijkstraHeapData with fn parent(
  self,
) {
  self.parent
}

///|
pub fn[Data : HeapParent, Weight] should_force_step(
  force_nodes : ArrayView[@base.NodeID],
  forward_heap_node : @ds.HeapNode[@base.NodeID, Weight, Data],
  reverse_heap_node : @ds.HeapNode[@base.NodeID, Weight, Data],
) -> Bool {
  HeapParent::parent(forward_heap_node.data) == forward_heap_node.node &&
  HeapParent::parent(reverse_heap_node.data) == reverse_heap_node.node &&
  contains_force_step_node(force_nodes, forward_heap_node.node)
}

///|
fn contains_force_step_node(
  force_nodes : ArrayView[@base.NodeID],
  node : @base.NodeID,
) -> Bool {
  for candidate in force_nodes {
    if candidate == node {
      return true
    }
  }
  false
}

///|
priv struct SearchMeeting {
  mut node : @base.NodeID
  mut weight : Int32
}

///|
#valtype
priv struct SearchStepResult {
  node : @base.NodeID
  weight : @base.EdgeWeight
}

///|
pub(open) trait RouteHeapData {
  fn from_parent(@base.NodeID) -> Self
}

///|
pub impl RouteHeapData for @engine_types.HeapData with fn from_parent(parent) {
  @engine_types.HeapData::new(parent)
}

///|
pub impl RouteHeapData for @engine_types.MultiLayerDijkstraHeapData with fn from_parent(
  parent,
) {
  @engine_types.MultiLayerDijkstraHeapData::new_from_parent(parent)
}

///|
pub impl RouteHeapData for @engine_types.MapMatchingMultiLayerDijkstraHeapData with fn from_parent(
  parent,
) {
  @engine_types.MapMatchingMultiLayerDijkstraHeapData::new_from_parent(parent)
}

///|
fn[Data : RouteHeapData] insert_source_in_forward_heap(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  source : @engine_types.PhantomNode,
) -> Unit {
  if source.is_valid_forward_source() {
    let node = source.forward_segment_id.id
    heap.insert(
      node,
      source.get_forward_weight_as_source(),
      Data::from_parent(node),
    )
  }
  if source.is_valid_reverse_source() {
    let node = source.reverse_segment_id.id
    heap.insert(
      node,
      source.get_reverse_weight_as_source(),
      Data::from_parent(node),
    )
  }
}

///|
fn[Data : RouteHeapData] insert_target_in_reverse_heap(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  target : @engine_types.PhantomNode,
) -> Unit {
  if target.is_valid_forward_target() {
    let node = target.forward_segment_id.id
    heap.insert(
      node,
      target.get_forward_weight_as_target(),
      Data::from_parent(node),
    )
  }
  if target.is_valid_reverse_target() {
    let node = target.reverse_segment_id.id
    heap.insert(
      node,
      target.get_reverse_weight_as_target(),
      Data::from_parent(node),
    )
  }
}

///|
pub fn[Data : RouteHeapData] insert_nodes_in_heaps(
  forward_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  reverse_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  endpoints : @engine_types.PhantomEndpoints,
) -> Unit {
  insert_source_in_forward_heap(forward_heap, endpoints.source_phantom)
  insert_target_in_reverse_heap(reverse_heap, endpoints.target_phantom)
}

///|
pub fn[Data : RouteHeapData] insert_candidate_nodes_in_heaps(
  forward_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  reverse_heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  candidates : @engine_types.PhantomEndpointCandidates,
) -> Unit {
  for source in candidates.source_phantoms {
    insert_source_in_forward_heap(forward_heap, source)
  }
  for target in candidates.target_phantoms {
    insert_target_in_reverse_heap(reverse_heap, target)
  }
}

///|
pub(open) trait ManyToManyRouteHeapData {
  fn from_seed(
    @base.NodeID,
    @base.EdgeDuration,
    @base.EdgeDistance,
    @base.EdgeWeight,
  ) -> Self
}

///|
pub impl ManyToManyRouteHeapData for @engine_types.ManyToManyHeapData with fn from_seed(
  parent,
  duration,
  distance,
  approach,
) {
  @engine_types.ManyToManyHeapData::new(parent, duration, distance, approach)
}

///|
pub impl ManyToManyRouteHeapData for @engine_types.ManyToManyMultiLayerDijkstraHeapData with fn from_seed(
  parent,
  duration,
  distance,
  approach,
) {
  @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
    parent, false, duration, distance, approach,
  )
}

///|
pub fn[Data : ManyToManyRouteHeapData] insert_source_in_heap(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  candidates : @engine_types.PhantomNodeCandidates,
) -> Unit {
  for source in candidates {
    if source.is_valid_forward_source() {
      let node = source.forward_segment_id.id
      heap.insert(
        node,
        source.get_forward_weight_as_source(),
        Data::from_seed(
          node,
          source.get_forward_duration_as_source(),
          source.get_forward_distance_as_source(),
          source.approach_weight,
        ),
      )
    }
    if source.is_valid_reverse_source() {
      let node = source.reverse_segment_id.id
      heap.insert(
        node,
        source.get_reverse_weight_as_source(),
        Data::from_seed(
          node,
          source.get_reverse_duration_as_source(),
          source.get_reverse_distance_as_source(),
          source.approach_weight,
        ),
      )
    }
  }
}

///|
pub fn[Data : ManyToManyRouteHeapData] insert_target_in_heap(
  heap : @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Data],
  candidates : @engine_types.PhantomNodeCandidates,
) -> Unit {
  for target in candidates {
    if target.is_valid_forward_target() {
      let node = target.forward_segment_id.id
      heap.insert(
        node,
        target.get_forward_weight_as_target(),
        Data::from_seed(
          node,
          target.get_forward_duration_as_target(),
          target.get_forward_distance_as_target(),
          target.approach_weight,
        ),
      )
    }
    if target.is_valid_reverse_target() {
      let node = target.reverse_segment_id.id
      heap.insert(
        node,
        target.get_reverse_weight_as_target(),
        Data::from_seed(
          node,
          target.get_reverse_duration_as_target(),
          target.get_reverse_distance_as_target(),
          target.approach_weight,
        ),
      )
    }
  }
}

///|
priv struct PathGeometry {
  nodes : @model.SegmentRange[@base.NodeID]
  weights : @model.SegmentRange[@base.SegmentWeight]
  durations : @model.SegmentRange[@base.SegmentDuration]
  datasources : @model.SegmentRange[@base.DatasourceID]
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] read_path_geometry(
  facade : Facade,
  geometry : @base.GeometryID,
) -> PathGeometry {
  let id = geometry.id
  if geometry.forward {
    {
      nodes: facade.get_uncompressed_forward_geometry(id),
      weights: facade.get_uncompressed_forward_weights(id),
      durations: facade.get_uncompressed_forward_durations(id),
      datasources: facade.get_uncompressed_forward_datasources(id),
    }
  } else {
    {
      nodes: facade.get_uncompressed_reverse_geometry(id),
      weights: facade.get_uncompressed_reverse_weights(id),
      durations: facade.get_uncompressed_reverse_durations(id),
      datasources: facade.get_uncompressed_reverse_datasources(id),
    }
  }
}

///|
fn PathGeometry::segment(
  self : PathGeometry,
  node : @base.NodeID,
  segment_index : Int32,
  via_index : Int32,
) -> @engine_types.PathData {
  @engine_types.PathData::new(
    node,
    self.nodes[via_index],
    @base.to_alias(self.weights[segment_index].value().reinterpret_as_int()),
    @base.to_alias(0),
    @base.to_alias(self.durations[segment_index].value().reinterpret_as_int()),
    @base.to_alias(0),
    self.datasources[segment_index],
    None,
  )
}

///|
/// Appends the geometry and turn costs for an unpacked CH route.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] annotate_path(
  facade : Facade,
  endpoints : @engine_types.PhantomEndpoints,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
  unpacked_path : Array[@engine_types.PathData],
) -> Unit raise @base.Exception {
  annotate_path_with_turn_ids(
    facade,
    endpoints,
    unpacked_nodes,
    unpacked_edges,
    unpacked_path,
    edge => ch_turn_id(facade, edge),
  )
}

///|
/// Appends the geometry and turn costs for an unpacked MLD route.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] annotate_path_mld(
  facade : Facade,
  endpoints : @engine_types.PhantomEndpoints,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
  unpacked_path : Array[@engine_types.PathData],
) -> Unit raise @base.Exception {
  annotate_path_with_turn_ids(
    facade,
    endpoints,
    unpacked_nodes,
    unpacked_edges,
    unpacked_path,
    edge => mld_turn_id(facade, edge),
  )
}

///|
fn[Facade : @engine_datafacade.CHAlgorithmDataFacade] ch_turn_id(
  facade : Facade,
  edge : @base.EdgeID,
) -> @base.EdgeID {
  @engine_datafacade.CHAlgorithmDataFacade::get_edge_data_value(facade, edge).turn_id
}

///|
fn[Facade : @engine_datafacade.MLDAlgorithmDataFacade] mld_turn_id(
  facade : Facade,
  edge : @base.EdgeID,
) -> @base.EdgeID {
  @engine_datafacade.MLDAlgorithmDataFacade::get_edge_turn_id(facade, edge)
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] annotate_path_with_turn_ids(
  facade : Facade,
  endpoints : @engine_types.PhantomEndpoints,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
  unpacked_path : Array[@engine_types.PathData],
  turn_id_of : (@base.EdgeID) -> @base.EdgeID,
) -> Unit raise @base.Exception {
  guard unpacked_nodes.length() == unpacked_edges.length() + 1 else {
    raise @base.exception("A route path must have one more node than edge")
  }
  let source_node = unpacked_nodes[0]
  let target_node = unpacked_nodes[unpacked_nodes.length() - 1]
  let source = endpoints.source_phantom
  let target = endpoints.target_phantom
  let source_reversed = source.forward_segment_id.id != source_node
  let target_reversed = target.forward_segment_id.id != target_node
  guard !source_reversed || source.reverse_segment_id.id == source_node else {
    raise @base.exception("Route path starts outside its source segments")
  }
  guard !target_reversed || target.reverse_segment_id.id == target_node else {
    raise @base.exception("Route path ends outside its target segments")
  }

  let source_position = source.fwd_segment_position.to_int()
  let target_position = target.fwd_segment_position.to_int()
  for index in 0..<unpacked_edges.length() {
    let turn_id = turn_id_of(unpacked_edges[index])
    let node = unpacked_nodes[index]
    let geometry = read_path_geometry(facade, facade.get_geometry_index(node))
    let count = geometry.weights.length()
    @base.assertion(
      geometry.nodes.length() == count + 1 &&
      geometry.durations.length() == count &&
      geometry.datasources.length() != 0,
      "Invalid path geometry",
    )
    let start = if unpacked_path.is_empty() {
      if source_reversed {
        (count - source_position - 1).to_uint16().to_int()
      } else {
        source_position
      }
    } else {
      0
    }
    @base.assertion(start < count, "Source segment outside path geometry")
    for segment_index in start..<count {
      unpacked_path.push(
        geometry.segment(node, segment_index, segment_index + 1),
      )
    }
    let turn_duration : @base.EdgeDuration = @base.to_alias(
      facade.get_duration_penalty_for_edge_id(turn_id).value().to_int(),
    )
    let turn_weight : @base.EdgeWeight = @base.to_alias(
      facade.get_weight_penalty_for_edge_id(turn_id).value().to_int(),
    )
    let last = unpacked_path.length() - 1
    let segment = unpacked_path[last]
    unpacked_path[last] = {
      ..segment,
      duration_until_turn: segment.duration_until_turn + turn_duration,
      duration_of_turn: turn_duration,
      weight_until_turn: segment.weight_until_turn + turn_weight,
      weight_of_turn: turn_weight,
      turn_edge: Some(turn_id),
    }
  }

  let source_geometry_id = facade.get_geometry_index(source_node).id
  let target_geometry = facade.get_geometry_index(target_node)
  let is_local_path = source_geometry_id == target_geometry.id &&
    unpacked_path.is_empty()
  let geometry = read_path_geometry(facade, target_geometry)
  let count = geometry.weights.length()
  let (start, end) = if target_reversed {
    (
      if is_local_path {
        count - source_position - 1
      } else {
        0
      },
      count - target_position - 1,
    )
  } else {
    (if is_local_path { source_position } else { 0 }, target_position)
  }
  // The final partial segment up to the target is handled by the caller.
  let step = if start < end { 1 } else { -1 }
  for index = start; index != end; index = index + step {
    @base.assertion(
      index >= 0 && index < geometry.nodes.length() - 1,
      "Target segment outside path geometry",
    )
    unpacked_path.push(geometry.segment(target_node, index, index + step))
  }

  if !unpacked_path.is_empty() {
    let (source_weight, source_duration) = if source_reversed {
      (source.reverse_weight, source.reverse_duration)
    } else {
      (source.forward_weight, source.forward_duration)
    }
    let first = unpacked_path[0]
    // A negative turn penalty can leave less than the source offset to subtract.
    unpacked_path[0] = {
      ..first,
      weight_until_turn: @base.to_alias(
        (first.weight_until_turn - source_weight).value().max(0),
      ),
      duration_until_turn: @base.to_alias(
        (first.duration_until_turn - source_duration).value().max(0),
      ),
    }
  }
}

///|
priv struct PathCoordinateLookup[Facade] {
  facade : Facade
}

///|
impl[Facade : @engine_datafacade.BaseDataFacade] @engine_types.CoordinateLookup for PathCoordinateLookup[
  Facade,
] with fn get_coordinate_of_node(self, node) {
  self.facade.get_coordinate_of_node(node)
}

///|
pub fn[Facade : @engine_datafacade.BaseDataFacade] get_path_distance(
  facade : Facade,
  unpacked_path : ArrayView[@engine_types.PathData],
  source : @engine_types.PhantomNode,
  target : @engine_types.PhantomNode,
) -> Double {
  let lookup : PathCoordinateLookup[Facade] = { facade, }
  let mut distance = 0.0
  let mut previous = source.location
  for segment in unpacked_path {
    let coordinate = @engine_types.coordinate_of(lookup, segment)
    distance += @geo.great_circle_distance(previous, coordinate)
    previous = coordinate
  }
  distance + @geo.great_circle_distance(previous, target.location)
}

///|
/// Extracts a route from unpacked CH nodes and edges.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] extract_route(
  facade : Facade,
  weight : @base.EdgeWeight,
  candidates : @engine_types.PhantomEndpointCandidates,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
) -> @engine_types.InternalRouteResult raise @base.Exception {
  extract_route_with_turn_ids(
    facade,
    weight,
    candidates,
    unpacked_nodes,
    unpacked_edges,
    edge => ch_turn_id(facade, edge),
  )
}

///|
/// Extracts a route from unpacked MLD nodes and edges.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] extract_route_mld(
  facade : Facade,
  weight : @base.EdgeWeight,
  candidates : @engine_types.PhantomEndpointCandidates,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
) -> @engine_types.InternalRouteResult raise @base.Exception {
  extract_route_with_turn_ids(
    facade,
    weight,
    candidates,
    unpacked_nodes,
    unpacked_edges,
    edge => mld_turn_id(facade, edge),
  )
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] extract_route_with_turn_ids(
  facade : Facade,
  weight : @base.EdgeWeight,
  candidates : @engine_types.PhantomEndpointCandidates,
  unpacked_nodes : ArrayView[@base.NodeID],
  unpacked_edges : ArrayView[@base.EdgeID],
  turn_id_of : (@base.EdgeID) -> @base.EdgeID,
) -> @engine_types.InternalRouteResult raise @base.Exception {
  if weight == @base.invalid_edge_weight {
    return @engine_types.InternalRouteResult::new()
  }
  let endpoints = endpoints_from_candidates(candidates, unpacked_nodes)
  let path = []
  annotate_path_with_turn_ids(
    facade, endpoints, unpacked_nodes, unpacked_edges, path, turn_id_of,
  )
  {
    unpacked_path_segments: [path],
    leg_endpoints: [endpoints],
    source_traversed_in_reverse: [
      unpacked_nodes[0] != endpoints.source_phantom.forward_segment_id.id,
    ],
    target_traversed_in_reverse: [
      unpacked_nodes[unpacked_nodes.length() - 1] !=
      endpoints.target_phantom.forward_segment_id.id,
    ],
    shortest_path_weight: weight,
  }
}

///|
pub fn[Facade : @engine_datafacade.BaseDataFacade] compute_edge_distance(
  facade : Facade,
  node : @base.NodeID,
) -> @base.EdgeDistance {
  let geometry = facade.get_geometry_index(node)
  let nodes = facade.get_uncompressed_forward_geometry(geometry.id)
  let mut distance : Float = 0.0
  for index in 0..<(nodes.length() - 1) {
    distance += Float::from_double(
      @geo.great_circle_distance(
        facade.get_coordinate_of_node(nodes[index]),
        facade.get_coordinate_of_node(nodes[index + 1]),
      ),
    )
  }
  @base.to_alias(distance)
}
