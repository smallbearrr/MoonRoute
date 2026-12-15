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

///|
test "file-backed queries preserve the bytes of ordered results" {
  let path = "static-rtree-packed-leaves.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let mut seed = 0x20926A8DU
  let random_below = limit => {
    seed = seed * 1664525U + 1013904223U
    (seed >> 8).to_int() % limit
  }
  let coordinate = (lon, lat) => {
    @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(lat))
  }
  let coordinates = Array::makei(120, i => {
    let center_lat = if i < 60 { -34_000_000 } else { 75_000_000 }
    coordinate(
      random_below(200_001) - 100_000,
      center_lat + random_below(200_001) - 100_000,
    )
  })
  let edges : Array[RTreeTestData] = Array::makei(120, i => {
    let group = i / 60
    let u = i.reinterpret_as_uint()
    let v = if i % 11 == 0 {
      u
    } else {
      (group * 60 + random_below(60)).reinterpret_as_uint()
    }
    { u, v, forward: i % 3 != 0, reverse: i % 5 != 0, }
  })
  let coordinates = @base.VectorView::new(coordinates)
  let built = @ds.StaticRTree::build_file(
    edges,
    coordinates,
    path,
    branching_factor=3,
    leaf_page_size=64,
  )
  let (writer, reader) = rtree_test_archive()
  built.write(writer, "rtree")
  let leaves = @ds.StaticRTree::open_file(
    path,
    coordinates,
    bytes => @ds.RTreeEdgeData::from_bytes(bytes),
    branching_factor=3,
    leaf_page_size=64,
  )
  let opened = leaves.read(reader, "rtree")
  let attached = @ds.StaticRTree::from_file_parts(
    @base.VectorView::new(built.search_tree.to_array()),
    @base.VectorView::new(built.level_starts.to_array()),
    path,
    coordinates,
    bytes => @ds.RTreeEdgeData::from_bytes(bytes),
    branching_factor=3,
    leaf_page_size=64,
  )
  let mut decoded = 0
  let packed = @ds.RTreeSearch::from_packed_file(
    built.search_tree,
    built.level_starts,
    path,
    coordinates,
    record_width=10,
    endpoints_offset=0,
    decode=(bytes, offset) => {
      decoded += 1
      {
        u: bytes.unsafe_read_uint32_le(offset),
        v: bytes.unsafe_read_uint32_le(offset + 4),
        forward: bytes[offset + 8] != 0,
        reverse: bytes[offset + 9] != 0,
      }
    },
    mask_directions=(data, forward, reverse) => {
      @ds.RTreeEdgeData::mask_directions(data, forward, reverse)
    },
    branching_factor=3,
    leaf_page_size=64,
  )
  assert_eq(decoded, 0)
  let mut digest = 14695981039346656037UL
  for i in 0..<80 {
    let center_lat = if i % 2 == 0 { -34_000_000 } else { 75_000_000 }
    let query = if i % 10 == 0 {
      coordinates[i]
    } else {
      coordinate(
        random_below(300_001) - 150_000,
        center_lat + random_below(300_001) - 150_000,
      )
    }
    let radius = random_below(35_001)
    let box = @geo.RectangleInt2D::new(
      @geo.FixedLongitude(query.lon.0 - radius),
      @geo.FixedLongitude(query.lon.0 + radius),
      @geo.FixedLatitude(query.lat.0 - radius),
      @geo.FixedLatitude(query.lat.0 + radius),
    )
    let nearest_count = i % 9
    let expected = rtree_query_bytes(built, query, box, nearest_count)
    assert_eq(rtree_query_bytes(opened, query, box, nearest_count), expected)
    assert_eq(rtree_query_bytes(attached, query, box, nearest_count), expected)
    let before_nearest = decoded
    let nearest = packed.nearest(query, nearest_count)
    assert_true(decoded - before_nearest <= nearest_count + 1)
    let before_box = decoded
    let in_box = packed.search_in_box(box)
    assert_eq(decoded - before_box, in_box.length())
    let in_range = packed.search_in_range(query, 2500.0, query_test_directions)
    assert_eq(rtree_result_bytes(nearest, in_range, in_box), expected)
    for byte in expected {
      digest = (digest ^ byte.to_uint64()) * 1099511628211UL
    }
  }
  // Fingerprint of the ordered result bytes from the original object-backed tree.
  assert_eq(digest, 18242840247644654635UL)
}

