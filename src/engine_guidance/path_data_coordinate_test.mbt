// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/path_data_coordinate.cpp

///|
let origin : @geo.Coordinate = @geo.Coordinate::new(
  @geo.FixedLongitude(0),
  @geo.FixedLatitude(0),
)

///|
let elsewhere : @geo.Coordinate = @geo.Coordinate::new(
  @geo.FixedLongitude(1000),
  @geo.FixedLatitude(2000),
)

///|
priv struct CoordinateTestFacade {
  segments : @model.SegmentDataContainer
  has_turn : Bool
  coordinate_lookups : @ref.Ref[Int32]
  coordinate_lookup_nodes : @ref.Ref[@base.NodeID]
  coordinate_lookup_result : @geo.Coordinate
}

///|
fn CoordinateTestFacade::new(
  has_turn~ : Bool = false,
  lookup_coordinate~ : @geo.Coordinate = origin,
) -> CoordinateTestFacade raise {
  let weights = @ds.PackedVector::new(width=@base.SEGMENT_WEIGHT_BITS)
  let durations = @ds.PackedVector::new(width=@base.SEGMENT_DURATION_BITS)
  // The forward datasource view starts one slot after its geometry offset.
  let segments = @model.SegmentDataContainerImpl::new(
    [0, 4, 9],
    [0, 1, 2, 3, 0, 0, 0, 0, 0],
    weights,
    weights,
    durations,
    durations,
    [0, 0, 0, 0, 0, 0, 0, 0, 0],
    [],
  )
  {
    segments,
    has_turn,
    coordinate_lookups: @ref.Ref(0),
    coordinate_lookup_nodes: @ref.Ref(0U),
    coordinate_lookup_result: lookup_coordinate,
  }
}

///|
fn at_node(node : @base.NodeID) -> @engine_types.PathData {
  @engine_types.PathData::new(
    0,
    node,
    @base.to_alias(0),
    @base.to_alias(0),
    @base.to_alias(0),
    @base.to_alias(0),
    0,
    None,
  )
}

///|
fn endpoint(location : @geo.Coordinate) -> @engine_types.PhantomNode {
  let node = @engine_types.PhantomNode::new()
  node.location = location
  node.forward_segment_id = @base.SegmentID::new(0, true)
  node.reverse_segment_id = @base.SegmentID::new(0, true)
  node.forward_weight = @base.to_alias(0)
  node.reverse_weight = @base.to_alias(0)
  node.forward_duration = @base.to_alias(0)
  node.reverse_duration = @base.to_alias(0)
  node.fwd_segment_position = 0
  node
}

