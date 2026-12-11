// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/contiguous_internalmem_datafacade.hpp

///|
pub const DATASET_TURN_DATA : String = "TurnData"

///|
pub const DATASET_TURN_LANE_DATA : String = "NameLaneData"

///|
pub const DATASET_STRING_DATA : String = "StringData"

///|
pub const DATASET_INTERSECTION_BEARINGS : String = "IntersectionBearings"

///|
pub const DATASET_ENTRY_CLASS : String = "EntryClass"

///|
/// Common data shared by the routing algorithms. Loaded views own decoded
/// copies of the shared memory blocks.
pub struct ContiguousInternalMemoryDataFacadeBase {
  priv _allocator : &ContiguousBlockAllocator
  priv exclude_mask : @model.ClassData
  priv properties : @model.ProfileProperties
  priv datasources : @model.Datasources
  priv checksum : UInt32
  priv timestamp : String
  priv coordinates : @base.VectorView[@geo.Coordinate]
  priv osm_node_ids : @storage.PackedVectorView[@base.OSMNodeID]
  priv turn_lanes : TurnLanes?
  priv turn_weights : @base.VectorView[@base.TurnPenalty]
  priv turn_durations : @base.VectorView[@base.TurnPenalty]
  priv segment_data : @model.SegmentDataView
  priv node_data : @model.EdgeBasedNodeDataView
  priv turn_data : @model.TurnDataView?
  priv overrides : @base.VectorView[@model.StorageManeuverOverride]
  priv override_node_sequences : @base.VectorView[@base.NodeID]
  priv search_tree : FacadeSearchTree
  priv open_areas : OpenAreas?
  priv intersection_bearings : @model.IntersectionBearingsView?
  priv string_table : @model.StringTableView?
  priv entry_classes : @base.VectorView[@model.EntryClass]?
}

///|
priv struct TurnLanes {
  offsets : @base.VectorView[UInt32]
  masks : @base.VectorView[@model.Mask]
  pairs : @base.VectorView[@model.LaneTupleIdPair]
}

///|
priv struct OpenAreas {
  tree : @ds.StaticRTree[@storage.OpenAreaTreeSegment]
  vertices : @base.VectorView[@geo.Coordinate]
  ring_lengths : @base.VectorView[UInt32]
}

///|
fn[T : @io.Bytewise] read_facade_block(
  index : @io.SharedDataIndex,
  name : String,
) -> T raise {
  let width = T::byte_width()
  guard index.get_block_size(name) >= width.to_uint64() else {
    raise @base.exception("data block is too small: \{name}")
  }
  let address = index.get_block_ptr(name).reinterpret_as_int64()
  let bytes = Bytes::make(width, 0)
  @sys.shm_read(address, 0, bytes, width)
  T::from_bytes(bytes[:])
}