///|
fn rtree_query_bytes(
  tree : @ds.StaticRTree[RTreeTestData],
  query : @geo.Coordinate,
  box : @geo.RectangleInt2D,
  nearest_count : Int32,
) -> Bytes {
  rtree_result_bytes(
    tree.nearest(query, nearest_count),
    tree.search_in_range(query, 2500.0, query_test_directions),
    tree.search_in_box(box),
  )
}

///|
fn query_test_directions(
  candidate : @ds.CandidateSegment[RTreeTestData],
) -> (Bool, Bool) {
  (candidate.data.u % 2U == 0U, candidate.data.v % 2U == 0U)
}

///|
fn rtree_result_bytes(
  nearest : Array[@ds.CandidateSegment[RTreeTestData]],
  in_range : Array[@ds.CandidateSegment[RTreeTestData]],
  in_box : Array[RTreeTestData],
) -> Bytes {
  let bytes = @buffer.Buffer()
  for candidates in [nearest, in_range] {
    bytes.write_uint_le(candidates.length().reinterpret_as_uint())
    for candidate in candidates {
      let point = candidate.fixed_projected_coordinate
      bytes.write_uint_le(point.lon.0.reinterpret_as_uint())
      bytes.write_uint_le(point.lat.0.reinterpret_as_uint())
      bytes.write_bytesview(@ds.RTreeEdgeData::to_bytes(candidate.data)[:])
    }
  }
  bytes.write_uint_le(in_box.length().reinterpret_as_uint())
  for edge in in_box {
    bytes.write_bytesview(@ds.RTreeEdgeData::to_bytes(edge)[:])
  }
  bytes.to_bytes()
}

///|
fn rtree_test_archive() -> (@ds.ArchiveWriter, @ds.ArchiveReader) {
  let entries : Map[String, Bytes] = Map([])
  let words : Map[String, Array[UInt64]] = Map([])
  let writer : @ds.ArchiveWriter = {
    write_bytes: (name, bytes) => entries[name] = bytes,
    write_words32: (_, _) => fail("unexpected 32-bit entry"),
    write_words64: (name, values) => words[name] = values.to_array(),
  }
  let reader : @ds.ArchiveReader = {
    read_bytes: name => {
      guard entries.get(name) is Some(bytes) else {
        fail("missing entry {name}")
      }
      bytes
    },
    read_words32: (_, _) => fail("unexpected 32-bit entry"),
    read_words64: (name, count) => {
      guard words.get(name) is Some(values) else {
        fail("missing entry {name}")
      }
      assert_eq(values.length(), count)
      values
    },
  }
  (writer, reader)
}

///|
test "RAM index propagates metadata I/O failures" {
  let coordinates = @base.VectorView::new([
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1), @geo.FixedLatitude(1)),
  ])
  let edge = RTreeTestData::{ u: 0, v: 1, forward: true, reverse: false, }
  let first = @ds.StaticRTree::new([edge], coordinates)
  let second = @ds.StaticRTree::new(
    [{ ..edge, forward: false, reverse: true, }],
    coordinates,
  )
  let (writer, reader) = rtree_test_archive()
  first.write(writer, "rtree")
  for entry in ["rtree/search_tree.meta", "rtree/search_tree_level_starts.meta"] {
    let failing_reader : @ds.ArchiveReader = {
      ..reader,
      read_words64: (name, count) => {
        if name == entry {
          raise @base.RuntimeError::RuntimeError(@base.FileReadError, name)
        }
        (reader.read_words64)(name, count)
      },
    }
    try second.read(failing_reader, "rtree") catch {
      @base.RuntimeError::RuntimeError(code, name) => {
        assert_eq(code.value(), @base.FileReadError.value())
        assert_eq(name, entry)
      }
      error => raise error
    } noraise {
      _ => fail("expected RAM index read to fail")
    }
  }
}

