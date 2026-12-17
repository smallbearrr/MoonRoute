// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/static_rtree.cpp

///|
struct FacadeRTreeEdge {
  u : @base.NodeID
  v : @base.NodeID
  forward : Bool
  reverse : Bool
  is_startpoint : Bool
}

///|
pub impl @ds.RTreeEdgeData for FacadeRTreeEdge with fn endpoints(self) {
  (self.u, self.v)
}

///|
pub impl @ds.RTreeEdgeData for FacadeRTreeEdge with fn mask_directions(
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
pub impl @ds.RTreeEdgeData for FacadeRTreeEdge with fn byte_width() {
  16
}

///|
pub impl @ds.RTreeEdgeData for FacadeRTreeEdge with fn to_bytes(self) {
  Bytes::from_array([
    self.u.to_byte(),
    (self.u >> 8).to_byte(),
    (self.u >> 16).to_byte(),
    (self.u >> 24).to_byte(),
    self.v.to_byte(),
    (self.v >> 8).to_byte(),
    (self.v >> 16).to_byte(),
    (self.v >> 24).to_byte(),
    if self.forward {
      1
    } else {
      0
    },
    if self.reverse {
      1
    } else {
      0
    },
    if self.is_startpoint {
      1
    } else {
      0
    },
    0,
    0,
    0,
    0,
    0,
  ])
}

///|
pub impl @ds.RTreeEdgeData for FacadeRTreeEdge with fn from_bytes(bytes) {
  if bytes.length() != 16 {
    raise @base.exception("invalid edge data width")
  }
  let u = bytes[0].to_uint() |
    (bytes[1].to_uint() << 8) |
    (bytes[2].to_uint() << 16) |
    (bytes[3].to_uint() << 24)
  let v = bytes[4].to_uint() |
    (bytes[5].to_uint() << 8) |
    (bytes[6].to_uint() << 16) |
    (bytes[7].to_uint() << 24)
  {
    u,
    v,
    forward: bytes[8] != 0,
    reverse: bytes[9] != 0,
    is_startpoint: bytes[10] != 0,
  }
}

///|
struct FacadeRTreeRng {
  state : Array[UInt32]
  mut index : Int32
}

///|
fn FacadeRTreeRng::new() -> FacadeRTreeRng {
  let state = Array::make(624, 0U)
  state[0] = 0xdeadbeefU
  for index in 1..<624 {
    let previous = state[index - 1]
    state[index] = 1812433253U * (previous ^ (previous >> 30)) + index.to_uint()
  }
  { state, index: 624, }
}

///|
fn FacadeRTreeRng::next(self : FacadeRTreeRng) -> UInt32 {
  if self.index == 624 {
    for index in 0..<227 {
      let value = (self.state[index] & 0x80000000U) |
        (self.state[index + 1] & 0x7fffffffU)
      self.state[index] = self.state[index + 397] ^
        (value >> 1) ^
        (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    }
    for index in 227..<623 {
      let value = (self.state[index] & 0x80000000U) |
        (self.state[index + 1] & 0x7fffffffU)
      self.state[index] = self.state[index - 227] ^
        (value >> 1) ^
        (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    }
    let value = (self.state[623] & 0x80000000U) | (self.state[0] & 0x7fffffffU)
    self.state[623] = self.state[396] ^
      (value >> 1) ^
      (if (value & 1U) == 0U { 0U } else { 0x9908b0dfU })
    self.index = 0
  }
  let mut value = self.state[self.index]
  self.index += 1
  value = value ^ (value >> 11)
  value = value ^ ((value << 7) & 0x9d2c5680U)
  value = value ^ ((value << 15) & 0xefc60000U)
  value ^ (value >> 18)
}

///|
fn FacadeRTreeRng::next_below(self : FacadeRTreeRng, bound : UInt32) -> UInt32 {
  let threshold = (0U - bound) % bound
  for ;; {
    let product = self.next().to_uint64() * bound.to_uint64()
    if product.to_uint() >= threshold {
      return (product >> 32).to_uint()
    }
  }
}

///|
fn facade_random_graph(
  node_count : Int32,
  edge_count : Int32,
) -> (Array[@geo.Coordinate], Array[FacadeRTreeEdge]) {
  let random = FacadeRTreeRng::new()
  let coordinates : Array[@geo.Coordinate] = []
  for _ in 0..<node_count {
    let longitude = -180_000_000 + random.next_below(360_000_001U).to_int()
    let latitude = -85_000_000 + random.next_below(170_000_001U).to_int()
    coordinates.push(
      @geo.Coordinate::new(
        @geo.FixedLongitude(longitude),
        @geo.FixedLatitude(latitude),
      ),
    )
  }
  let edges : Array[FacadeRTreeEdge] = []
  let used : Map[UInt64, Bool] = {}
  while edges.length() < edge_count {
    let from = random.next_below(node_count.to_uint()).to_int()
    let to = random.next_below(node_count.to_uint()).to_int()
    let low = from.min(to).to_uint64()
    let high = from.max(to).to_uint64()
    let key = (low << 32) | high
    if !used.contains(key) {
      used[key] = true
      edges.push({
        u: from.to_uint(),
        v: to.to_uint(),
        forward: true,
        reverse: true,
        is_startpoint: true,
      })
    }
  }
  (coordinates, edges)
}

///|
fn facade_construct_and_check(
  node_count : Int32,
  edge_count : Int32,
) -> Unit raise {
  let (coordinates, edges) = facade_random_graph(node_count, edge_count)
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=8,
    leaf_page_size=1024,
  )
  for edge in edges {
    let start = tree.nearest(coordinates[edge.u.to_int()], 1)
    assert_eq(start.length(), 1)
    assert_true(start[0].data.u == edge.u || start[0].data.v == edge.u)
    let finish = tree.nearest(coordinates[edge.v.to_int()], 1)
    assert_eq(finish.length(), 1)
    assert_true(finish[0].data.u == edge.v || finish[0].data.v == edge.v)
  }
  let random = FacadeRTreeRng::new()
  for _ in 0..<100 {
    let latitude = -85_000_000 + random.next_below(170_000_001U).to_int()
    let longitude = -180_000_000 + random.next_below(360_000_001U).to_int()
    let query = @geo.Coordinate::new(
      @geo.FixedLongitude(longitude),
      @geo.FixedLatitude(latitude),
    )
    let nearest = tree.nearest(query, 1)
    assert_eq(nearest.length(), 1)
    let actual = @geo.perpendicular_distance(
      coordinates[nearest[0].data.u.to_int()],
      coordinates[nearest[0].data.v.to_int()],
      query,
    )
    let projected_query = @geo.Coordinate::from_float_coordinate(
      @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(query)),
    )
    let mut expected_data = edges[0]
    let (initial_ratio, initial_point) = @geo.project_point_on_segment(
      @geo.from_wgs84(
        @geo.FloatCoordinate::from_coordinate(
          coordinates[expected_data.u.to_int()],
        ),
      ),
      @geo.from_wgs84(
        @geo.FloatCoordinate::from_coordinate(
          coordinates[expected_data.v.to_int()],
        ),
      ),
      @geo.FloatCoordinate::from_coordinate(projected_query),
    )
    let mut expected_ratio = initial_ratio
    let mut expected_point = initial_point
    let mut expected_squared = @geo.squared_euclidean_distance(
      projected_query,
      @geo.Coordinate::from_float_coordinate(expected_point),
    )
    for edge in edges[1:] {
      let (ratio, point) = @geo.project_point_on_segment(
        @geo.from_wgs84(
          @geo.FloatCoordinate::from_coordinate(coordinates[edge.u.to_int()]),
        ),
        @geo.from_wgs84(
          @geo.FloatCoordinate::from_coordinate(coordinates[edge.v.to_int()]),
        ),
        @geo.FloatCoordinate::from_coordinate(projected_query),
      )
      let squared = @geo.squared_euclidean_distance(
        projected_query,
        @geo.Coordinate::from_float_coordinate(point),
      )
      if squared < expected_squared {
        expected_data = edge
        expected_ratio = ratio
        expected_point = point
        expected_squared = squared
      }
    }
    ignore(expected_ratio)
    ignore(expected_point)
    let expected = @geo.perpendicular_distance(
      coordinates[expected_data.u.to_int()],
      coordinates[expected_data.v.to_int()],
      query,
    )
    assert_true((actual - expected).abs() <= 0.0001 / 100.0 * actual.abs())
    assert_true((actual - expected).abs() <= 0.0001 / 100.0 * expected.abs())
  }
}

///|
struct FacadeQueryEdge {
  u : @base.NodeID
  v : @base.NodeID
  forward : Bool
  reverse : Bool
  is_startpoint : Bool
  forward_id : @base.SegmentID
  reverse_id : @base.SegmentID
}

///|
pub impl @ds.RTreeEdgeData for FacadeQueryEdge with fn endpoints(self) {
  (self.u, self.v)
}

///|
pub impl @ds.RTreeEdgeData for FacadeQueryEdge with fn mask_directions(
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
pub impl @ds.RTreeEdgeData for FacadeQueryEdge with fn byte_width() {
  24
}

///|
pub impl @ds.RTreeEdgeData for FacadeQueryEdge with fn to_bytes(self) {
  ignore(self)
  Bytes::from_array(Array::make(24, 0))
}

///|
pub impl @ds.RTreeEdgeData for FacadeQueryEdge with fn from_bytes(bytes) {
  if bytes.length() != 24 {
    raise @base.exception("invalid edge data width")
  }
  ignore(bytes)
  raise @base.exception("query edge serialization is not used")
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn u(self) {
  self.u
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn v(self) {
  self.v
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn forward_segment_id(
  self,
) {
  { ..self.forward_id, enabled: self.forward_id.enabled && self.forward, }
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn reverse_segment_id(
  self,
) {
  { ..self.reverse_id, enabled: self.reverse_id.enabled && self.reverse, }
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn fwd_segment_position(
  _self,
) {
  0
}

///|
pub impl @engine_types.GeospatialEdgeData for FacadeQueryEdge with fn is_startpoint(
  self,
) {
  self.is_startpoint
}

///|
struct FacadeQueryCandidate {
  edge : &@engine_types.GeospatialEdgeData
  coordinate : @geo.Coordinate
}

///|
pub impl @engine_types.GeospatialCandidateSegment for FacadeQueryCandidate with fn data(
  self,
) {
  self.edge
}

///|
pub impl @engine_types.GeospatialCandidateSegment for FacadeQueryCandidate with fn fixed_projected_coordinate(
  self,
) {
  @geo.FloatCoordinate::from_coordinate(self.coordinate)
}

///|
struct FacadeQueryRTree {
  tree : @ds.StaticRTree[FacadeQueryEdge]
}

///|
pub impl @engine_types.GeospatialRTree for FacadeQueryRTree with fn search_in_box(
  self,
  bbox,
) {
  let results : Array[&@engine_types.GeospatialEdgeData] = []
  for edge in self.tree.search_in_box(bbox) {
    let edge_ref : &@engine_types.GeospatialEdgeData = edge
    results.push(edge_ref)
  }
  results
}

///|
pub impl @engine_types.GeospatialRTree for FacadeQueryRTree with fn search_in_range(
  self,
  input_coordinate,
  max_distance,
  filter,
) {
  let results : Array[&@engine_types.GeospatialCandidateSegment] = []
  for
    candidate in self.tree.search_in_range(input_coordinate, max_distance, candidate => {
      let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
      let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
        edge: edge_ref,
        coordinate: candidate.fixed_projected_coordinate,
      }
      filter(wrapped)
    }) {
    let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
    let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
      edge: edge_ref,
      coordinate: candidate.fixed_projected_coordinate,
    }
    results.push(wrapped)
  }
  results
}

///|
pub impl @engine_types.GeospatialRTree for FacadeQueryRTree with fn nearest(
  self,
  input_coordinate,
  filter,
  terminate,
) {
  let results : Array[&@engine_types.GeospatialCandidateSegment] = []
  for
    candidate in self.tree.nearest_with_filter(
      input_coordinate,
      candidate => {
        let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
        let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
          edge: edge_ref,
          coordinate: candidate.fixed_projected_coordinate,
        }
        filter(wrapped)
      },
      (count, candidate) => {
        let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
        let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
          edge: edge_ref,
          coordinate: candidate.fixed_projected_coordinate,
        }
        terminate(count, wrapped)
      },
    ) {
    let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
    let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
      edge: edge_ref,
      coordinate: candidate.fixed_projected_coordinate,
    }
    results.push(wrapped)
  }
  results
}

///|
pub impl @engine_types.GeospatialRTree for FacadeQueryRTree with fn nearest_visit(
  self,
  input_coordinate,
  filter,
  terminate,
  visit,
) {
  self.tree.nearest_with_filter_visit(
    input_coordinate,
    candidate => {
      let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
      let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
        edge: edge_ref,
        coordinate: candidate.fixed_projected_coordinate,
      }
      filter(wrapped)
    },
    (count, candidate) => {
      let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
      let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
        edge: edge_ref,
        coordinate: candidate.fixed_projected_coordinate,
      }
      terminate(count, wrapped)
    },
    candidate => {
      let edge_ref : &@engine_types.GeospatialEdgeData = candidate.data
      let wrapped : &@engine_types.GeospatialCandidateSegment = FacadeQueryCandidate::{
        edge: edge_ref,
        coordinate: candidate.fixed_projected_coordinate,
      }
      visit(wrapped)
    },
  )
}

