// MoonRoute infrastructure, no OSRM source.

///|
using @engine_datafacade {trait BaseDataFacade}

///|
priv struct RouteFacade {
  segments : @model.SegmentDataContainer
  mut coordinate_reads : Int32
}

///|
fn RouteFacade::new() -> RouteFacade raise {
  let segments = @model.SegmentDataContainerImpl::default()
  segments.index.append([0, 4])
  segments.nodes.append([0, 1, 2, 3])
  segments.forward_datasources.append([0, 0, 0, 0])
  { segments, coordinate_reads: 0, }
}

///|
impl BaseDataFacade for RouteFacade with fn get_coordinate_of_node(self, node) {
  self.coordinate_reads += 1
  // Nodes 1 and 2 coincide. Other nodes follow a deterministic zigzag.
  let i = (node.reinterpret_as_int() - 2).max(0)
  @geo.Coordinate::new(
    @geo.FixedLongitude(i * 23),
    @geo.FixedLatitude(i % 7 * 17),
  )
}

///|
impl BaseDataFacade for RouteFacade with fn get_geometry_index(_, _) {
  @base.GeometryID::new(0, true)
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_forward_geometry(
  self,
  _,
) {
  self.segments.get_forward_geometry(0)
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_forward_datasources(
  self,
  _,
) {
  self.segments.get_forward_datasources(0)
}

///|
impl BaseDataFacade for RouteFacade with fn get_weight_multiplier(_) {
  10.0
}

///|
impl BaseDataFacade for RouteFacade with fn get_turn_instruction_for_edge_id(
  _,
  _,
) {
  @model.TurnInstruction::new(@model.Turn, @model.Right)
}

///|
fn[T] unexpected_lookup() -> T {
  abort("unexpected facade lookup while assembling a route")
}

///|
impl BaseDataFacade for RouteFacade with fn get_check_sum(_) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_timestamp(_) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_osm_node_id_of_node(_, node) {
  @base.to_alias(100UL + node.to_uint64())
}

///|
impl BaseDataFacade for RouteFacade with fn get_component_id(_, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_reverse_geometry(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_weight_penalty_for_edge_id(_, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_duration_penalty_for_edge_id(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_forward_weights(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_reverse_weights(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_forward_durations(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_reverse_durations(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_uncompressed_reverse_datasources(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_datasource_name(_, id) {
  if id == 0 {
    "profile"
  } else {
    ""
  }
}

///|
impl BaseDataFacade for RouteFacade with fn get_travel_mode(_, _) {
  @model.TRAVEL_MODE_DRIVING
}

///|
impl BaseDataFacade for RouteFacade with fn get_class_data(_, _) {
  0
}

///|
impl BaseDataFacade for RouteFacade with fn exclude_node(_, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_classes(_, _) {
  []
}

///|
impl BaseDataFacade for RouteFacade with fn get_edges_in_box(_, _, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn nearest_phantom_nodes_in_range(
  _,
  _,
  _,
  _,
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn nearest_phantom_nodes(
  _,
  _,
  _,
  _,
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn nearest_candidates_with_alternative_from_big_component(
  _,
  _,
  _,
  _,
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn has_lane_data(_, _) {
  false
}

///|
impl BaseDataFacade for RouteFacade with fn get_lane_data(_, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_turn_description(_, _) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_name_index(_, _) {
  0
}

///|
impl BaseDataFacade for RouteFacade with fn get_name_for_id(_, _) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_ref_for_id(_, _) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_pronunciation_for_id(_, _) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_destinations_for_id(_, _) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_exits_for_id(_, _) {
  ""
}

///|
impl BaseDataFacade for RouteFacade with fn get_continue_straight_default(_) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_map_matching_max_speed(_) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn get_max_collapse_distance(_) {
  30.0
}

///|
impl BaseDataFacade for RouteFacade with fn get_weight_name(_) {
  "duration"
}

///|
impl BaseDataFacade for RouteFacade with fn get_weight_precision(_) {
  unexpected_lookup()
}

///|
impl BaseDataFacade for RouteFacade with fn pre_turn_bearing(_, _) {
  @model.TurnBearing(value=90.0)
}

///|
impl BaseDataFacade for RouteFacade with fn post_turn_bearing(_, _) {
  @model.TurnBearing(value=180.0)
}

///|
impl BaseDataFacade for RouteFacade with fn get_bearing_class(_, _) {
  let bearings = @model.BearingClass::new()
  for bearing in ([0, 90, 180, 270] : Array[UInt16]) {
    bearings.add(bearing)
  }
  bearings
}

///|
impl BaseDataFacade for RouteFacade with fn get_entry_class(_, _) {
  let entries = @model.EntryClass()
  ignore(entries.activate(2))
  entries
}

///|
impl BaseDataFacade for RouteFacade with fn is_left_hand_driving(_, _) {
  false
}

///|
impl BaseDataFacade for RouteFacade with fn is_segregated(_, _) {
  false
}

///|
impl BaseDataFacade for RouteFacade with fn get_overrides_that_start_at(_, _) {
  []
}
