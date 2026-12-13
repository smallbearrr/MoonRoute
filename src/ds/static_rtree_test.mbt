// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/static_rtree.hpp

///|
struct RTreeTestData {
  u : @base.NodeID
  v : @base.NodeID
  forward : Bool
  reverse : Bool
}

///|
pub impl @ds.RTreeEdgeData for RTreeTestData with fn endpoints(self) {
  (self.u, self.v)
}

///|
pub impl @ds.RTreeEdgeData for RTreeTestData with fn mask_directions(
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
pub impl @ds.RTreeEdgeData for RTreeTestData with fn byte_width() {
  10
}

///|
pub impl @ds.RTreeEdgeData for RTreeTestData with fn to_bytes(self) {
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
  ])
}

///|
pub impl @ds.RTreeEdgeData for RTreeTestData with fn from_bytes(bytes) {
  if bytes.length() != 10 {
    raise @base.exception("invalid test edge width")
  }
  let u = bytes[0].to_uint() |
    (bytes[1].to_uint() << 8) |
    (bytes[2].to_uint() << 16) |
    (bytes[3].to_uint() << 24)
  let v = bytes[4].to_uint() |
    (bytes[5].to_uint() << 8) |
    (bytes[6].to_uint() << 16) |
    (bytes[7].to_uint() << 24)
  { u, v, forward: bytes[8] != 0, reverse: bytes[9] != 0, }
}

///|
test "static rtree search and nearest queries" {
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1_000_000), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(1_000_000)),
    @geo.Coordinate::new(
      @geo.FixedLongitude(1_000_000),
      @geo.FixedLatitude(1_000_000),
    ),
  ]
  let edges = [
    RTreeTestData::{ u: 0, v: 1, forward: true, reverse: true, },
    RTreeTestData::{ u: 2, v: 3, forward: true, reverse: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=16,
  )
  assert_eq(tree.leaf_node_size(), 1)
  assert_eq(
    tree
    .search_in_box(
      @geo.RectangleInt2D::new(
        @geo.FixedLongitude(0),
        @geo.FixedLongitude(1_000_000),
        @geo.FixedLatitude(0),
        @geo.FixedLatitude(0),
      ),
    )
    .length(),
    1,
  )
  let nearest = tree.nearest(coordinates[0], 2)
  assert_eq(nearest.length(), 2)
  assert_eq(nearest[0].data.u, 0U)
  let range = tree.search_in_range(coordinates[0], 100.0, candidate => {
    (candidate.data.forward, false)
  })
  assert_eq(range.length(), 1)
  assert_true(range[0].data.forward)
  assert_false(range[0].data.reverse)
}

///|
test "nearest preserves heap order for equal distances across leaves" {
  let junction = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let coordinates = [
    junction,
    @geo.Coordinate::new(@geo.FixedLongitude(-1_000), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1_000), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(-1_000)),
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(1_000)),
  ]
  let edges = [
    RTreeTestData::{ u: 0, v: 1, forward: true, reverse: true, },
    RTreeTestData::{ u: 0, v: 2, forward: true, reverse: true, },
    RTreeTestData::{ u: 0, v: 3, forward: true, reverse: true, },
    RTreeTestData::{ u: 0, v: 4, forward: true, reverse: true, },
  ]
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    branching_factor=2,
    leaf_page_size=32,
  )
  // Pack north, east, south, west. Both leaves and all four segments
  // enter the queue at distance zero. The first leaf holds three segments.
  assert_eq(tree.leaf_node_size(), 3)
  let nearest = tree.nearest(junction, 3)
  assert_eq(
    tree
    .search_in_box(
      @geo.RectangleInt2D::new(
        junction.lon,
        junction.lon,
        junction.lat,
        junction.lat,
      ),
    )
    .map(edge => edge.v),
    [4U, 2U, 3U, 1U],
  )
  assert_eq(nearest.map(candidate => candidate.data.v), [2U, 3U, 4U])
  for candidate in nearest {
    assert_eq(candidate.fixed_projected_coordinate, junction)
  }
}