///|
test "opening leaf files checks every encoded record" {
  let path = "static-rtree-malformed-leaves.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let write = fn(bytes : Bytes) raise {
    let descriptor = @sys.fileio_open(path, true, true, true, false, false)
    defer @sys.fileio_close(descriptor)
    let size = bytes.length().to_int64()
    assert_eq(@sys.fileio_write(descriptor, bytes, size), size)
  }
  let coordinates : @ds.CoordinateList = @base.VectorView::new([])
  let open = fn() -> @ds.StaticRTree[RTreeTestData] raise {
    @ds.StaticRTree::open_file(path, coordinates, fn(bytes) raise {
      if bytes[0] == 255 {
        raise @base.exception("invalid leaf record")
      }
      @ds.RTreeEdgeData::from_bytes(bytes)
    })
  }
  write(b"")
  assert_eq(open().objects.length(), 0)
  write(b"0123456789x")
  try open() catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "invalid R-tree edge file")
    error => raise error
  } noraise {
    _ => fail("expected leaf file size to be rejected")
  }
  write(b"0123456789\xff123456789")
  try open() catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "invalid leaf record")
    error => raise error
  } noraise {
    _ => fail("expected the decoder to reject the second record")
  }
}

///|
fn serialize_leaf_view(leaves : ArrayView[RTreeTestData]) -> Array[Bytes] {
  [
    for leaf in leaves => @ds.RTreeEdgeData::to_bytes(leaf)
  ]
}

///|
test "file leaves can still be passed to an ArrayView consumer" {
  let path = "static-rtree-leaf-view.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let origin = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let coordinates = @base.VectorView::new([origin])
  let edge = RTreeTestData::{ u: 0, v: 0, forward: true, reverse: false, }
  let built = @ds.StaticRTree::build_file([edge], coordinates, path)
  let opened : @ds.StaticRTree[RTreeTestData] = @ds.StaticRTree::open_file(
    path,
    coordinates,
    bytes => @ds.RTreeEdgeData::from_bytes(bytes),
  )
  assert_eq(
    serialize_leaf_view(opened.objects),
    serialize_leaf_view(built.objects),
  )
  assert_eq(serialize_leaf_view(opened.objects[0:1]), [
    @ds.RTreeEdgeData::to_bytes(edge),
  ])
}

///|
test "queries use the values returned by the decoder at open time" {
  let path = "static-rtree-decoder-quota.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let origin = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let coordinates = @base.VectorView::new([origin])
  let edge = RTreeTestData::{ u: 0, v: 0, forward: true, reverse: false, }
  let built = @ds.StaticRTree::build_file([edge, edge], coordinates, path)
  let mut calls = 0
  let opened = @ds.StaticRTree::from_file_parts(
    @base.VectorView::new(built.search_tree.to_array()),
    @base.VectorView::new(built.level_starts.to_array()),
    path,
    coordinates,
    fn(bytes) raise {
      calls += 1
      if calls > 2 {
        raise @base.exception("decoder quota exhausted")
      }
      let decoded : RTreeTestData = @ds.RTreeEdgeData::from_bytes(bytes)
      { ..decoded, forward: calls == 2, reverse: calls == 1, }
    },
  )
  let expected = [
    @ds.RTreeEdgeData::to_bytes({ ..edge, forward: false, reverse: true, }),
    @ds.RTreeEdgeData::to_bytes(edge),
  ]
  assert_eq(calls, 2)
  assert_eq(serialize_leaf_view(opened.objects), expected)
  let box = @geo.RectangleInt2D::expand_meters(origin, 1.0)
  assert_eq(serialize_leaf_view(opened.search_in_box(box)[:]), expected)
  let candidates = opened.nearest(origin, 2)
  assert_eq(
    [
      for candidate in candidates => @ds.RTreeEdgeData::to_bytes(candidate.data)
    ],
    expected,
  )
  assert_eq(calls, 2)
}