///|
impl @engine_types.CoordinateLookup for CoordinateTestFacade with fn get_coordinate_of_node(
  self,
  node,
) {
  @datafacade.BaseDataFacade::get_coordinate_of_node(self, node)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_coordinate_of_node(
  self,
  node,
) {
  self.coordinate_lookups.val += 1
  self.coordinate_lookup_nodes.val = node
  self.coordinate_lookup_result
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_geometry_index(
  _,
  _,
) {
  @base.GeometryID::new(@base.SPECIAL_GEOMETRYID, false)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_forward_geometry(
  self,
  _,
) {
  self.segments.get_forward_geometry(0)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_forward_datasources(
  self,
  _,
) {
  self.segments.get_forward_datasources(1)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_weight_multiplier(
  _,
) {
  10.0
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_turn_instruction_for_edge_id(
  self,
  _,
) {
  if self.has_turn {
    @model.TurnInstruction::new(@model.Turn, @model.Right)
  } else {
    @model.TurnInstruction::no_turn()
  }
}

///|
fn[T] unexpected_lookup() -> T {
  abort("unexpected facade lookup in path coordinate test")
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_check_sum(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_timestamp(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_osm_node_id_of_node(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_component_id(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_reverse_geometry(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_weight_penalty_for_edge_id(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_duration_penalty_for_edge_id(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_forward_weights(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_reverse_weights(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_forward_durations(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_reverse_durations(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_uncompressed_reverse_datasources(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_datasource_name(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_travel_mode(
  self,
  _,
) {
  if self.has_turn {
    @model.TRAVEL_MODE_DRIVING
  } else {
    @model.TRAVEL_MODE_INACCESSIBLE
  }
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_class_data(
  _,
  _,
) {
  0
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn exclude_node(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_classes(
  _,
  _,
) {
  []
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_edges_in_box(
  _,
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn nearest_phantom_nodes_in_range(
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
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn nearest_phantom_nodes(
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
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn nearest_candidates_with_alternative_from_big_component(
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
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn has_lane_data(
  _,
  _,
) {
  false
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_lane_data(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_turn_description(
  _,
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_name_index(
  _,
  _,
) {
  0
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_name_for_id(
  _,
  _,
) {
  ""
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_ref_for_id(
  _,
  _,
) {
  ""
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_pronunciation_for_id(
  _,
  _,
) {
  ""
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_destinations_for_id(
  _,
  _,
) {
  ""
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_exits_for_id(
  _,
  _,
) {
  ""
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_continue_straight_default(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_map_matching_max_speed(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_max_collapse_distance(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_weight_name(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_weight_precision(
  _,
) {
  unexpected_lookup()
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn pre_turn_bearing(
  _,
  _,
) {
  @model.TurnBearing(value=90.0)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn post_turn_bearing(
  _,
  _,
) {
  @model.TurnBearing(value=180.0)
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_bearing_class(
  _,
  _,
) {
  let bearings = @model.BearingClass::new()
  for bearing in ([0, 90, 180, 270] : Array[UInt16]) {
    bearings.add(bearing)
  }
  bearings
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_entry_class(
  _,
  _,
) {
  let entries = @model.EntryClass()
  ignore(entries.activate(2))
  entries
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn is_left_hand_driving(
  _,
  _,
) {
  false
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn is_segregated(
  _,
  _,
) {
  false
}

///|
impl @datafacade.BaseDataFacade for CoordinateTestFacade with fn get_overrides_that_start_at(
  _,
  _,
) {
  unexpected_lookup()
}

///|
test "unit_tests/engine/path_data_coordinate.cpp::path_data_coordinate/a_point_without_a_coordinate_is_placed_by_its_node" {
  let facade = CoordinateTestFacade::new()
  let leg = [at_node(1), at_node(2)]
  assert_false(leg[0].coordinate.is_valid())
  let coordinate = @engine_types.coordinate_of(facade, leg[0])
  assert_eq(coordinate.lon, origin.lon)
  assert_eq(coordinate.lat, origin.lat)
}

///|
test "unit_tests/engine/path_data_coordinate.cpp::path_data_coordinate/a_coordinate_overrides_the_node_lookup" {
  let facade = CoordinateTestFacade::new()
  let point = at_node(1)
  point.coordinate = elsewhere
  let coordinate = @engine_types.coordinate_of(facade, point)
  assert_eq(coordinate.lon, elsewhere.lon)
  assert_eq(coordinate.lat, elsewhere.lat)
}

///|
test "assembleGeometry uses the cached coordinate before facade lookup" {
  let facade = CoordinateTestFacade::new()
  let source = endpoint(origin)
  let target = endpoint(origin)
  let cached = at_node(1)
  cached.coordinate = elsewhere
  let facade_ref : &@datafacade.BaseDataFacade = facade
  let cached_geometry = @engine_guidance.assembleGeometry(
    facade_ref,
    [cached][:],
    source,
    target,
    false,
    false,
  )
  assert_eq(facade.coordinate_lookups.val, 0)
  assert_eq(cached_geometry.locations[1], elsewhere)

  let uncached = at_node(1)
  let facade_coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(3000),
    @geo.FixedLatitude(4000),
  )
  let fallback_facade : CoordinateTestFacade = CoordinateTestFacade::new(
    lookup_coordinate=facade_coordinate,
  )
  let fallback_geometry = @engine_guidance.assembleGeometry(
    fallback_facade,
    [uncached][:],
    source,
    target,
    false,
    false,
  )
  assert_eq(fallback_facade.coordinate_lookups.val, 1)
  assert_eq(fallback_facade.coordinate_lookup_nodes.val, 1U)
  assert_eq(fallback_geometry.locations[1], facade_coordinate)
}

///|
test "unit_tests/engine/path_data_coordinate.cpp::path_data_coordinate/the_geometry_follows_the_coordinate" {
  let facade : &@datafacade.BaseDataFacade = CoordinateTestFacade::new()
  let source = endpoint(origin)
  let target = endpoint(origin)
  let leg = [at_node(1)]
  let plain = @engine_guidance.assembleGeometry(
    facade,
    leg[:],
    source,
    target,
    false,
    false,
  )
  leg[0].coordinate = elsewhere
  let moved = @engine_guidance.assembleGeometry(
    facade,
    leg[:],
    source,
    target,
    false,
    false,
  )
  assert_eq(plain.locations.length(), moved.locations.length())
  assert_eq(plain.locations[1].lon, origin.lon)
  assert_eq(moved.locations[1].lon, elsewhere.lon)
  assert_eq(moved.locations[1].lat, elsewhere.lat)
  assert_eq(plain.node_ids, moved.node_ids)
}

///|
test "unit_tests/engine/path_data_coordinate.cpp::path_data_coordinate/the_distance_follows_the_coordinate" {
  let facade : &@datafacade.BaseDataFacade = CoordinateTestFacade::new()
  let source = endpoint(origin)
  let target = endpoint(origin)
  let leg = [at_node(1)]
  let plain = @engine_guidance.assembleLeg(
    facade,
    leg[:],
    source,
    target,
    false,
  )
  leg[0].coordinate = elsewhere
  let moved = @engine_guidance.assembleLeg(
    facade,
    leg[:],
    source,
    target,
    false,
  )
  assert_true(plain.distance.abs() <= 1.0e-9)
  assert_true(moved.distance > 0.0)
  let out = @geo.great_circle_distance(origin, elsewhere)
  assert_true((moved.distance - 2.0 * out).abs() <= 0.1)
}

///|
test "assembling a turn preserves the earlier departure intersection" {
  let facade : &@datafacade.BaseDataFacade = CoordinateTestFacade::new(
    has_turn=true,
  )
  let source = endpoint(origin)
  let target = endpoint(origin)
  target.forward_duration = @base.to_alias(30)
  target.forward_weight = @base.to_alias(20)
  let point = @engine_types.PathData::new(
    0,
    1,
    @base.to_alias(50),
    @base.to_alias(5),
    @base.to_alias(100),
    @base.to_alias(10),
    0,
    Some(0),
  )
  point.coordinate = elsewhere
  let leg = [point]
  let geometry = @engine_guidance.assembleGeometry(
    facade,
    leg[:],
    source,
    target,
    false,
    false,
  )
  let steps = @engine_guidance.assembleSteps(
    facade,
    leg[:],
    geometry,
    source,
    target,
    false,
    false,
  )
  assert_eq(steps.length(), 3)
  let departure = steps[0].intersections[0]
  assert_eq(departure.location, origin)
  assert_eq(departure.bearings, [steps[0].maneuver.bearing_after])
  assert_eq(departure.entry, [true])
  assert_eq(departure.in_index, @engine_guidance.NO_INDEX)
  assert_eq(departure.out, 0UL)
  let turn = steps[1].intersections[0]
  assert_eq(turn.location, elsewhere)
  assert_eq(turn.bearings, [0, 90, 180, 270])
  assert_eq(turn.entry, [false, false, true, false])
  assert_eq(turn.in_index, 1UL)
  assert_eq(turn.out, 2UL)
  assert_eq(steps[1].maneuver.bearing_before, 270)
  assert_eq(steps[1].maneuver.bearing_after, 180)
  assert_eq((steps[0].geometry_begin, steps[0].geometry_end), (0, 2))
  assert_eq((steps[1].geometry_begin, steps[1].geometry_end), (1, 3))
  assert_eq((steps[2].geometry_begin, steps[2].geometry_end), (2, 3))
  assert_eq(steps[0].duration, 10.0)
  assert_eq(steps[1].duration, 3.0)
  assert_eq(steps[2].duration, 0.0)
}
