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
