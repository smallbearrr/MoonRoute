// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/datafacade_base.hpp

///|
pub using @model {type EdgeBasedNodeSegment as RTreeLeaf}

///|
pub type NodeForwardRange = @model.SegmentRange[@base.NodeID]

///|
pub type NodeReverseRange = @model.SegmentRange[@base.NodeID]

///|
pub type WeightForwardRange = @model.SegmentRange[@base.SegmentWeight]

///|
pub type WeightReverseRange = @model.SegmentRange[@base.SegmentWeight]

///|
pub type DurationForwardRange = @model.SegmentRange[@base.SegmentDuration]

///|
pub type DurationReverseRange = @model.SegmentRange[@base.SegmentDuration]

///|
pub type DatasourceForwardRange = @model.SegmentRange[@base.DatasourceID]

///|
pub type DatasourceReverseRange = @model.SegmentRange[@base.DatasourceID]

///|
pub(open) trait BaseDataFacade {
  fn get_check_sum(Self) -> UInt32
  fn get_timestamp(Self) -> String
  fn get_coordinate_of_node(Self, node_based_node_id : @base.NodeID) -> @geo.Coordinate
  fn get_osm_node_id_of_node(Self, node_based_node_id : @base.NodeID) -> @base.OSMNodeID
  fn get_geometry_index(Self, edge_based_node_id : @base.NodeID) -> @base.GeometryID
  fn get_component_id(Self, edge_based_node_id : @base.NodeID) -> @base.ComponentID
  fn get_uncompressed_forward_geometry(Self, id : @base.PackedGeometryID) -> NodeForwardRange
  fn get_uncompressed_reverse_geometry(Self, id : @base.PackedGeometryID) -> NodeReverseRange
  fn get_weight_penalty_for_edge_id(Self, edge_based_edge_id : @base.EdgeID) -> @base.TurnPenalty
  fn get_duration_penalty_for_edge_id(Self, edge_based_edge_id : @base.EdgeID) -> @base.TurnPenalty
  fn get_uncompressed_forward_weights(Self, id : @base.PackedGeometryID) -> WeightForwardRange
  fn get_uncompressed_reverse_weights(Self, id : @base.PackedGeometryID) -> WeightReverseRange
  fn get_uncompressed_forward_durations(Self, id : @base.PackedGeometryID) -> DurationForwardRange
  fn get_uncompressed_reverse_durations(Self, id : @base.PackedGeometryID) -> DurationReverseRange
  fn get_uncompressed_forward_datasources(Self, id : @base.PackedGeometryID) -> DatasourceForwardRange
  fn get_uncompressed_reverse_datasources(Self, id : @base.PackedGeometryID) -> DatasourceReverseRange
  fn get_directional_segment_view(
    Self,
    id : @base.PackedGeometryID,
    reverse : Bool,
  ) -> @model.DirectionalSegmentView? = _
  fn get_datasource_name(Self, id : @base.DatasourceID) -> String
  fn get_turn_instruction_for_edge_id(Self, edge_based_edge_id : @base.EdgeID) -> @model.TurnInstruction raise @base.DisabledDatasetException
  fn get_travel_mode(Self, edge_based_node_id : @base.NodeID) -> @model.TravelMode
  fn get_class_data(Self, edge_based_node_id : @base.NodeID) -> @model.ClassData
  fn exclude_node(Self, edge_based_node_id : @base.NodeID) -> Bool
  fn get_classes(Self, class_data : @model.ClassData) -> Array[String]
  fn get_edges_in_box(
    Self,
    south_west : @geo.Coordinate,
    north_east : @geo.Coordinate,
  ) -> Array[RTreeLeaf]
  fn get_open_areas_at(Self, coordinate : @geo.Coordinate) -> Array[
    @model.AreaPolygonSegment,
  ] = _
  fn get_open_area_rings(Self, area : @model.AreaPolygonSegment) -> Array[
    ArrayView[@geo.Coordinate],
  ] = _
  fn nearest_phantom_nodes_in_range(
    Self,
    input_coordinate : @geo.Coordinate,
    max_distance : Double,
    bearing : @geo.Bearing?,
    approach : @geo.Approach,
    use_all_edges : Bool,
  ) -> Array[@engine_types.PhantomNodeWithDistance]
  fn nearest_phantom_nodes(
    Self,
    input_coordinate : @geo.Coordinate,
    max_results : Int32,
    max_distance : Double?,
    bearing : @geo.Bearing?,
    approach : @geo.Approach,
  ) -> Array[@engine_types.PhantomNodeWithDistance]
  fn nearest_candidates_with_alternative_from_big_component(
    Self,
    input_coordinate : @geo.Coordinate,
    max_distance : Double?,
    bearing : @geo.Bearing?,
    approach : @geo.Approach,
    use_all_edges : Bool,
  ) -> @engine_types.PhantomCandidateAlternatives
  fn has_lane_data(Self, edge_based_edge_id : @base.EdgeID) -> Bool raise @base.DisabledDatasetException
  fn get_lane_data(Self, edge_based_edge_id : @base.EdgeID) -> @model.LaneTupleIdPair raise @base.DisabledDatasetException
  fn get_turn_description(Self, lane_description_id : @base.LaneDescriptionID) -> @model.TurnLaneDescription raise @base.DisabledDatasetException
  fn get_name_index(Self, edge_based_node_id : @base.NodeID) -> @base.StringViewID
  fn get_name_for_id(Self, id : @base.StringViewID) -> String raise @base.DisabledDatasetException
  fn get_ref_for_id(Self, id : @base.StringViewID) -> String raise @base.DisabledDatasetException
  fn get_pronunciation_for_id(Self, id : @base.StringViewID) -> String raise @base.DisabledDatasetException
  fn get_destinations_for_id(Self, id : @base.StringViewID) -> String raise @base.DisabledDatasetException
  fn get_exits_for_id(Self, id : @base.StringViewID) -> String raise @base.DisabledDatasetException
  fn get_continue_straight_default(Self) -> Bool
  fn get_map_matching_max_speed(Self) -> Double
  fn get_max_collapse_distance(Self) -> Double
  fn get_weight_name(Self) -> String
  fn get_weight_precision(Self) -> UInt32
  fn get_weight_multiplier(Self) -> Double
  fn pre_turn_bearing(Self, edge_based_edge_id : @base.EdgeID) -> @model.TurnBearing raise @base.DisabledDatasetException
  fn post_turn_bearing(Self, edge_based_edge_id : @base.EdgeID) -> @model.TurnBearing raise @base.DisabledDatasetException
  fn get_bearing_class(Self, node_based_node_id : @base.NodeID) -> @model.BearingClass raise @base.DisabledDatasetException
  fn get_entry_class(Self, edge_based_edge_id : @base.EdgeID) -> @model.EntryClass raise @base.DisabledDatasetException
  fn is_left_hand_driving(Self, edge_based_node_id : @base.NodeID) -> Bool
  fn is_segregated(Self, edge_based_node_id : @base.NodeID) -> Bool
  fn get_overrides_that_start_at(Self, edge_based_node_id : @base.NodeID) -> Array[
    @model.ManeuverOverride,
  ]
}

///|
impl BaseDataFacade with fn get_open_areas_at(_self, _coordinate) {
  []
}

///|
impl BaseDataFacade with fn get_open_area_rings(_self, _area) {
  []
}

///|
impl BaseDataFacade with fn get_directional_segment_view(_self, _id, _reverse) {
  None
}