///|
struct FacadeQueryDataFacade {
  coordinates : ArrayView[@geo.Coordinate]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_geometry_index(
  _self,
  _edge_based_node_id,
) {
  @base.GeometryID::new(0, true)
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_component_id(
  _self,
  _edge_based_node_id,
) {
  @base.ComponentID::{ id: 1, is_tiny: false, }
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_uncompressed_forward_geometry(
  _self,
  _id,
) {
  [0U, 1U]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_uncompressed_forward_weights(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_uncompressed_reverse_weights(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_uncompressed_forward_durations(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_uncompressed_reverse_durations(
  _self,
  _id,
) {
  [@base.to_alias(10U)]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn get_coordinate_of_node(
  self,
  node_id,
) {
  self.coordinates[node_id.to_int()]
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn exclude_node(
  _self,
  _edge_based_node_id,
) {
  false
}

///|
pub impl @engine_types.GeospatialDataFacade for FacadeQueryDataFacade with fn is_left_hand_driving(
  _self,
  _edge_based_node_id,
) {
  false
}

///|
fn facade_query_fixture(
  coordinates : Array[@geo.Coordinate],
  edges : Array[FacadeQueryEdge],
) -> @engine_types.GeospatialQuery[FacadeQueryRTree, FacadeQueryDataFacade] raise {
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  @engine_types.GeospatialQuery::new(FacadeQueryRTree::{ tree, }, coordinates, FacadeQueryDataFacade::{
    coordinates,
  })
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_tiny" {
  facade_construct_and_check(10, 30)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_half_leaf_test" {
  facade_construct_and_check(192, 32)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_full_leaf_test" {
  facade_construct_and_check(320, 64)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_two_leaves_test" {
  facade_construct_and_check(640, 128)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_branch_test" {
  facade_construct_and_check(1536, 512)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/construct_multiple_levels_test" {
  facade_construct_and_check(1536, 1024)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/regression_test" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(40.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(5.0),
      @geo.FloatLatitude(35.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(5.0),
      @geo.FloatLatitude(5.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(10.0),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(10.0),
      @geo.FloatLatitude(20.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(5.0),
      @geo.FloatLatitude(20.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(100.0),
      @geo.FloatLatitude(40.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(105.0),
      @geo.FloatLatitude(35.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(105.0),
      @geo.FloatLatitude(5.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(110.0),
      @geo.FloatLatitude(0.0),
    ),
  ]
  let edges = [
    { u: 0U, v: 1U, forward: true, reverse: true, is_startpoint: true, },
    { u: 2U, v: 3U, forward: true, reverse: true, is_startpoint: true, },
    { u: 4U, v: 5U, forward: true, reverse: true, is_startpoint: true, },
    { u: 6U, v: 7U, forward: true, reverse: true, is_startpoint: true, },
    { u: 8U, v: 9U, forward: true, reverse: true, is_startpoint: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  let input = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(55.1),
    @geo.FloatLatitude(20.0),
  )
  let actual = tree.nearest(input, 1)
  assert_eq(actual.length(), 1)
  assert_true(actual[0].data.u == 4U && actual[0].data.v == 5U)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/radius_regression_test" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(10.0),
      @geo.FloatLatitude(10.0),
    ),
  ]
  let edges = [
    { u: 0U, v: 1U, forward: true, reverse: true, is_startpoint: true, },
    { u: 1U, v: 0U, forward: true, reverse: true, is_startpoint: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  let input = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(5.2),
    @geo.FloatLatitude(5.0),
  )
  let query_edges = [
    FacadeQueryEdge::{
      u: 0U,
      v: 1U,
      forward: true,
      reverse: true,
      is_startpoint: true,
      forward_id: @base.SegmentID::new(1U, true),
      reverse_id: @base.SegmentID::new(0U, true),
    },
    FacadeQueryEdge::{
      u: 1U,
      v: 0U,
      forward: true,
      reverse: true,
      is_startpoint: true,
      forward_id: @base.SegmentID::new(0U, true),
      reverse_id: @base.SegmentID::new(1U, true),
    },
  ]
  let query = facade_query_fixture(coordinates, query_edges)
  let without_result_limit = query.nearest_phantom_nodes_within_distance(
    input,
    @geo.UNRESTRICTED,
    0.01,
    None,
    Some(true),
  )
  assert_eq(without_result_limit.length(), 0)
  let limited_by_result_count = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    1,
    Some(0.01),
    None,
    Some(true),
  )
  assert_eq(limited_by_result_count.length(), 0)
  let results = tree.search_in_range(input, 0.01, candidate => {
    let nearest_wgs84 = @geo.to_wgs84(
      @geo.FloatCoordinate::from_coordinate(
        candidate.fixed_projected_coordinate,
      ),
    )
    let nearest_coordinate = @geo.Coordinate::from_float_coordinate(
      nearest_wgs84,
    )
    let within_radius = @geo.great_circle_distance(input, nearest_coordinate) <=
      0.01
    (within_radius, within_radius)
  })
  assert_eq(results.length(), 0)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/permissive_edge_snapping" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.001),
      @geo.FloatLatitude(0.001),
    ),
  ]
  let edges = [
    { u: 0U, v: 1U, forward: true, reverse: true, is_startpoint: true, },
    { u: 1U, v: 0U, forward: true, reverse: false, is_startpoint: false, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  let input = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(0.0005),
    @geo.FloatLatitude(0.0005),
  )
  let ordinary = tree.search_in_range(input, 1000.0, candidate => {
    let use_segment = candidate.data.is_startpoint
    (
      candidate.data.forward && use_segment,
      candidate.data.reverse && use_segment,
    )
  })
  assert_eq(ordinary.length(), 1)
  let all_edges = tree.search_in_range(input, 1000.0, candidate => {
    (candidate.data.forward, candidate.data.reverse)
  })
  assert_eq(all_edges.length(), 2)
  let narrow_ordinary = tree.search_in_range(input, 10.0, candidate => {
    let use_segment = candidate.data.is_startpoint
    (
      candidate.data.forward && use_segment,
      candidate.data.reverse && use_segment,
    )
  })
  assert_eq(narrow_ordinary.length(), 1)
  let narrow_all = tree.search_in_range(input, 10.0, candidate => {
    (candidate.data.forward, candidate.data.reverse)
  })
  assert_eq(narrow_all.length(), 2)
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/bearing_tests" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(10.0),
      @geo.FloatLatitude(10.0),
    ),
  ]
  let edges = [
    { u: 0U, v: 1U, forward: true, reverse: true, is_startpoint: true, },
    { u: 1U, v: 0U, forward: true, reverse: true, is_startpoint: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  let input = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(5.1),
    @geo.FloatLatitude(5.0),
  )
  let query_edges = [
    FacadeQueryEdge::{
      u: 0U,
      v: 1U,
      forward: true,
      reverse: true,
      is_startpoint: true,
      forward_id: @base.SegmentID::new(1U, true),
      reverse_id: @base.SegmentID::new(0U, true),
    },
    FacadeQueryEdge::{
      u: 1U,
      v: 0U,
      forward: true,
      reverse: true,
      is_startpoint: true,
      forward_id: @base.SegmentID::new(0U, true),
      reverse_id: @base.SegmentID::new(1U, true),
    },
  ]
  let query = facade_query_fixture(coordinates, query_edges)
  let no_bearing_matches = tree.nearest(input, 2)
  assert_eq(no_bearing_matches.length(), 2)
  assert_eq(no_bearing_matches[1].data.u, 1U)
  assert_eq(no_bearing_matches[1].data.v, 0U)
  let facade_no_bearing = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    5,
    None,
    None,
    Some(false),
  )
  assert_eq(facade_no_bearing.length(), 2)
  assert_eq(facade_no_bearing[1].phantom_node.forward_segment_id.id, 0U)
  assert_eq(facade_no_bearing[1].phantom_node.reverse_segment_id.id, 1U)
  let facade_bearing_270 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    5,
    None,
    Some(@geo.Bearing::{ bearing: 270, range: 10, }),
    Some(false),
  )
  assert_eq(facade_bearing_270.length(), 0)
  let facade_bearing_45 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    5,
    None,
    Some(@geo.Bearing::{ bearing: 45, range: 10, }),
    Some(false),
  )
  assert_eq(facade_bearing_45.length(), 2)
  assert_true(facade_bearing_45[0].phantom_node.forward_segment_id.enabled)
  assert_false(facade_bearing_45[0].phantom_node.reverse_segment_id.enabled)
  assert_eq(facade_bearing_45[0].phantom_node.forward_segment_id.id, 1U)
  assert_false(facade_bearing_45[1].phantom_node.forward_segment_id.enabled)
  assert_true(facade_bearing_45[1].phantom_node.reverse_segment_id.enabled)
  assert_eq(facade_bearing_45[1].phantom_node.reverse_segment_id.id, 1U)
  let bearing_270_matches = tree.nearest_with_filter(
    input,
    candidate => {
      let forward_bearing = @geo.bearing(
        coordinates[candidate.data.u.to_int()],
        coordinates[candidate.data.v.to_int()],
      )
      let rounded = (forward_bearing + 0.5).to_int()
      let backward_bearing = if forward_bearing + 180.0 > 360.0 {
        forward_bearing - 180.0
      } else {
        forward_bearing + 180.0
      }
      let forward = @geo.check_in_bounds(rounded, 270, 10) &&
        candidate.data.forward
      let reverse = @geo.check_in_bounds(
          (backward_bearing + 0.5).to_int(),
          270,
          10,
        ) &&
        candidate.data.reverse
      (forward, reverse)
    },
    (count, _) => count >= 2,
  )
  assert_eq(bearing_270_matches.length(), 0)
  let bearing_45_matches = tree.nearest_with_filter(
    input,
    candidate => {
      let forward_bearing = @geo.bearing(
        coordinates[candidate.data.u.to_int()],
        coordinates[candidate.data.v.to_int()],
      )
      let rounded = (forward_bearing + 0.5).to_int()
      let backward_bearing = if forward_bearing + 180.0 > 360.0 {
        forward_bearing - 180.0
      } else {
        forward_bearing + 180.0
      }
      let forward = @geo.check_in_bounds(rounded, 45, 10) &&
        candidate.data.forward
      let reverse = @geo.check_in_bounds(
          (backward_bearing + 0.5).to_int(),
          45,
          10,
        ) &&
        candidate.data.reverse
      (forward, reverse)
    },
    (count, _) => count >= 2,
  )
  assert_eq(bearing_45_matches.length(), 2)
  assert_true(bearing_45_matches[0].data.forward)
  assert_false(bearing_45_matches[0].data.reverse)
  assert_eq(bearing_45_matches[0].data.v, 1U)
  assert_false(bearing_45_matches[1].data.forward)
  assert_true(bearing_45_matches[1].data.reverse)
  assert_eq(bearing_45_matches[1].data.u, 1U)

  let all_edges_without_distance_limit = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    11000,
    None,
    None,
    Some(true),
  )
  assert_eq(all_edges_without_distance_limit.length(), 2)
  let all_edges_with_distance_limit = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    10,
    Some(11000.0),
    None,
    Some(true),
  )
  assert_eq(all_edges_with_distance_limit.length(), 2)
  let all_edges_bearing_270 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    11000,
    None,
    Some(@geo.Bearing::{ bearing: 270, range: 10, }),
    Some(true),
  )
  assert_eq(all_edges_bearing_270.length(), 0)
  let all_edges_limited_bearing_270 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    10,
    Some(11000.0),
    Some(@geo.Bearing::{ bearing: 270, range: 10, }),
    Some(true),
  )
  assert_eq(all_edges_limited_bearing_270.length(), 0)
  let all_edges_bearing_45 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    11000,
    None,
    Some(@geo.Bearing::{ bearing: 45, range: 10, }),
    Some(true),
  )
  assert_eq(all_edges_bearing_45.length(), 2)
  assert_true(all_edges_bearing_45[0].phantom_node.forward_segment_id.enabled)
  assert_false(all_edges_bearing_45[0].phantom_node.reverse_segment_id.enabled)
  assert_eq(all_edges_bearing_45[0].phantom_node.forward_segment_id.id, 1U)
  assert_false(all_edges_bearing_45[1].phantom_node.forward_segment_id.enabled)
  assert_true(all_edges_bearing_45[1].phantom_node.reverse_segment_id.enabled)
  assert_eq(all_edges_bearing_45[1].phantom_node.reverse_segment_id.id, 1U)
  let all_edges_limited_bearing_45 = query.nearest_phantom_nodes(
    input,
    @geo.UNRESTRICTED,
    10,
    Some(11000.0),
    Some(@geo.Bearing::{ bearing: 45, range: 10, }),
    Some(true),
  )
  assert_eq(all_edges_limited_bearing_45.length(), 2)
  assert_true(
    all_edges_limited_bearing_45[0].phantom_node.forward_segment_id.enabled,
  )
  assert_false(
    all_edges_limited_bearing_45[0].phantom_node.reverse_segment_id.enabled,
  )
  assert_eq(
    all_edges_limited_bearing_45[0].phantom_node.forward_segment_id.id,
    1U,
  )
  assert_false(
    all_edges_limited_bearing_45[1].phantom_node.forward_segment_id.enabled,
  )
  assert_true(
    all_edges_limited_bearing_45[1].phantom_node.reverse_segment_id.enabled,
  )
  assert_eq(
    all_edges_limited_bearing_45[1].phantom_node.reverse_segment_id.id,
    1U,
  )
}

///|
test "unit_tests/util/static_rtree.cpp::static_rtree/bbox_search_tests" {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(1.0),
      @geo.FloatLatitude(1.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(2.0),
      @geo.FloatLatitude(2.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(3.0),
      @geo.FloatLatitude(3.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(4.0),
      @geo.FloatLatitude(4.0),
    ),
  ]
  let edges = [
    { u: 0U, v: 1U, forward: true, reverse: true, is_startpoint: true, },
    { u: 1U, v: 2U, forward: true, reverse: true, is_startpoint: true, },
    { u: 2U, v: 3U, forward: true, reverse: true, is_startpoint: true, },
    { u: 3U, v: 4U, forward: true, reverse: true, is_startpoint: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=2048,
  )
  let first = tree.search_in_box(
    @geo.RectangleInt2D::from_floating(
      @geo.FloatLongitude(0.5),
      @geo.FloatLongitude(1.5),
      @geo.FloatLatitude(0.5),
      @geo.FloatLatitude(1.5),
    ),
  )
  assert_eq(first.length(), 2)
  let second = tree.search_in_box(
    @geo.RectangleInt2D::from_floating(
      @geo.FloatLongitude(1.5),
      @geo.FloatLongitude(3.5),
      @geo.FloatLatitude(1.5),
      @geo.FloatLatitude(3.5),
    ),
  )
  assert_eq(second.length(), 3)
}
