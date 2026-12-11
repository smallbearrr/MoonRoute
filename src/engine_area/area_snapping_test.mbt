// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/area_snapping.cpp

///|
struct MockArea {
  outer : Array[@geo.Coordinate]
  segment : @model.AreaPolygonSegment
  reachable : Bool
}

///|
struct MockAreaFacade {
  areas : Array[MockArea]
}

///|
fn area_test_at(x : Double, y : Double) -> @geo.Coordinate {
  let metre = 1.0 / 111319.49
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(x * metre),
    @geo.FloatLatitude(y * metre),
  )
}

///|
fn mock_area(
  outer : Array[@geo.Coordinate],
  offset : UInt32,
  reachable : Bool,
) -> MockArea {
  {
    outer,
    segment: {
      ..@model.AreaPolygonSegment::new(),
      vertices_offset: offset,
      num_vertices: outer.length().reinterpret_as_uint(),
      num_rings: 1,
      walking_speed: 1.4,
    },
    reachable,
  }
}

///|
fn mock_square(
  lo : Double,
  hi : Double,
  offset : UInt32,
  reachable~ : Bool = true,
) -> MockArea {
  mock_area(
    [
      area_test_at(lo, lo),
      area_test_at(hi, lo),
      area_test_at(hi, hi),
      area_test_at(lo, hi),
    ],
    offset,
    reachable,
  )
}

///|
fn within_bounding_box(area : MockArea, coordinate : @geo.Coordinate) -> Bool {
  let first = area.outer[0]
  let mut min_lon = first.lon
  let mut max_lon = first.lon
  let mut min_lat = first.lat
  let mut max_lat = first.lat
  for vertex in area.outer {
    if vertex.lon < min_lon {
      min_lon = vertex.lon
    }
    if vertex.lon > max_lon {
      max_lon = vertex.lon
    }
    if vertex.lat < min_lat {
      min_lat = vertex.lat
    }
    if vertex.lat > max_lat {
      max_lat = vertex.lat
    }
  }
  coordinate.lon >= min_lon &&
  coordinate.lon <= max_lon &&
  coordinate.lat >= min_lat &&
  coordinate.lat <= max_lat
}

///|
fn standing_at(
  vertex : @geo.Coordinate,
  id : @base.NodeID,
) -> @engine_types.PhantomNode {
  @engine_types.PhantomNode::from_segment_data(
    @base.SegmentID::new(id, true),
    @base.SegmentID::new(id + 1, true),
    @base.ComponentID::{ id: 0, is_tiny: false, },
    @base.to_alias(0),
    @base.to_alias(100),
    @base.to_alias(0),
    @base.to_alias(0),
    @base.to_alias(0.0F),
    @base.to_alias(100.0F),
    @base.to_alias(0.0F),
    @base.to_alias(0.0F),
    @base.to_alias(0),
    @base.to_alias(100),
    @base.to_alias(0),
    @base.to_alias(0),
    true,
    true,
    true,
    true,
    vertex,
    vertex,
    0,
    0,
  )
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_open_areas_at(
  self,
  coordinate,
) {
  let found = []
  for area in self.areas {
    if within_bounding_box(area, coordinate) {
      found.push(area.segment)
    }
  }
  found
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_open_area_rings(
  self,
  segment,
) {
  for area in self.areas {
    if area.segment.vertices_offset == segment.vertices_offset {
      return [area.outer[:]]
    }
  }
  []
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn nearest_phantom_nodes(
  self,
  coordinate,
  _,
  _,
  _,
  _,
) {
  let found = []
  let mut id = 1U
  for area in self.areas {
    for vertex in area.outer {
      if area.reachable && @geo.great_circle_distance(vertex, coordinate) < 0.5 {
        found.push(@engine_types.PhantomNodeWithDistance::{
          phantom_node: standing_at(vertex, id),
          distance: 0.0,
        })
      }
      id += 2
    }
  }
  found
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_check_sum(
  _,
) {
  0
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_weight_multiplier(
  _,
) {
  10.0
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_timestamp(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_coordinate_of_node(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_osm_node_id_of_node(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_geometry_index(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_component_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_forward_geometry(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_reverse_geometry(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_weight_penalty_for_edge_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_duration_penalty_for_edge_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_forward_weights(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_reverse_weights(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_forward_durations(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_reverse_durations(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_forward_datasources(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_uncompressed_reverse_datasources(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_datasource_name(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_turn_instruction_for_edge_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_travel_mode(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_class_data(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn exclude_node(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_classes(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_edges_in_box(
  _,
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn nearest_phantom_nodes_in_range(
  _,
  _,
  _,
  _,
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn nearest_candidates_with_alternative_from_big_component(
  _,
  _,
  _,
  _,
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn has_lane_data(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_lane_data(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_turn_description(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_name_index(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_name_for_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_ref_for_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_pronunciation_for_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_destinations_for_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_exits_for_id(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_continue_straight_default(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_map_matching_max_speed(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_max_collapse_distance(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_weight_name(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_weight_precision(
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn pre_turn_bearing(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn post_turn_bearing(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_bearing_class(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_entry_class(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn is_left_hand_driving(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn is_segregated(
  _,
  _,
) {
  panic()
}

///|
impl @engine_datafacade.BaseDataFacade for MockAreaFacade with fn get_overrides_that_start_at(
  _,
  _,
) {
  panic()
}

///|
fn departing_from(
  facade : MockAreaFacade,
  coordinate : @geo.Coordinate,
) -> @engine_types.PhantomNodeCandidates? {
  @engine_area.snap_inside_open_area(
    facade,
    coordinate,
    UNRESTRICTED,
    Departure,
  )
}

///|
test "unit_tests/engine/area_snapping.cpp::area_snapping_test/snaps_to_the_vertices_of_a_meshed_area" {
  let facade = MockAreaFacade::{ areas: [mock_square(0, 1000, 0)], }
  guard departing_from(facade, area_test_at(500, 500)) is Some(candidates) else {
    fail("Expected reachable vertices")
  }
  assert_eq(candidates.length(), 4)
}

///|
test "unit_tests/engine/area_snapping.cpp::area_snapping_test/declines_a_coordinate_that_is_in_no_area" {
  let facade = MockAreaFacade::{ areas: [mock_square(0, 1000, 0)], }
  assert_true(departing_from(facade, area_test_at(2000, 2000)) is None)
}

///|
test "unit_tests/engine/area_snapping.cpp::area_snapping_test/looks_past_an_area_that_has_nothing_to_offer" {
  let facade = MockAreaFacade::{
    areas: [mock_square(0, 1000, 0, reachable=false), mock_square(200, 800, 4)],
  }
  guard departing_from(facade, area_test_at(500, 500)) is Some(candidates) else {
    fail("Expected reachable vertices from the second area")
  }
  assert_eq(candidates.length(), 4)
}

///|
test "unit_tests/engine/area_snapping.cpp::area_snapping_test/declines_when_no_area_has_a_reachable_vertex" {
  let facade = MockAreaFacade::{
    areas: [
      mock_square(0, 1000, 0, reachable=false),
      mock_square(200, 800, 4, reachable=false),
    ],
  }
  assert_true(departing_from(facade, area_test_at(500, 500)) is None)
}
