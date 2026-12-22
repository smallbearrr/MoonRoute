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
/// Data loaded once per dataset generation and shared by all exclusion slots.
priv struct CommonFacadeData {
  properties : @model.ProfileProperties
  datasources : @model.Datasources
  checksum : UInt32
  timestamp : String
  coordinates : ArrayView[@geo.Coordinate]
  osm_node_ids : @storage.PackedVectorView[@base.OSMNodeID]
  turn_lanes : TurnLanes?
  turn_weights : Bytes
  turn_durations : Bytes
  segment_data : @model.SegmentDataView
  node_data : QueryNodeData
  turn_data : QueryTurnData?
  overrides : @base.VectorView[@model.StorageManeuverOverride]
  override_node_sequences : @base.VectorView[@base.NodeID]
  search_tree : FacadeSearchTree
  open_areas : OpenAreas?
  intersection_bearings : @model.IntersectionBearingsView?
  string_table : @model.StringTableView?
  entry_classes : Bytes?
}

///|
pub struct ContiguousInternalMemoryDataFacadeBase {
  priv data : CommonFacadeData
  priv exclude_mask : @model.ClassData
}

///|
priv struct TurnLanes {
  offsets : @base.VectorView[UInt32]
  masks : @base.VectorView[@model.Mask]
  pairs : @base.VectorView[@model.LaneTupleIdPair]
}

///|
priv struct OpenAreas {
  tree : @ds.RTreeSearch[@model.AreaPolygonSegment]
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
  let data = match allocator.get_facade_cache() {
    Some(cache) =>
      match cache.base {
        Some(data) => data
        None => {
          let data = CommonFacadeData::load(index)
          cache.base = Some(data)
          data
        }
      }
    None => CommonFacadeData::load(index)
  }
  { data, exclude_mask: data.properties.excludable_classes[exclude_index], }
}

