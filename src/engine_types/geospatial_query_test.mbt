// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/geospatial_query.hpp

///|
struct QueryTestEdge {
  id : UInt32
  u : @base.NodeID
  v : @base.NodeID
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn u(self) {
  self.u
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn v(self) {
  self.v
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn forward_segment_id(_self) {
  @base.SegmentID::new(_self.id, true)
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn reverse_segment_id(_self) {
  @base.SegmentID::new(_self.id + 1, true)
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn fwd_segment_position(
  _self,
) {
  0
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn is_startpoint(_self) {
  true
}

///|
struct QueryTestCandidate {
  edge : &@engine_types.GeospatialEdgeData
  coordinate : @geo.FloatCoordinate
}

///|
pub impl GeospatialCandidateSegment for QueryTestCandidate with fn data(self) {
  self.edge
}

///|
pub impl GeospatialCandidateSegment for QueryTestCandidate with fn fixed_projected_coordinate(
  _self,
) {
  _self.coordinate
}

///|
struct QueryTestRTree {
  edge : &@engine_types.GeospatialEdgeData
  candidates : Array[&@engine_types.GeospatialCandidateSegment]
}

///|
pub impl GeospatialRTree for QueryTestRTree with fn search_in_box(self, _bbox) {
  [self.edge]
}

///|
pub impl GeospatialRTree for QueryTestRTree with fn search_in_range(
  self,
  _coordinate,
  _distance,
  filter,
) {
  let results : Array[&@engine_types.GeospatialCandidateSegment] = []
  for candidate in self.candidates {
    let validity = filter(candidate)
    if validity.0 || validity.1 {
      results.push(candidate)
    }
  }
  results
}

///|
pub impl GeospatialRTree for QueryTestRTree with fn nearest(
  self,
  _coordinate,
  filter,
  terminate,
) {
  let results : Array[&@engine_types.GeospatialCandidateSegment] = []
  let mut num_results = 0
  for candidate in self.candidates {
    if terminate(num_results, candidate) {
      break
    }
    let validity = filter(candidate)
    if validity.0 || validity.1 {
      results.push(candidate)
      num_results += 1
    }
  }
  results
}

///|
struct QueryTestFacade {}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_geometry_index(
  _self,
  _node_id,
) {
  @base.GeometryID::new(0, true)
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_component_id(
  _self,
  _node_id,
) {
  @base.ComponentID::{ id: @base.INVALID_COMPONENTID, is_tiny: false, }
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_uncompressed_forward_geometry(
  _self,
  _id,
) {
  [0, 1]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_uncompressed_forward_weights(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_uncompressed_reverse_weights(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_uncompressed_forward_durations(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_uncompressed_reverse_durations(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn get_coordinate_of_node(
  _self,
  _node_id,
) {
  @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0))
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn exclude_node(
  _self,
  _node_id,
) {
  false
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn is_left_hand_driving(
  _self,
  _node_id,
) {
  false
}

///|
test "GeospatialQuery accepts a generic tree implementation" {
  let edge = QueryTestEdge::{ id: 1, u: 0, v: 1, }
  let edge_ref : &@engine_types.GeospatialEdgeData = edge
  let candidate = QueryTestCandidate::{
    edge: edge_ref,
    coordinate: @geo.FloatCoordinate::new(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
  }
  let candidate_ref : &@engine_types.GeospatialCandidateSegment = candidate
  let tree = QueryTestRTree::{ edge: edge_ref, candidates: [candidate_ref], }
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1_000_000), @geo.FixedLatitude(0)),
  ]
  let query = GeospatialQuery::new(tree, coordinates, QueryTestFacade::{ })
  assert_eq(query.search(@geo.RectangleInt2D::default()).length(), 1)
  let nearest = query.nearest_phantom_nodes_within_distance(
    coordinates[0],
    @geo.UNRESTRICTED,
    100.0,
    None,
    None,
  )
  assert_eq(nearest.length(), 1)
  assert_eq(nearest[0].phantom_node.forward_segment_id.id, 1U)
  let limited = query.nearest_phantom_nodes(
    coordinates[0],
    @geo.UNRESTRICTED,
    1,
    None,
    None,
    None,
  )
  assert_eq(limited.length(), 1)
  assert_eq(
    query.nearest_candidates_with_alternative_from_big_component(
      coordinates[0],
      @geo.UNRESTRICTED,
      None,
      None,
      None,
    ).0.length(),
    1,
  )
}

///|
test "nearest candidate grouping uses fixed projected coordinates" {
  let first_edge = QueryTestEdge::{ id: 10, u: 0, v: 1, }
  let second_edge = QueryTestEdge::{ id: 20, u: 0, v: 1, }
  let first_edge_ref : &@engine_types.GeospatialEdgeData = first_edge
  let second_edge_ref : &@engine_types.GeospatialEdgeData = second_edge
  let first_candidate = QueryTestCandidate::{
    edge: first_edge_ref,
    coordinate: @geo.FloatCoordinate::new(
      @geo.FloatLongitude(1.0000001),
      @geo.FloatLatitude(0.0),
    ),
  }
  let second_candidate = QueryTestCandidate::{
    edge: second_edge_ref,
    coordinate: @geo.FloatCoordinate::new(
      @geo.FloatLongitude(1.0000002),
      @geo.FloatLatitude(0.0),
    ),
  }
  let first_ref : &@engine_types.GeospatialCandidateSegment = first_candidate
  let second_ref : &@engine_types.GeospatialCandidateSegment = second_candidate
  let tree = QueryTestRTree::{
    edge: first_edge_ref,
    candidates: [first_ref, second_ref],
  }
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1_000_000), @geo.FixedLatitude(0)),
  ]
  let query = GeospatialQuery::new(tree, coordinates, QueryTestFacade::{ })
  let alternatives = query.nearest_candidates_with_alternative_from_big_component(
    coordinates[0],
    @geo.UNRESTRICTED,
    None,
    None,
    None,
  )
  assert_eq(
    @geo.to_fixed_longitude(@geo.FloatLongitude(1.0000001)),
    @geo.to_fixed_longitude(@geo.FloatLongitude(1.0000002)),
  )
  assert_eq(alternatives.0.length(), 2)
}

///|
test "phantom bearing conversion truncates fractional degrees" {
  let edge = QueryTestEdge::{ id: 30, u: 0, v: 1, }
  let edge_ref : &@engine_types.GeospatialEdgeData = edge
  let candidate = QueryTestCandidate::{
    edge: edge_ref,
    coordinate: @geo.FloatCoordinate::new(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
  }
  let candidate_ref : &@engine_types.GeospatialCandidateSegment = candidate
  let tree = QueryTestRTree::{ edge: edge_ref, candidates: [candidate_ref], }
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1_000), @geo.FixedLatitude(2_000)),
  ]
  let query = GeospatialQuery::new(tree, coordinates, QueryTestFacade::{ })
  let nearest = query.nearest_phantom_nodes(
    coordinates[0],
    @geo.UNRESTRICTED,
    1,
    None,
    None,
    None,
  )
  assert_eq(@geo.bearing(coordinates[0], coordinates[1]).to_int(), 26)
  assert_eq(nearest[0].phantom_node.bearing.to_int(), 26)
}