///|
fn[T] require_dataset(
  value : T?,
  dataset : String,
) -> T raise @base.DisabledDatasetException {
  match value {
    Some(loaded) => loaded
    None => raise @base.DisabledDatasetException::new(dataset)
  }
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::new(
  allocator : &ContiguousBlockAllocator,
  _metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryDataFacadeBase raise {
  let index = allocator.get_index()
  let properties : @model.ProfileProperties = read_facade_block(
    index, "/common/properties",
  )
  let exclude_mask = properties.excludable_classes[exclude_index]
  let checksum_path = if index.list("/mld/connectivity_checksum").is_empty() {
    "/ch/connectivity_checksum"
  } else {
    "/mld/connectivity_checksum"
  }
  let checksum = read_facade_block(index, checksum_path)
  let timestamp = @storage.make_timestamp_view(index, "/common/timestamp")
  let (coordinates, osm_node_ids) = @storage.make_nbn_data_view(
    index, "/common/nbn_data",
  )
  let search_tree = FacadeSearchTree(
    @storage.make_search_tree_view(index, "/common/rtree"),
  )
  let open_areas = if index.list("/common/open_areas/areas").is_empty() {
    None
  } else {
    let (_, _, vertices, ring_lengths) = @storage.make_open_areas_view(
      index, "/common/open_areas",
    )
    let tree = @storage.make_open_area_tree_view(
      index, "/common/open_areas/rtree",
    )
    Some({ tree, vertices, ring_lengths, })
  }
  let node_data = @storage.make_ebn_data_view(index, "/common/ebg_node_data")
  let turn_data = if index.list("/common/turn_data").is_empty() {
    None
  } else {
    Some(@storage.make_turn_data_view(index, "/common/turn_data"))
  }
  let string_table = if index.list("/common/names").is_empty() {
    None
  } else {
    Some(@storage.make_string_table_view(index, "/common/names"))
  }
  let turn_lanes = if index.list("/common/turn_lanes").is_empty() {
    None
  } else {
    let (offsets, masks) = @storage.make_turn_lane_description_views(
      index, "/common/turn_lanes",
    )
    let pairs = @storage.make_lane_data_view(index, "/common/turn_lanes")
    Some({ offsets, masks, pairs, })
  }
  let turn_weights = @storage.make_turn_weight_view(
    index, "/common/turn_penalty",
  )
  let turn_durations = @storage.make_turn_duration_view(
    index, "/common/turn_penalty",
  )
  let segment_data = @storage.make_segment_data_view(
    index, "/common/segment_data",
  )
  let datasources = read_facade_block(index, "/common/data_sources_names")
  let (intersection_bearings, entry_classes) = if index
    .list("/common/intersection_bearings")
    .is_empty() {
    (None, None)
  } else {
    (
      Some(
        @storage.make_intersection_bearings_view(
          index, "/common/intersection_bearings",
        ),
      ),
      Some(@storage.make_entry_classes_view(index, "/common/entry_classes")),
    )
  }
  let (overrides, override_node_sequences) = @storage.make_maneuver_overrides_views(
    index, "/common/maneuver_overrides",
  )
  {
    _allocator: allocator,
    exclude_mask,
    properties,
    datasources,
    checksum,
    timestamp,
    coordinates,
    osm_node_ids,
    turn_lanes,
    turn_weights,
    turn_durations,
    segment_data,
    node_data,
    turn_data,
    overrides,
    override_node_sequences,
    search_tree,
    open_areas,
    intersection_bearings,
    string_table,
    entry_classes,
  }
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_check_sum(
  self : Self,
) -> UInt32 {
  self.checksum
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_timestamp(
  self : Self,
) -> String {
  self.timestamp
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_coordinate_of_node(
  self : Self,
  node : @base.NodeID,
) -> @geo.Coordinate {
  self.coordinates[node.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_osm_node_id_of_node(
  self : Self,
  node : @base.NodeID,
) -> @base.OSMNodeID {
  self.osm_node_ids[node.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_penalty_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @base.TurnPenalty {
  self.turn_weights[edge.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_duration_penalty_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @base.TurnPenalty {
  self.turn_durations[edge.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_turn_instruction_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnInstruction raise @base.DisabledDatasetException {
  require_dataset(self.turn_data, DATASET_TURN_DATA).get_turn_instruction(edge)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::pre_turn_bearing(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnBearing raise @base.DisabledDatasetException {
  require_dataset(self.turn_data, DATASET_TURN_DATA).get_pre_turn_bearing(edge)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::post_turn_bearing(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnBearing raise @base.DisabledDatasetException {
  require_dataset(self.turn_data, DATASET_TURN_DATA).get_post_turn_bearing(edge)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_bearing_class(
  self : Self,
  node : @base.NodeID,
) -> @model.BearingClass raise @base.DisabledDatasetException {
  require_dataset(self.intersection_bearings, DATASET_INTERSECTION_BEARINGS).get_bearing_class(
    node,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_entry_class(
  self : Self,
  edge : @base.EdgeID,
) -> @model.EntryClass raise @base.DisabledDatasetException {
  let classes = require_dataset(self.entry_classes, DATASET_ENTRY_CLASS)
  let turns = require_dataset(self.turn_data, DATASET_TURN_DATA)
  classes.at(turns.get_entry_class_id(edge).to_int())
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::has_lane_data(
  self : Self,
  edge : @base.EdgeID,
) -> Bool raise @base.DisabledDatasetException {
  require_dataset(self.turn_data, DATASET_TURN_DATA).has_lane_data(edge)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_lane_data(
  self : Self,
  edge : @base.EdgeID,
) -> @model.LaneTupleIdPair raise @base.DisabledDatasetException {
  let turns = require_dataset(self.turn_data, DATASET_TURN_DATA)
  let lanes = require_dataset(self.turn_lanes, DATASET_TURN_LANE_DATA)
  @base.assertion(turns.has_lane_data(edge), "edge has no lane data")
  lanes.pairs.at(turns.get_lane_data_id(edge).to_int())
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_turn_description(
  self : Self,
  lane_description_id : @base.LaneDescriptionID,
) -> @model.TurnLaneDescription raise @base.DisabledDatasetException {
  let lanes = require_dataset(self.turn_lanes, DATASET_TURN_LANE_DATA)
  if lane_description_id == @base.INVALID_LANE_DESCRIPTIONID {
    return []
  }
  let slot = lane_description_id.to_int()
  let start = lanes.offsets.at(slot).reinterpret_as_int()
  let end = lanes.offsets.at(slot + 1).reinterpret_as_int()
  lanes.masks.data()[start:end].to_owned()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_datasource_name(
  self : Self,
  id : @base.DatasourceID,
) -> String {
  self.datasources.get_source_name(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_classes(
  self : Self,
  class_data : @model.ClassData,
) -> Array[String] {
  @model.getClassIndexes(class_data).map(index => {
    self.properties.get_class_name_for_index(index)
  })
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::exclude_node(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  (self.node_data.get_class_data(node) & self.exclude_mask) > 0
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_continue_straight_default(
  self : Self,
) -> Bool {
  self.properties.continue_straight_at_waypoint
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_map_matching_max_speed(
  self : Self,
) -> Double {
  self.properties.get_max_speed_for_map_matching()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_precision(
  self : Self,
) -> UInt32 {
  self.properties.weight_precision
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_overrides_that_start_at(
  self : Self,
  node : @base.NodeID,
) -> Array[@model.ManeuverOverride] {
  let start = for low = 0, high = self.overrides.size(); low < high; {
    let mid = low + (high - low) / 2
    if self.overrides[mid].start_node < node {
      continue mid + 1, high
    }
    continue low, mid
  } nobreak {
    low
  }
  let results : Array[@model.ManeuverOverride] = []
  let sequences = self.override_node_sequences.data()
  for i in start..<self.overrides.size() {
    let entry = self.overrides[i]
    if entry.start_node != node {
      break
    }
    let begin = entry.node_sequence_offset_begin.reinterpret_as_int()
    let end = entry.node_sequence_offset_end.reinterpret_as_int()
    results.push({
      node_sequence: sequences[begin:end].to_owned(),
      instruction_node: entry.instruction_node,
      override_type: entry.override_type,
      direction: entry.direction,
    })
  }
  results
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_geometry(
  self : Self,
  id : @base.PackedGeometryID,
) -> NodeForwardRange {
  self.segment_data.get_forward_geometry(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_geometry(
  self : Self,
  id : @base.PackedGeometryID,
) -> NodeReverseRange {
  self.segment_data.get_reverse_geometry(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_durations(
  self : Self,
  id : @base.PackedGeometryID,
) -> DurationForwardRange {
  self.segment_data.get_forward_durations(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_durations(
  self : Self,
  id : @base.PackedGeometryID,
) -> DurationReverseRange {
  self.segment_data.get_reverse_durations(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_weights(
  self : Self,
  id : @base.PackedGeometryID,
) -> WeightForwardRange {
  self.segment_data.get_forward_weights(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_weights(
  self : Self,
  id : @base.PackedGeometryID,
) -> WeightReverseRange {
  self.segment_data.get_reverse_weights(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_datasources(
  self : Self,
  id : @base.PackedGeometryID,
) -> DatasourceForwardRange {
  self.segment_data.get_forward_datasources(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_datasources(
  self : Self,
  id : @base.PackedGeometryID,
) -> DatasourceReverseRange {
  self.segment_data.get_reverse_datasources(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_geometry_index(
  self : Self,
  node : @base.NodeID,
) -> @base.GeometryID {
  self.node_data.get_geometry_id(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_component_id(
  self : Self,
  node : @base.NodeID,
) -> @base.ComponentID {
  self.node_data.get_component_id(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_travel_mode(
  self : Self,
  node : @base.NodeID,
) -> @model.TravelMode {
  self.node_data.get_travel_mode(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_class_data(
  self : Self,
  node : @base.NodeID,
) -> @model.ClassData {
  self.node_data.get_class_data(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_name_index(
  self : Self,
  node : @base.NodeID,
) -> @base.StringViewID {
  self.node_data.get_name_id(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::is_left_hand_driving(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  self.node_data.is_left_hand_driving(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::is_segregated(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  self.node_data.is_segregated(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_name_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.string_table, DATASET_STRING_DATA).get_name_for_id(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_ref_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.string_table, DATASET_STRING_DATA).get_ref_for_id(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_pronunciation_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.string_table, DATASET_STRING_DATA).get_pronunciation_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_destinations_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.string_table, DATASET_STRING_DATA).get_destinations_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_exits_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.string_table, DATASET_STRING_DATA).get_exits_for_id(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_max_collapse_distance(
  self : Self,
) -> Double {
  self.properties.get_max_collapse_distance()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_name(
  self : Self,
) -> String {
  self.properties.get_weight_name()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_multiplier(
  self : Self,
) -> Double {
  self.properties.get_weight_multiplier()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_edges_in_box(
  self : Self,
  south_west : @geo.Coordinate,
  north_east : @geo.Coordinate,
) -> Array[RTreeLeaf] {
  let box = @geo.RectangleInt2D::new(
    south_west.lon,
    north_east.lon,
    south_west.lat,
    north_east.lat,
  )
  self.search_tree.0.search_in_box(box).map(segment => segment.get_data())
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_open_areas_at(
  self : Self,
  coordinate : @geo.Coordinate,
) -> Array[@model.AreaPolygonSegment] {
  guard self.open_areas is Some(areas) else { return [] }
  let box = @geo.RectangleInt2D::new(
    coordinate.lon,
    coordinate.lon,
    coordinate.lat,
    coordinate.lat,
  )
  areas.tree.search_in_box(box).map(segment => segment.get_data())
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_open_area_rings(
  self : Self,
  area : @model.AreaPolygonSegment,
) -> Array[ArrayView[@geo.Coordinate]] {
  guard self.open_areas is Some(areas) else { return [] }
  let vertices = areas.vertices.data()
  let first_ring = area.rings_offset.reinterpret_as_int()
  let mut start = area.vertices_offset.reinterpret_as_int()
  let rings = Array(capacity=area.num_rings.reinterpret_as_int())
  for i in 0..<area.num_rings.reinterpret_as_int() {
    let end = start + areas.ring_lengths[first_ring + i].reinterpret_as_int()
    rings.push(vertices[start:end])
    start = end
  }
  rings
}

///|
fn ContiguousInternalMemoryDataFacadeBase::geospatial_query(
  self : Self,
) -> @engine_types.GeospatialQuery[FacadeSearchTree, Self] {
  @engine_types.GeospatialQuery::new(
    self.search_tree,
    self.coordinates.data(),
    self,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::nearest_phantom_nodes_in_range(
  self : Self,
  input_coordinate : @geo.Coordinate,
  max_distance : Double,
  bearing : @geo.Bearing?,
  approach : @geo.Approach,
  use_all_edges : Bool,
) -> Array[@engine_types.PhantomNodeWithDistance] {
  self
  .geospatial_query()
  .nearest_phantom_nodes_within_distance(
    input_coordinate,
    approach,
    max_distance,
    bearing,
    Some(use_all_edges),
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::nearest_phantom_nodes(
  self : Self,
  input_coordinate : @geo.Coordinate,
  max_results : Int32,
  max_distance : Double?,
  bearing : @geo.Bearing?,
  approach : @geo.Approach,
) -> Array[@engine_types.PhantomNodeWithDistance] {
  self
  .geospatial_query()
  .nearest_phantom_nodes(
    input_coordinate,
    approach,
    max_results,
    max_distance,
    bearing,
    None,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::nearest_candidates_with_alternative_from_big_component(
  self : Self,
  input_coordinate : @geo.Coordinate,
  max_distance : Double?,
  bearing : @geo.Bearing?,
  approach : @geo.Approach,
  use_all_edges : Bool,
) -> @engine_types.PhantomCandidateAlternatives {
  self
  .geospatial_query()
  .nearest_candidates_with_alternative_from_big_component(
    input_coordinate,
    approach,
    max_distance,
    bearing,
    Some(use_all_edges),
  )
}

///|
priv struct FacadeSearchTree(@ds.StaticRTree[@storage.SearchTreeSegment])

///|
priv struct FacadeSearchEdge(@model.EdgeBasedNodeSegment)

///|
priv struct FacadeSearchCandidate(
  @ds.CandidateSegment[@storage.SearchTreeSegment],
)

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn u(self) {
  self.0.u
}

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn v(self) {
  self.0.v
}

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn forward_segment_id(
  self,
) {
  self.0.forward_segment_id
}

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn reverse_segment_id(
  self,
) {
  self.0.reverse_segment_id
}

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn fwd_segment_position(
  self,
) {
  self.0.fwd_segment_position
}

///|
impl @engine_types.GeospatialEdgeData for FacadeSearchEdge with fn is_startpoint(
  self,
) {
  self.0.is_startpoint
}

///|
impl @engine_types.GeospatialCandidateSegment for FacadeSearchCandidate with fn data(
  self,
) {
  FacadeSearchEdge(self.0.data.get_data())
}

///|
impl @engine_types.GeospatialCandidateSegment for FacadeSearchCandidate with fn fixed_projected_coordinate(
  self,
) {
  @geo.FloatCoordinate::from_coordinate(self.0.fixed_projected_coordinate)
}

///|
impl @engine_types.GeospatialRTree for FacadeSearchTree with fn search_in_box(
  self,
  bbox,
) {
  self.0
  .search_in_box(bbox)
  .map(segment => {
    let edge : &@engine_types.GeospatialEdgeData = FacadeSearchEdge(
      segment.get_data(),
    )
    edge
  })
}

///|
impl @engine_types.GeospatialRTree for FacadeSearchTree with fn search_in_range(
  self,
  input_coordinate,
  max_distance,
  filter,
) {
  self.0
  .search_in_range(input_coordinate, max_distance, candidate => {
    filter(FacadeSearchCandidate(candidate))
  })
  .map(candidate => {
    let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeSearchCandidate(
      candidate,
    )
    wrapped
  })
}

///|
impl @engine_types.GeospatialRTree for FacadeSearchTree with fn nearest(
  self,
  input_coordinate,
  filter,
  terminate,
) {
  self.0
  .nearest_with_filter(
    input_coordinate,
    candidate => filter(FacadeSearchCandidate(candidate)),
    (count, candidate) => terminate(count, FacadeSearchCandidate(candidate)),
  )
  .map(candidate => {
    let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeSearchCandidate(
      candidate,
    )
    wrapped
  })
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_geometry_index(
  self,
  node,
) {
  self.get_geometry_index(node)
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_component_id(
  self,
  node,
) {
  self.get_component_id(node)
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_coordinate_of_node(
  self,
  node,
) {
  self.get_coordinate_of_node(node)
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn exclude_node(
  self,
  node,
) {
  self.exclude_node(node)
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn is_left_hand_driving(
  self,
  node,
) {
  self.is_left_hand_driving(node)
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_geometry(
  self,
  id,
) {
  self.get_uncompressed_forward_geometry(id).iter().to_array()[:]
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_weights(
  self,
  id,
) {
  self.get_uncompressed_forward_weights(id).iter().to_array()[:]
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_weights(
  self,
  id,
) {
  self.get_uncompressed_reverse_weights(id).iter().to_array()[:]
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_durations(
  self,
  id,
) {
  self.get_uncompressed_forward_durations(id).iter().to_array()[:]
}

///|
impl @engine_types.GeospatialDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_durations(
  self,
  id,
) {
  self.get_uncompressed_reverse_durations(id).iter().to_array()[:]
}

///|
pub struct ContiguousInternalMemoryCHAlgorithmDataFacade {
  priv _allocator : &ContiguousBlockAllocator
  priv mut graph : @ds.FilteredGraphView[CHEdgeData]
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::new(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryCHAlgorithmDataFacade raise {
  let graph = load_ch_graph(allocator.get_index(), metric_name, exclude_index)
  { _allocator: allocator, graph, }
}

///|
fn load_ch_graph(
  index : @io.SharedDataIndex,
  metric_name : String,
  exclude_index : Int32,
) -> @ds.FilteredGraphView[CHEdgeData] raise {
  @storage.make_filtered_graph_view(
    index,
    "/ch/metrics/" + metric_name,
    exclude_index,
  )
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::initialize_internal_pointers(
  self : Self,
  index : @io.SharedDataIndex,
  metric_name : String,
  exclude_index : Int32,
) -> Unit raise {
  self.graph = load_ch_graph(index, metric_name, exclude_index)
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::find_smallest_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  filter : (CHEdgeData) -> Bool raise?,
) -> @base.EdgeID raise? {
  self.graph.find_smallest_edge(from, to, filter)
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.get_number_of_nodes().reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_number_of_edges(
  self,
) {
  self.graph.get_number_of_edges().reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_out_degree(
  self,
  node,
) {
  self.graph.get_out_degree(node).reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_target(
  self,
  edge,
) {
  self.graph.get_target(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_edge_data(
  self,
  edge,
) {
  self.graph.get_edge_data(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.graph.get_adjacent_edge_range(node)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge(
  self,
  from,
  to,
) {
  self.graph.find_edge(from, to)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge_in_either_direction(
  self,
  from,
  to,
) {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge_indicate_if_reverse(
  self,
  from,
  to,
) {
  self.graph.find_edge_indicate_if_reverse(from, to)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_smallest_edge(
  self,
  from,
  to,
  filter,
) {
  self.find_smallest_edge(from, to, filter)
}

///|
pub extend ContiguousInternalMemoryCHAlgorithmDataFacade with AlgorithmDataFacade::{
  get_number_of_nodes,
  get_number_of_edges,
  get_out_degree,
  get_target,
}

///|
pub extend ContiguousInternalMemoryCHAlgorithmDataFacade with CHAlgorithmDataFacade::{
  get_edge_data,
  get_adjacent_edge_range,
  find_edge,
  find_edge_in_either_direction,
  find_edge_indicate_if_reverse,
}

///|
pub struct ContiguousInternalMemoryMLDAlgorithmDataFacade {
  priv _allocator : &ContiguousBlockAllocator
  priv partition : @mld_data.MultiLevelPartitionView
  priv cell_storage : @mld_data.CellStorageView
  priv cell_metric : @mld_data.CellMetricView
  priv graph : @mld_data.MultiLevelEdgeBasedGraphView
}

///|
pub fn ContiguousInternalMemoryMLDAlgorithmDataFacade::new(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryMLDAlgorithmDataFacade raise {
  let index = allocator.get_index()
  let partition = @storage.make_partition_view(
    index, "/mld/multilevelpartition",
  )
  let cell_metric = @storage.make_filtered_cell_metric_view(
    index,
    "/mld/metrics/" + metric_name,
    exclude_index,
  )
  let cell_storage = @storage.make_cell_storage_view(index, "/mld/cellstorage")
  let graph = @storage.make_multi_level_graph_view(
    index, "/mld/multilevelgraph",
  )
  { _allocator: allocator, partition, cell_storage, cell_metric, graph, }
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.graph().get_number_of_nodes().reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_number_of_edges(
  self,
) {
  self.graph.graph().get_number_of_edges().reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_out_degree(
  self,
  node,
) {
  let graph = self.graph.graph()
  graph.end_edges(node) - graph.begin_edges(node)
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_target(
  self,
  edge,
) {
  self.graph.graph().get_target(edge)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_multi_level_partition(
  self,
) {
  self.partition
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_cell_storage(
  self,
) {
  self.cell_storage
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_cell_metric(
  self,
) {
  self.cell_metric
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_max_border_node_id(
  self,
) {
  self.graph.graph().get_max_border_node_id()
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.graph.graph().get_adjacent_edge_range(node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_weight(
  self,
  node,
) {
  self.graph.get_node_weight(node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_duration(
  self,
  node,
) {
  self.graph.get_node_duration(node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_distance(
  self,
  node,
) {
  self.graph.get_node_distance(node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn is_forward_edge(
  self,
  edge,
) {
  self.graph.is_forward_edge(edge)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn is_backward_edge(
  self,
  edge,
) {
  self.graph.is_backward_edge(edge)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_edge_data(
  self,
  edge,
) {
  self.graph.graph().get_edge_data(edge)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_border_edge_range(
  self,
  level,
  node,
) {
  self.graph.graph().get_border_edge_range(level, node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn find_edge(
  self,
  from,
  to,
) {
  self.graph.graph().find_edge(from, to)
}

///|
pub extend ContiguousInternalMemoryMLDAlgorithmDataFacade with AlgorithmDataFacade::{
  get_number_of_nodes,
  get_number_of_edges,
  get_out_degree,
  get_target,
}

///|
pub extend ContiguousInternalMemoryMLDAlgorithmDataFacade with MLDAlgorithmDataFacade::{
  get_multi_level_partition,
  get_cell_storage,
  get_cell_metric,
  get_max_border_node_id,
  get_adjacent_edge_range,
  get_node_weight,
  get_node_duration,
  get_node_distance,
  is_forward_edge,
  is_backward_edge,
  get_edge_data,
  get_border_edge_range,
  find_edge,
}

///|
pub struct ContiguousInternalMemoryDataFacade[Algorithm] {
  base : ContiguousInternalMemoryDataFacadeBase
  algorithm : Algorithm
}

///|
pub fn ContiguousInternalMemoryDataFacade::new_ch(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryDataFacade[
  ContiguousInternalMemoryCHAlgorithmDataFacade,
] raise {
  let base = ContiguousInternalMemoryDataFacadeBase::new(
    allocator, metric_name, exclude_index,
  )
  let algorithm = ContiguousInternalMemoryCHAlgorithmDataFacade::new(
    allocator, metric_name, exclude_index,
  )
  { base, algorithm, }
}

///|
pub fn ContiguousInternalMemoryDataFacade::new_mld(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryDataFacade[
  ContiguousInternalMemoryMLDAlgorithmDataFacade,
] raise {
  let base = ContiguousInternalMemoryDataFacadeBase::new(
    allocator, metric_name, exclude_index,
  )
  let algorithm = ContiguousInternalMemoryMLDAlgorithmDataFacade::new(
    allocator, metric_name, exclude_index,
  )
  { base, algorithm, }
}

///|
pub impl[Algorithm : AlgorithmDataFacade] AlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_number_of_nodes(self) {
  AlgorithmDataFacade::get_number_of_nodes(self.algorithm)
}

///|
pub impl[Algorithm : AlgorithmDataFacade] AlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_number_of_edges(self) {
  AlgorithmDataFacade::get_number_of_edges(self.algorithm)
}

///|
pub impl[Algorithm : AlgorithmDataFacade] AlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_out_degree(self, node) {
  AlgorithmDataFacade::get_out_degree(self.algorithm, node)
}

///|
pub impl[Algorithm : AlgorithmDataFacade] AlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_target(self, edge) {
  AlgorithmDataFacade::get_target(self.algorithm, edge)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_edge_data(self, edge) {
  CHAlgorithmDataFacade::get_edge_data(self.algorithm, edge)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_adjacent_edge_range(self, node) {
  CHAlgorithmDataFacade::get_adjacent_edge_range(self.algorithm, node)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn find_edge(self, from, to) {
  CHAlgorithmDataFacade::find_edge(self.algorithm, from, to)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn find_edge_in_either_direction(self, from, to) {
  CHAlgorithmDataFacade::find_edge_in_either_direction(self.algorithm, from, to)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn find_edge_indicate_if_reverse(self, from, to) {
  CHAlgorithmDataFacade::find_edge_indicate_if_reverse(self.algorithm, from, to)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn find_smallest_edge(self, from, to, filter) {
  CHAlgorithmDataFacade::find_smallest_edge(self.algorithm, from, to, filter)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_multi_level_partition(self) {
  MLDAlgorithmDataFacade::get_multi_level_partition(self.algorithm)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_cell_storage(self) {
  MLDAlgorithmDataFacade::get_cell_storage(self.algorithm)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_cell_metric(self) {
  MLDAlgorithmDataFacade::get_cell_metric(self.algorithm)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_max_border_node_id(self) {
  MLDAlgorithmDataFacade::get_max_border_node_id(self.algorithm)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_adjacent_edge_range(self, node) {
  MLDAlgorithmDataFacade::get_adjacent_edge_range(self.algorithm, node)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_node_weight(self, node) {
  MLDAlgorithmDataFacade::get_node_weight(self.algorithm, node)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_node_duration(self, node) {
  MLDAlgorithmDataFacade::get_node_duration(self.algorithm, node)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_node_distance(self, node) {
  MLDAlgorithmDataFacade::get_node_distance(self.algorithm, node)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn is_forward_edge(self, edge) {
  MLDAlgorithmDataFacade::is_forward_edge(self.algorithm, edge)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn is_backward_edge(self, edge) {
  MLDAlgorithmDataFacade::is_backward_edge(self.algorithm, edge)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_edge_data(self, edge) {
  MLDAlgorithmDataFacade::get_edge_data(self.algorithm, edge)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_border_edge_range(self, level, node) {
  MLDAlgorithmDataFacade::get_border_edge_range(self.algorithm, level, node)
}

///|
pub impl[Algorithm : MLDAlgorithmDataFacade] MLDAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn find_edge(self, from, to) {
  MLDAlgorithmDataFacade::find_edge(self.algorithm, from, to)
}