///|
test "nearest preserves the first equal Hilbert key in sorted input" {
  let junction : @geo.Coordinate = {
    lon: @geo.FixedLongitude(-179_900_000),
    lat: @geo.FixedLatitude(0),
  }
  let coordinates : Array[@geo.Coordinate] = [
    { ..junction, lon: @geo.FixedLongitude(-179_900_100), },
    { ..junction, lon: @geo.FixedLongitude(-179_899_900), },
    { ..junction, lat: @geo.FixedLatitude(-100), },
    { ..junction, lat: @geo.FixedLatitude(100), },
  ]
  let edges = [
    RTreeTestData::{ u: 0, v: 1, forward: true, reverse: true, },
    RTreeTestData::{ u: 2, v: 3, forward: true, reverse: true, },
  ]
  // The first two centroids are the junction. Give the remaining segments
  // distinct equatorial centroids far away and append them in Hilbert order.
  let distant_longitudes = Array::makei(510, i => 1_000 * i)
  let distant_centroids = distant_longitudes.map(lon => {
    @geo.Coordinate::new(@geo.FixedLongitude(lon), junction.lat)
  })
  distant_centroids.sort_by((left, right) => {
    @geo.get_hilbert_code(left).compare(@geo.get_hilbert_code(right))
  })
  let mut previous_key = @geo.get_hilbert_code(junction)
  for centroid in distant_centroids {
    let key = @geo.get_hilbert_code(centroid)
    assert_true(previous_key < key)
    previous_key = key
    let u = coordinates.length().reinterpret_as_uint()
    coordinates.push({
      ..centroid,
      lon: @geo.FixedLongitude(centroid.lon.0 - 100),
    })
    coordinates.push({
      ..centroid,
      lon: @geo.FixedLongitude(centroid.lon.0 + 100),
    })
    edges.push({ u, v: u + 1, forward: true, reverse: true, })
  }
  let tree = @ds.StaticRTree::new(edges, @base.VectorView::new(coordinates))
  let nearest = tree.nearest(junction, 1)
  assert_eq(nearest.length(), 1)
  assert_eq(nearest[0].data.u, 0U)
  assert_eq(nearest[0].fixed_projected_coordinate, junction)
}

///|
fn assert_nearest_with_equal_hilbert_keys(
  segment_count : Int32,
  leaf_page_size : Int32,
  expected_input_index : Int32,
) -> Unit raise {
  let centroids = Array::makei(segment_count, i => {
    @geo.Coordinate::new(@geo.FixedLongitude(1_000 * i), @geo.FixedLatitude(0))
  })
  centroids.sort_by((left, right) => {
    @geo.get_hilbert_code(left).compare(@geo.get_hilbert_code(right))
  })
  let coordinates = []
  let edges : Array[RTreeTestData] = []
  for index in 0..<centroids.length() {
    let rank = match index {
      7 => 8
      8 => 6
      _ => index
    }
    let centroid = centroids[rank]
    let (source, target) = if index == 8 {
      (
        { ..centroid, lat: @geo.FixedLatitude(-100), },
        { ..centroid, lat: @geo.FixedLatitude(100), },
      )
    } else {
      (
        { ..centroid, lon: @geo.FixedLongitude(centroid.lon.0 - 100), },
        { ..centroid, lon: @geo.FixedLongitude(centroid.lon.0 + 100), },
      )
    }
    let u = coordinates.length().reinterpret_as_uint()
    coordinates.push(source)
    coordinates.push(target)
    edges.push({ u, v: u + 1, forward: true, reverse: true, })
  }
  let tree = @ds.StaticRTree::new(
    edges,
    @base.VectorView::new(coordinates),
    leaf_page_size~,
  )
  assert_true(tree.leaf_node_size() >= edges.length())
  let junction = centroids[6]
  let nearest = tree.nearest(junction, 1)
  assert_eq(nearest.length(), 1)
  assert_eq(nearest[0].data.u, edges[expected_input_index].u)
  assert_eq(nearest[0].fixed_projected_coordinate, junction)
}

///|
test "nearest follows partition order for equal Hilbert keys in unsorted input" {
  // Partitioning at rank 256 before sorting the subranges puts input 8
  // before input 6. Both segments project to exactly the same point.
  assert_nearest_with_equal_hilbert_keys(512, 8_192, 8)
}

///|
test "nearest follows serial sort order when the Hilbert partition budget runs out" {
  // Six splits leave 512 entries in the leftmost range. Sorting that
  // range places input 6 before input 8, which share the same projection.
  assert_nearest_with_equal_hilbert_keys(32_768, 524_288, 6)
}