///|
fn CommonFacadeData::load(index : @io.SharedDataIndex) -> Self raise {
  let properties : @model.ProfileProperties = read_facade_block(
    index, "/common/properties",
  )
  let checksum_path = if index.list("/mld/connectivity_checksum").is_empty() {
    "/ch/connectivity_checksum"
  } else {
    "/mld/connectivity_checksum"
  }
  let checksum = read_facade_block(index, checksum_path)
  let timestamp = @storage.make_timestamp_view(index, "/common/timestamp")
  let osm_node_ids = @storage.make_osm_ids_view(
    index, "/common/nbn_data/osm_node_ids",
  )
  let coordinates = @storage.make_coordinates_view(
    index, "/common/nbn_data/coordinates",
  )
  let search_tree = FacadeSearchTree(
    load_facade_rtree(
      index,
      "/common/rtree",
      coordinates,
      record_width=20,
      endpoints_offset=8,
      decode=decode_search_segment,
      mask_directions=mask_search_segment_directions,
    ),
  )
  let coordinates = coordinates.data()
  let open_areas = if index.list("/common/open_areas/areas").is_empty() {
    None
  } else {
    let (_, corners, vertices, ring_lengths) = @storage.make_open_areas_view(
      index, "/common/open_areas",
    )
    let tree = load_facade_rtree(
      index,
      "/common/open_areas/rtree",
      corners,
      record_width=32,
      endpoints_offset=0,
      decode=decode_area_segment,
      mask_directions=(area, _, _) => area,
    )
    Some({ tree, vertices, ring_lengths, })
  }
  let node_data = QueryNodeData::load(index)
  let turn_data = if index.list("/common/turn_data").is_empty() {
    None
  } else {
    Some(QueryTurnData::load(index))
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
  let turn_weights = read_query_block(index, "/common/turn_penalty/weight", 2UL)
  let turn_durations = read_query_block(
    index, "/common/turn_penalty/duration", 2UL,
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
      Some(read_query_block(index, "/common/entry_classes", 8UL)),
    )
  }
  let (overrides, override_node_sequences) = @storage.make_maneuver_overrides_views(
    index, "/common/maneuver_overrides",
  )
  {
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
  self.data.checksum
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_timestamp(
  self : Self,
) -> String {
  self.data.timestamp
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_coordinate_of_node(
  self : Self,
  node : @base.NodeID,
) -> @geo.Coordinate {
  self.data.coordinates[node.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_osm_node_id_of_node(
  self : Self,
  node : @base.NodeID,
) -> @base.OSMNodeID {
  self.data.osm_node_ids[node.reinterpret_as_int()]
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_penalty_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @base.TurnPenalty {
  @base.to_alias(
    Int16::reinterpret_from_uint16(
      read_query_halfword(self.data.turn_weights, edge),
    ),
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_duration_penalty_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @base.TurnPenalty {
  @base.to_alias(
    Int16::reinterpret_from_uint16(
      read_query_halfword(self.data.turn_durations, edge),
    ),
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_turn_instruction_for_edge_id(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnInstruction raise @base.DisabledDatasetException {
  require_dataset(self.data.turn_data, DATASET_TURN_DATA).instruction(edge)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::pre_turn_bearing(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnBearing raise @base.DisabledDatasetException {
  read_query_bearing(
    require_dataset(self.data.turn_data, DATASET_TURN_DATA).pre_bearings,
    edge,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::post_turn_bearing(
  self : Self,
  edge : @base.EdgeID,
) -> @model.TurnBearing raise @base.DisabledDatasetException {
  read_query_bearing(
    require_dataset(self.data.turn_data, DATASET_TURN_DATA).post_bearings,
    edge,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_bearing_class(
  self : Self,
  node : @base.NodeID,
) -> @model.BearingClass raise @base.DisabledDatasetException {
  require_dataset(
    self.data.intersection_bearings,
    DATASET_INTERSECTION_BEARINGS,
  ).get_bearing_class(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_entry_class(
  self : Self,
  edge : @base.EdgeID,
) -> @model.EntryClass raise @base.DisabledDatasetException {
  let classes = require_dataset(self.data.entry_classes, DATASET_ENTRY_CLASS)
  let turns = require_dataset(self.data.turn_data, DATASET_TURN_DATA)
  read_query_entry_class(
    classes,
    read_query_halfword(turns.entry_class_ids, edge),
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::has_lane_data(
  self : Self,
  edge : @base.EdgeID,
) -> Bool raise @base.DisabledDatasetException {
  let turns = require_dataset(self.data.turn_data, DATASET_TURN_DATA)
  read_query_halfword(turns.lane_data_ids, edge) != @base.INVALID_LANE_DATAID
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_lane_data(
  self : Self,
  edge : @base.EdgeID,
) -> @model.LaneTupleIdPair raise @base.DisabledDatasetException {
  let turns = require_dataset(self.data.turn_data, DATASET_TURN_DATA)
  let lanes = require_dataset(self.data.turn_lanes, DATASET_TURN_LANE_DATA)
  let lane_id = read_query_halfword(turns.lane_data_ids, edge)
  @base.assertion(lane_id != @base.INVALID_LANE_DATAID, "edge has no lane data")
  lanes.pairs.at(lane_id.to_int())
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_turn_description(
  self : Self,
  lane_description_id : @base.LaneDescriptionID,
) -> @model.TurnLaneDescription raise @base.DisabledDatasetException {
  let lanes = require_dataset(self.data.turn_lanes, DATASET_TURN_LANE_DATA)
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
  self.data.datasources.get_source_name(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_classes(
  self : Self,
  class_data : @model.ClassData,
) -> Array[String] {
  @model.getClassIndexes(class_data).map(index => {
    self.data.properties.get_class_name_for_index(index)
  })
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::exclude_node(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  (self.data.node_data.classes(node) & self.exclude_mask) > 0
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_continue_straight_default(
  self : Self,
) -> Bool {
  self.data.properties.continue_straight_at_waypoint
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_map_matching_max_speed(
  self : Self,
) -> Double {
  self.data.properties.get_max_speed_for_map_matching()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_precision(
  self : Self,
) -> UInt32 {
  self.data.properties.weight_precision
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_overrides_that_start_at(
  self : Self,
  node : @base.NodeID,
) -> Array[@model.ManeuverOverride] {
  let start = for low = 0, high = self.data.overrides.size(); low < high; {
    let mid = low + (high - low) / 2
    if self.data.overrides[mid].start_node < node {
      continue mid + 1, high
    }
    continue low, mid
  } nobreak {
    low
  }
  let results : Array[@model.ManeuverOverride] = []
  let sequences = self.data.override_node_sequences.data()
  for i in start..<self.data.overrides.size() {
    let entry = self.data.overrides[i]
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
  self.data.segment_data.get_forward_geometry(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_geometry(
  self : Self,
  id : @base.PackedGeometryID,
) -> NodeReverseRange {
  self.data.segment_data.get_reverse_geometry(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_durations(
  self : Self,
  id : @base.PackedGeometryID,
) -> DurationForwardRange {
  self.data.segment_data.get_forward_durations(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_durations(
  self : Self,
  id : @base.PackedGeometryID,
) -> DurationReverseRange {
  self.data.segment_data.get_reverse_durations(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_weights(
  self : Self,
  id : @base.PackedGeometryID,
) -> WeightForwardRange {
  self.data.segment_data.get_forward_weights(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_weights(
  self : Self,
  id : @base.PackedGeometryID,
) -> WeightReverseRange {
  self.data.segment_data.get_reverse_weights(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_forward_datasources(
  self : Self,
  id : @base.PackedGeometryID,
) -> DatasourceForwardRange {
  self.data.segment_data.get_forward_datasources(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_uncompressed_reverse_datasources(
  self : Self,
  id : @base.PackedGeometryID,
) -> DatasourceReverseRange {
  self.data.segment_data.get_reverse_datasources(id)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_directional_segment_view(
  self : Self,
  id : @base.PackedGeometryID,
  reverse : Bool,
) -> @model.DirectionalSegmentView? {
  self.data.segment_data.get_directional_view(id, reverse)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_geometry_index(
  self : Self,
  node : @base.NodeID,
) -> @base.GeometryID {
  self.data.node_data.geometry(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_component_id(
  self : Self,
  node : @base.NodeID,
) -> @base.ComponentID {
  self.data.node_data.component(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_travel_mode(
  self : Self,
  node : @base.NodeID,
) -> @model.TravelMode {
  self.data.node_data.annotations[self.data.node_data.annotation_offset(node) +
  7] &
  15
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_class_data(
  self : Self,
  node : @base.NodeID,
) -> @model.ClassData {
  self.data.node_data.classes(node)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_name_index(
  self : Self,
  node : @base.NodeID,
) -> @base.StringViewID {
  self.data.node_data.annotations.unsafe_read_uint32_le(
    self.data.node_data.annotation_offset(node),
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::is_left_hand_driving(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  (
    self.data.node_data.annotations[self.data.node_data.annotation_offset(node) +
    7] &
    16
  ) !=
  0
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::is_segregated(
  self : Self,
  node : @base.NodeID,
) -> Bool {
  self.data.node_data.node_word(node, 8) >> 31 != 0U
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_name_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.data.string_table, DATASET_STRING_DATA).get_name_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_ref_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.data.string_table, DATASET_STRING_DATA).get_ref_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_pronunciation_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.data.string_table, DATASET_STRING_DATA).get_pronunciation_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_destinations_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.data.string_table, DATASET_STRING_DATA).get_destinations_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_exits_for_id(
  self : Self,
  id : @base.StringViewID,
) -> String raise @base.DisabledDatasetException {
  require_dataset(self.data.string_table, DATASET_STRING_DATA).get_exits_for_id(
    id,
  )
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_max_collapse_distance(
  self : Self,
) -> Double {
  self.data.properties.get_max_collapse_distance()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_name(
  self : Self,
) -> String {
  self.data.properties.get_weight_name()
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_weight_multiplier(
  self : Self,
) -> Double {
  self.data.properties.get_weight_multiplier()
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
  self.data.search_tree.0.search_in_box(box)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_open_areas_at(
  self : Self,
  coordinate : @geo.Coordinate,
) -> Array[@model.AreaPolygonSegment] {
  guard self.data.open_areas is Some(areas) else { return [] }
  let box = @geo.RectangleInt2D::new(
    coordinate.lon,
    coordinate.lon,
    coordinate.lat,
    coordinate.lat,
  )
  areas.tree.search_in_box(box)
}

///|
pub fn ContiguousInternalMemoryDataFacadeBase::get_open_area_rings(
  self : Self,
  area : @model.AreaPolygonSegment,
) -> Array[ArrayView[@geo.Coordinate]] {
  guard self.data.open_areas is Some(areas) else { return [] }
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
    self.data.search_tree,
    self.data.coordinates,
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
priv struct FacadeSearchTree(@ds.RTreeSearch[@model.EdgeBasedNodeSegment])

///|
priv struct FacadeSearchEdge(@model.EdgeBasedNodeSegment)

///|
priv struct FacadeSearchCandidate(
  @ds.CandidateSegment[@model.EdgeBasedNodeSegment],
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
  FacadeSearchEdge(self.0.data)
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
    let edge : &@engine_types.GeospatialEdgeData = FacadeSearchEdge(segment)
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
impl @engine_types.GeospatialRTree for FacadeSearchTree with fn nearest_visit(
  self,
  input_coordinate,
  filter,
  terminate,
  visit,
) {
  self.0.nearest_with_filter_visit(
    input_coordinate,
    candidate => filter(FacadeSearchCandidate(candidate)),
    (count, candidate) => terminate(count, FacadeSearchCandidate(candidate)),
    candidate => visit(FacadeSearchCandidate(candidate)),
  )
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
  priv mut graph : QueryCHGraph
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::new(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryCHAlgorithmDataFacade raise {
  {
    graph: QueryCHGraph::load(
      allocator.get_index(),
      metric_name,
      exclude_index,
      cache=allocator.get_facade_cache(),
    ),
  }
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::initialize_internal_pointers(
  self : Self,
  index : @io.SharedDataIndex,
  metric_name : String,
  exclude_index : Int32,
) -> Unit raise {
  self.graph = QueryCHGraph::load(index, metric_name, exclude_index)
}

///|
pub fn ContiguousInternalMemoryCHAlgorithmDataFacade::find_smallest_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  filter : (CHEdgeData) -> Bool raise?,
) -> @base.EdgeID raise? {
  let mut smallest_edge = @base.SPECIAL_EDGEID
  let mut smallest_weight = @base.invalid_edge_weight
  let range = self.get_adjacent_edge_range(from)
  for iter = range.begin(); !iter.is_end(); iter = iter.next() {
    let edge = iter.current().reinterpret_as_uint()
    if self.graph.topology.target(edge) == to {
      let data = self.graph.edge_data(edge)
      if data.weight < smallest_weight && filter(data) {
        smallest_edge = edge
        smallest_weight = data.weight
      }
    }
  }
  smallest_edge
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.topology.node_count()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_number_of_edges(
  self,
) {
  self.graph.topology.edge_count
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_out_degree(
  self,
  node,
) {
  let mut degree = 0U
  let range = self.get_adjacent_edge_range(node)
  for iter = range.begin(); !iter.is_end(); iter = iter.next() {
    degree += 1U
  }
  degree
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_target(
  self,
  edge,
) {
  @base.assertion(
    self.graph.accepts(edge.reinterpret_as_int()),
    "cannot access a filtered edge",
  )
  self.graph.topology.target(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_edge_data(
  self,
  edge,
) {
  @base.assertion(
    self.graph.accepts(edge.reinterpret_as_int()),
    "cannot access a filtered edge",
  )
  self.graph.edge_data(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_edge_data_value(
  self,
  edge,
) {
  @base.assertion(
    self.graph.accepts(edge.reinterpret_as_int()),
    "cannot access a filtered edge",
  )
  self.graph.edge_value(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_routing_edge_data_value(
  self,
  edge,
) {
  self.graph.edge_value(edge)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn visit_routing_edges(
  self,
  node,
  visit,
) {
  self.graph.visit_routing_edges(node, visit)
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_ch_edge_span(
  self,
  node,
) {
  let graph = self.graph
  {
    first: graph.topology.first_edge(node),
    last: graph.topology.first_edge(node + 1U),
    bits: if graph.filter.count == 0 {
      b""
    } else {
      graph.filter.bytes
    },
    predicate: None,
  }
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  let graph = self.graph
  @base.filtered_irange(
    graph.topology.first_edge(node),
    graph.topology.first_edge(node + 1U),
    edge => graph.accepts(edge),
  )
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge(
  self,
  from,
  to,
) {
  let range = self.get_adjacent_edge_range(from)
  for iter = range.begin(); !iter.is_end(); iter = iter.next() {
    let edge = iter.current().reinterpret_as_uint()
    if self.graph.topology.target(edge) == to {
      return edge
    }
  }
  @base.SPECIAL_EDGEID
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge_in_either_direction(
  self,
  from,
  to,
) {
  self.find_edge_indicate_if_reverse(from, to).0
}

///|
pub impl CHAlgorithmDataFacade for ContiguousInternalMemoryCHAlgorithmDataFacade with fn find_edge_indicate_if_reverse(
  self,
  from,
  to,
) {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    (edge, false)
  } else {
    let reverse = self.find_edge(to, from)
    (reverse, reverse != @base.SPECIAL_EDGEID)
  }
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
  priv partition : @mld_data.MultiLevelPartitionView
  priv cell_storage : @mld_data.CellStorageView
  priv cell_metric : @mld_data.CellMetricView
  priv graph : QueryMLDGraph
}

///|
priv struct MLDGraphData {
  partition : @mld_data.MultiLevelPartitionView
  cell_storage : @mld_data.CellStorageView
  graph : QueryMLDGraph
}

///|
fn MLDGraphData::load(index : @io.SharedDataIndex) -> Self raise {
  {
    partition: @storage.make_partition_view(index, "/mld/multilevelpartition"),
    cell_storage: @storage.make_cell_storage_view(index, "/mld/cellstorage"),
    graph: QueryMLDGraph::load(index),
  }
}

///|
pub fn ContiguousInternalMemoryMLDAlgorithmDataFacade::new(
  allocator : &ContiguousBlockAllocator,
  metric_name : String,
  exclude_index : Int32,
) -> ContiguousInternalMemoryMLDAlgorithmDataFacade raise {
  let index = allocator.get_index()
  let { partition, cell_storage, graph, } = match allocator.get_facade_cache() {
    Some(cache) =>
      match cache.mld {
        Some(data) => data
        None => {
          let data = MLDGraphData::load(index)
          cache.mld = Some(data)
          data
        }
      }
    None => MLDGraphData::load(index)
  }
  let cell_metric = @storage.make_filtered_cell_metric_view(
    index,
    "/mld/metrics/" + metric_name,
    exclude_index,
  )
  { partition, cell_storage, cell_metric, graph, }
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_number_of_nodes(
  self,
) {
  self.graph.topology.node_count()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_number_of_edges(
  self,
) {
  self.graph.topology.edge_count
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_out_degree(
  self,
  node,
) {
  (self.graph.topology.first_edge(node + 1U) -
  self.graph.topology.first_edge(node)).reinterpret_as_uint()
}

///|
pub impl AlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_target(
  self,
  edge,
) {
  self.graph.topology.target(edge)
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
  ((self.graph.border_offsets.length() - 1) / self.graph.levels() - 1).reinterpret_as_uint()
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_adjacent_edge_range(
  self,
  node,
) {
  @base.irange(
    self.graph.topology.first_edge(node),
    self.graph.topology.first_edge(node + 1U),
  )
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_weight(
  self,
  node,
) {
  @base.to_alias(read_query_word(self.graph.weights, node).reinterpret_as_int())
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_duration(
  self,
  node,
) {
  @base.to_alias(
    read_query_word(self.graph.durations, node).reinterpret_as_int(),
  )
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_node_distance(
  self,
  node,
) {
  @base.to_alias(
    Float::reinterpret_from_uint(read_query_word(self.graph.distances, node)),
  )
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn is_forward_edge(
  self,
  edge,
) {
  self.graph.forward.at(edge.reinterpret_as_int())
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn is_backward_edge(
  self,
  edge,
) {
  self.graph.backward.at(edge.reinterpret_as_int())
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_edge_data(
  self,
  edge,
) {
  @mld_data.EdgeBasedGraphEdgeData::with_values(
    self.graph.topology.turn_id(edge),
    @base.to_alias(0),
    @base.to_alias(0.0F),
    @base.to_alias(0),
    false,
    false,
  )
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_edge_turn_id(
  self,
  edge,
) {
  self.graph.topology.turn_id(edge)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn get_border_edge_range(
  self,
  level,
  node,
) {
  self.graph.border_edges(level, node)
}

///|
pub impl MLDAlgorithmDataFacade for ContiguousInternalMemoryMLDAlgorithmDataFacade with fn find_edge(
  self,
  from,
  to,
) {
  let topology = self.graph.topology
  for offset in topology.first_edge(from)..<topology.first_edge(from + 1U) {
    let edge = offset.reinterpret_as_uint()
    if topology.target(edge) == to {
      return edge
    }
  }
  @base.SPECIAL_EDGEID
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
] with fn get_edge_data_value(self, edge) {
  CHAlgorithmDataFacade::get_edge_data_value(self.algorithm, edge)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_routing_edge_data_value(self, edge) {
  CHAlgorithmDataFacade::get_routing_edge_data_value(self.algorithm, edge)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn visit_routing_edges(self, node, visit) {
  CHAlgorithmDataFacade::visit_routing_edges(self.algorithm, node, visit)
}

///|
pub impl[Algorithm : CHAlgorithmDataFacade] CHAlgorithmDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_ch_edge_span(self, node) {
  CHAlgorithmDataFacade::get_ch_edge_span(self.algorithm, node)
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
] with fn get_edge_turn_id(self, edge) {
  MLDAlgorithmDataFacade::get_edge_turn_id(self.algorithm, edge)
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
