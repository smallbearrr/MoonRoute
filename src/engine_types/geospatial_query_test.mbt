// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/geospatial_query.hpp

///|
struct QueryTestEdge {
  id : UInt32
  u : @base.NodeID
  v : @base.NodeID
  forward : Bool
  reverse : Bool
}

///|
impl @ds.RTreeEdgeData for QueryTestEdge with fn endpoints(self) {
  (self.u, self.v)
}

///|
impl @ds.RTreeEdgeData for QueryTestEdge with fn mask_directions(
  self,
  forward,
  reverse,
) {
  {
    ..self,
    forward: self.forward && forward,
    reverse: self.reverse && reverse,
  }
}

///|
impl @ds.RTreeEdgeData for QueryTestEdge with fn byte_width() {
  12
}

///|
impl @ds.RTreeEdgeData for QueryTestEdge with fn to_bytes(_self) {
  panic()
}

///|
impl @ds.RTreeEdgeData for QueryTestEdge with fn from_bytes(_bytes) {
  raise @base.exception("test tree is in memory")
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
pub impl GeospatialEdgeData for QueryTestEdge with fn forward_segment_id(self) {
  @base.SegmentID::new(self.id, self.forward)
}

///|
pub impl GeospatialEdgeData for QueryTestEdge with fn reverse_segment_id(self) {
  @base.SegmentID::new(self.id + 1, self.reverse)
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
pub impl GeospatialRTree for QueryTestRTree with fn nearest_visit(
  self,
  _coordinate,
  filter,
  terminate,
  visit,
) {
  let mut num_results = 0
  for candidate in self.candidates {
    if terminate(num_results, candidate) {
      break
    }
    let validity = filter(candidate)
    if validity.0 || validity.1 {
      visit(candidate)
      num_results += 1
    }
  }
}

///|
struct QueryTestFacade {
  excluded : UInt32?
  coordinates : ArrayView[@geo.Coordinate]
}

///|
struct QueryTestStaticTree(@ds.StaticRTree[QueryTestEdge])

///|
fn query_test_candidate(
  candidate : @ds.CandidateSegment[QueryTestEdge],
) -> &@engine_types.GeospatialCandidateSegment {
  QueryTestCandidate::{
    edge: candidate.data,
    coordinate: @geo.FloatCoordinate::from_coordinate(
      candidate.fixed_projected_coordinate,
    ),
  }
}

///|
impl GeospatialRTree for QueryTestStaticTree with fn search_in_box(self, bbox) {
  self.0
  .search_in_box(bbox)
  .map(edge => {
    let data : &@engine_types.GeospatialEdgeData = edge
    data
  })
}

///|
impl GeospatialRTree for QueryTestStaticTree with fn search_in_range(
  self,
  input,
  distance,
  filter,
) {
  self.0
  .search_in_range(input, distance, candidate => {
    filter(query_test_candidate(candidate))
  })
  .map(query_test_candidate)
}

///|
impl GeospatialRTree for QueryTestStaticTree with fn nearest(
  self,
  input,
  filter,
  terminate,
) {
  self.0
  .nearest_with_filter(
    input,
    candidate => filter(query_test_candidate(candidate)),
    (count, candidate) => terminate(count, query_test_candidate(candidate)),
  )
  .map(query_test_candidate)
}

///|
impl GeospatialRTree for QueryTestStaticTree with fn nearest_visit(
  self,
  input,
  filter,
  terminate,
  visit,
) {
  self.0.nearest_with_filter_visit(
    input,
    candidate => filter(query_test_candidate(candidate)),
    (count, candidate) => terminate(count, query_test_candidate(candidate)),
    candidate => visit(query_test_candidate(candidate)),
  )
}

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
  id,
) {
  [id, id + 1]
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
  self,
  node_id,
) {
  self.coordinates[node_id.reinterpret_as_int()]
}

///|
pub impl GeospatialDataFacade for QueryTestFacade with fn exclude_node(
  self,
  node_id,
) {
  self.excluded is Some(id) && (node_id == id || node_id == id + 1)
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
  let edge = query_test_edge(1, 0, 1)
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
  let query = @engine_types.GeospatialQuery::new(tree, coordinates, QueryTestFacade::{
    excluded: None,
    coordinates,
  })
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
  let first_edge = query_test_edge(10, 0, 1)
  let second_edge = query_test_edge(20, 0, 1)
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
  let query = @engine_types.GeospatialQuery::new(tree, coordinates, QueryTestFacade::{
    excluded: None,
    coordinates,
  })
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
  let edge = query_test_edge(30, 0, 1)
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
  let query = @engine_types.GeospatialQuery::new(tree, coordinates, QueryTestFacade::{
    excluded: None,
    coordinates,
  })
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

///|
fn snapping_test_coordinate(lon : Int32, lat : Int32) -> @geo.Coordinate {
  @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(lat))
}

///|
fn query_test_edge(id : UInt32, u : UInt32, v : UInt32) -> QueryTestEdge {
  { id, u, v, forward: true, reverse: true, }
}

///|
test "route candidates preserve the shared endpoint order after exclusion" {
  let junction = snapping_test_coordinate(0, 0)
  let coordinates = [
    junction,
    snapping_test_coordinate(-1_000, 0),
    snapping_test_coordinate(1_000, 0),
    snapping_test_coordinate(0, -1_000),
    snapping_test_coordinate(0, 1_000),
  ]
  let edges = [
    query_test_edge(10, 0, 1),
    query_test_edge(20, 0, 2),
    query_test_edge(30, 0, 3),
    query_test_edge(40, 0, 4),
  ]
  let tree = QueryTestStaticTree(
    @ds.StaticRTree::new(
      edges,
      @base.VectorView::new(coordinates),
      branching_factor=2,
      leaf_page_size=32,
    ),
  )
  let query = @engine_types.GeospatialQuery::new(tree, coordinates, QueryTestFacade::{
    excluded: Some(40U),
    coordinates,
  })
  let (nearest, alternative) = query.nearest_candidates_with_alternative_from_big_component(
    junction,
    @geo.UNRESTRICTED,
    None,
    None,
    None,
  )
  assert_eq(nearest.map(node => node.forward_segment_id.id), [30U, 20U, 10U])
  assert_true(alternative.is_empty())
  for node in nearest {
    assert_eq(node.location, junction)
  }
}

///|
test "trip candidates resolve a fixed Mercator tie before projecting the phantom" {
  let input = snapping_test_coordinate(8_912_109, 53_061_471)
  let coordinates = [
    snapping_test_coordinate(8_912_009, 53_061_471),
    snapping_test_coordinate(8_912_209, 53_061_471),
    snapping_test_coordinate(8_912_008, 53_061_468),
    snapping_test_coordinate(8_912_210, 53_061_468),
    snapping_test_coordinate(8_912_009, 53_061_474),
    snapping_test_coordinate(8_912_249, 53_061_474),
  ]
  let edges = [
    query_test_edge(2, 0, 1),
    query_test_edge(10, 2, 3),
    query_test_edge(20, 4, 5),
  ]
  let tree = QueryTestStaticTree(
    @ds.StaticRTree::new(edges, @base.VectorView::new(coordinates)),
  )
  let query = @engine_types.GeospatialQuery::new(tree, coordinates, QueryTestFacade::{
    excluded: Some(2U),
    coordinates,
  })
  // The excluded edge is popped first. Both remaining projections are five
  // fixed Mercator units away, so the heap promotes the southern edge next.
  let (nearest, alternative) = query.nearest_candidates_with_alternative_from_big_component(
    input,
    @geo.UNRESTRICTED,
    None,
    None,
    None,
  )
  assert_eq(nearest.map(node => node.forward_segment_id.id), [10U])
  assert_eq(
    nearest[0].location,
    snapping_test_coordinate(8_912_109, 53_061_468),
  )
  assert_true(alternative.is_empty())
}

///|
test "phantom projection rounds once after the inverse Mercator transform" {
  let input = snapping_test_coordinate(8_912_109, 53_061_471)
  let coordinates = [
    snapping_test_coordinate(8_912_108, 53_061_467),
    snapping_test_coordinate(8_912_113, 53_061_468),
  ]
  let tree = @ds.StaticRTree::new(
    [query_test_edge(2, 0, 1)],
    @base.VectorView::new(coordinates),
  )
  let projected = snapping_test_coordinate(8_912_111, 62_831_547)
  assert_eq(tree.nearest(input, 1)[0].fixed_projected_coordinate, projected)
  let query = @engine_types.GeospatialQuery::new(
    QueryTestStaticTree(tree),
    coordinates,
    QueryTestFacade::{ excluded: None, coordinates, },
  )
  let nearest = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    1,
    None,
    None,
    None,
  )
  assert_eq(
    nearest[0].phantom_node.location,
    snapping_test_coordinate(8_912_111, 53_061_468),
  )
  assert_eq(nearest[0].phantom_node.forward_weight.value(), 5)
  assert_eq(nearest[0].phantom_node.reverse_weight.value(), 5)

  // A tree adapter may expose the floating projection through the trait.
  // The radius predicate still uses the fixed Mercator point.
  let (_, floating) = @geo.project_point_on_segment(
    @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(coordinates[0])),
    @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(coordinates[1])),
    @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(input)),
  )
  let edge : &@engine_types.GeospatialEdgeData = query_test_edge(2, 0, 1)
  let candidate : &@engine_types.GeospatialCandidateSegment = QueryTestCandidate::{
    edge,
    coordinate: floating,
  }
  let floating_query = @engine_types.GeospatialQuery::new(
    QueryTestRTree::{ edge, candidates: [candidate], },
    coordinates,
    QueryTestFacade::{ excluded: None, coordinates, },
  )
  let radius = nearest[0].distance
  assert_true(
    floating_query
    .nearest_phantom_nodes(
      input,
      @geo.UNRESTRICTED,
      1,
      Some(radius),
      None,
      None,
    )
    .is_empty(),
  )
}
