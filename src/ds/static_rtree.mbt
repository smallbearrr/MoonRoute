// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/static_rtree.hpp

///|
pub using @geo {type RectangleInt2D as Rectangle}

///|
pub type CoordinateList = @base.VectorView[@geo.Coordinate]

///|
pub const LEAF_PAGE_SIZE : Int32 = 4096

///|
fn encode_rtree_i32(value : Int32) -> Bytes {
  let bits = value.reinterpret_as_uint()
  Bytes::from_array([
    (bits & 255U).to_byte(),
    ((bits >> 8) & 255U).to_byte(),
    ((bits >> 16) & 255U).to_byte(),
    ((bits >> 24) & 255U).to_byte(),
  ])
}

///|
fn decode_rtree_i32(bytes : BytesView) -> Int32 {
  let mut bits = 0U
  for index, byte in bytes {
    bits = bits | (byte.to_uint() << (index * 8))
  }
  bits.reinterpret_as_int()
}

///|
/// Segment data supplies endpoint indices and returns a copy with the requested
/// directions disabled. A direction that is already disabled stays disabled.
pub(open) trait RTreeEdgeData {
  fn endpoints(Self) -> (@base.NodeID, @base.NodeID)
  fn mask_directions(Self, Bool, Bool) -> Self
  fn byte_width() -> Int32
  fn to_bytes(Self) -> Bytes
  fn from_bytes(BytesView) -> Self raise
}

///|
pub(all) struct CandidateSegment[Data] {
  fixed_projected_coordinate : @geo.Coordinate
  data : Data
}

///|
#valtype
pub(all) struct TreeIndex {
  level : Int32
  offset : Int32
}

///|
pub(all) struct TreeNode {
  minimum_bounding_rectangle : Rectangle
}

///|
pub struct StaticRTree[Data] {
  coordinates : ArrayView[@geo.Coordinate]
  objects : ArrayView[Data]
  search_tree : ArrayView[TreeNode]
  level_starts : ArrayView[UInt64]
  branching_factor : Int32
  leaf_node_size : Int32
  priv search : RTreeSearch[Data]
}

///|
/// Queries a static index without exposing its leaf storage.
pub struct RTreeSearch[Data] {
  priv coordinates : RTreeCoordinates
  priv leaf_count : Int32
  priv endpoints_at : (Int32) -> UInt64
  priv data_at : (Int32) -> Data
  priv mask_directions : (Data, Bool, Bool) -> Data
  priv search_tree : ArrayView[TreeNode]
  priv level_starts : ArrayView[UInt64]
  priv branching_factor : Int32
  priv leaf_node_size : Int32
  priv nearest_queue : RTreeQueue
  priv mut nearest_query_active : Bool
}

///|
priv enum RTreeCoordinates {
  FlatCoordinates(FixedArray[Int32], FixedArray[Int32], FixedArray[Double])
}

///|
fn RTreeCoordinates::flatten(coordinates : ArrayView[@geo.Coordinate]) -> Self {
  let longitudes = FixedArray::make(coordinates.length(), 0)
  let latitudes = FixedArray::make(coordinates.length(), 0)
  let projected_latitudes = FixedArray::make(coordinates.length(), 0.0)
  for index, coordinate in coordinates {
    longitudes[index] = coordinate.lon.0
    latitudes[index] = coordinate.lat.0
    projected_latitudes[index] = @geo.lat_to_y_approx(
      @geo.to_floating_latitude(coordinate.lat),
    )
  }
  FlatCoordinates(longitudes, latitudes, projected_latitudes)
}

///|
fn RTreeCoordinates::longitude(self : Self, index : Int32) -> Int32 {
  match self {
    FlatCoordinates(longitudes, _, _) => longitudes[index]
  }
}

///|
fn RTreeCoordinates::latitude(self : Self, index : Int32) -> Int32 {
  match self {
    FlatCoordinates(_, latitudes, _) => latitudes[index]
  }
}

///|
fn RTreeCoordinates::projected_latitude(self : Self, index : Int32) -> Double {
  match self {
    FlatCoordinates(_, _, projected_latitudes) => projected_latitudes[index]
  }
}

///|
pub fn[Data] StaticRTree::leaf_node_size(self : StaticRTree[Data]) -> Int32 {
  self.leaf_node_size
}

///|
fn rtree_leaf_capacity(
  page_size : Int32,
  edge_width : Int32,
  branching_factor : Int32,
) -> Int32 raise @base.Exception {
  if branching_factor < 2 ||
    edge_width < 1 ||
    page_size < edge_width ||
    (page_size & (page_size - 1)) != 0 {
    raise @base.exception("invalid R-tree branching factor or leaf page size")
  }
  page_size / edge_width
}

///|
fn project_rtree_coordinate(
  coordinate : @geo.Coordinate,
) -> @geo.FloatCoordinate {
  @geo.from_wgs84(@geo.FloatCoordinate::from_coordinate(coordinate))
}

///|
fn rtree_segment_bounds(u : @geo.Coordinate, v : @geo.Coordinate) -> Rectangle {
  Rectangle::new(
    @geo.FixedLongitude(u.lon.0.min(v.lon.0)),
    @geo.FixedLongitude(u.lon.0.max(v.lon.0)),
    @geo.FixedLatitude(u.lat.0.min(v.lat.0)),
    @geo.FixedLatitude(u.lat.0.max(v.lat.0)),
  )
}

///|
fn[Data : RTreeEdgeData] rtree_endpoints(
  coordinates : ArrayView[@geo.Coordinate],
  data : Data,
) -> (@geo.Coordinate, @geo.Coordinate) {
  let (u, v) = Data::endpoints(data)
  (coordinates[u.reinterpret_as_int()], coordinates[v.reinterpret_as_int()])
}

///|
fn[Data : RTreeEdgeData] StaticRTree::with_leaves(
  coordinates : ArrayView[@geo.Coordinate],
  objects : ArrayView[Data],
  search_tree : ArrayView[TreeNode],
  level_starts : ArrayView[UInt64],
  branching_factor : Int32,
  leaf_node_size : Int32,
) -> StaticRTree[Data] {
  let search = {
    coordinates: RTreeCoordinates::flatten(coordinates),
    leaf_count: objects.length(),
    endpoints_at: index => {
      let (u, v) = Data::endpoints(objects[index])
      u.to_uint64() | (v.to_uint64() << 32)
    },
    data_at: index => objects[index],
    mask_directions: (data, forward, reverse) => {
      Data::mask_directions(data, forward, reverse)
    },
    search_tree,
    level_starts,
    branching_factor,
    leaf_node_size,
    nearest_queue: RTreeQueue::new(),
    nearest_query_active: false,
  }
  {
    coordinates,
    objects,
    search_tree,
    level_starts,
    branching_factor,
    leaf_node_size,
    search,
  }
}

///|
const HILBERT_SORT_GRAIN_SIZE : Int32 = 500

///|
// With one worker, the initial split and five levels of local partitioning
// precede the serial sort. The cutoff affects the order of equal keys.
const HILBERT_SORT_PARTITION_DEPTH : Int32 = 6

///|
fn hilbert_median_index(
  keys : Array[(UInt64, Int32)],
  left : Int32,
  middle : Int32,
  right : Int32,
) -> Int32 {
  let a = keys[left].0
  let b = keys[middle].0
  let c = keys[right].0
  if a < b {
    if b < c {
      middle
    } else if a < c {
      right
    } else {
      left
    }
  } else if c < b {
    middle
  } else if c < a {
    right
  } else {
    left
  }
}

///|
fn partition_hilbert_keys(
  keys : Array[(UInt64, Int32)],
  first : Int32,
  end : Int32,
) -> Int32 {
  let step = (end - first) / 8
  let sample_left = hilbert_median_index(
    keys,
    first,
    first + step,
    first + 2 * step,
  )
  let sample_middle = hilbert_median_index(
    keys,
    first + 3 * step,
    first + 4 * step,
    first + 5 * step,
  )
  let sample_right = hilbert_median_index(
    keys,
    first + 6 * step,
    first + 7 * step,
    end - 1,
  )
  let pivot_index = hilbert_median_index(
    keys, sample_left, sample_middle, sample_right,
  )
  keys.swap(first, pivot_index)
  let pivot = keys[first].0
  let mut low = first
  let mut high = end
  // Scan from the right first. Both scans stop on equal keys, which can
  // exchange positions before the pivot is placed between the subranges.
  for ;; {
    high -= 1
    while pivot < keys[high].0 {
      high -= 1
    }
    while low < high {
      low += 1
      if keys[low].0 >= pivot {
        break
      }
    }
    if low == high {
      break
    }
    keys.swap(low, high)
  }
  keys.swap(first, high)
  high
}

///|
fn sort_hilbert_subranges(
  keys : Array[(UInt64, Int32)],
  scratch : Array[(UInt64, Int32)],
  start : Int32,
  stop : Int32,
  partition_depth : Int32,
) -> Unit {
  let mut first = start
  let mut end = stop
  let mut remaining_depth = partition_depth
  while remaining_depth > 0 && end - first >= HILBERT_SORT_GRAIN_SIZE {
    remaining_depth -= 1
    let pivot = partition_hilbert_keys(keys, first, end)
    // Recurse on the smaller side to bound the stack on skewed partitions.
    if pivot - first < end - pivot - 1 {
      sort_hilbert_subranges(keys, scratch, first, pivot, remaining_depth)
      first = pivot + 1
    } else {
      sort_hilbert_subranges(keys, scratch, pivot + 1, end, remaining_depth)
      end = pivot
    }
  }
  if end - first > 1 {
    scratch.clear()
    for index in first..<end {
      scratch.push(keys[index])
    }
    @base.std_sort(scratch, (left, right) => left.0 < right.0)
    for index, item in scratch {
      keys[first + index] = item
    }
  }
}

///|
fn sort_hilbert_keys(keys : Array[(UInt64, Int32)]) -> Unit {
  if keys.length() < HILBERT_SORT_GRAIN_SIZE {
    @base.std_sort(keys, (left, right) => left.0 < right.0)
    return
  }
  // Preserve equal keys in an already sorted input. A descending pair
  // triggers partitioning of the entire range before the serial sorts.
  for index in 1..<keys.length() {
    if keys[index].0 < keys[index - 1].0 {
      sort_hilbert_subranges(
        keys,
        Array(capacity=HILBERT_SORT_GRAIN_SIZE - 1),
        0,
        keys.length(),
        HILBERT_SORT_PARTITION_DEPTH,
      )
      return
    }
  }
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::new(
  input : ArrayView[Data],
  coordinates : CoordinateList,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> StaticRTree[Data] raise {
  let leaf_node_size = rtree_leaf_capacity(
    leaf_page_size,
    Data::byte_width(),
    branching_factor,
  )
  let coordinates = coordinates.data()
  let ordering : Array[(UInt64, Int32)] = Array(capacity=input.length())
  for index, data in input {
    let (u, v) = rtree_endpoints(coordinates, data)
    let centroid = @geo.centroid(u, v)
    let y = @geo.lat_to_y(@geo.to_floating_latitude(centroid.lat))
    let projected = @geo.Coordinate::new(
      centroid.lon,
      @geo.FixedLatitude((@geo.COORDINATE_PRECISION * y).to_int()),
    )
    ordering.push((@geo.get_hilbert_code(projected), index))
  }
  sort_hilbert_keys(ordering)
  let objects = ordering.map(item => input[item.1])
  let leaves : Array[TreeNode] = []
  for start = 0; start < objects.length(); {
    let end = start + leaf_node_size.min(objects.length() - start)
    let bounds = Rectangle::default()
    for index in start..<end {
      let (u, v) = rtree_endpoints(coordinates, objects[index])
      bounds.merge_bounding_boxes(
        rtree_segment_bounds(
          @geo.Coordinate::from_float_coordinate(project_rtree_coordinate(u)),
          @geo.Coordinate::from_float_coordinate(project_rtree_coordinate(v)),
        ),
      )
    }
    leaves.push({ minimum_bounding_rectangle: bounds, })
    continue end
  }

  let levels = [leaves]
  let mut level = leaves
  while level.length() > 1 {
    let parents : Array[TreeNode] = []
    for start = 0; start < level.length(); {
      let end = start + branching_factor.min(level.length() - start)
      let bounds = Rectangle::default()
      for child in start..<end {
        bounds.merge_bounding_boxes(level[child].minimum_bounding_rectangle)
      }
      parents.push({ minimum_bounding_rectangle: bounds, })
      continue end
    }
    levels.push(parents)
    level = parents
  }

  let search_tree : Array[TreeNode] = []
  let level_starts = [0UL]
  for index = levels.length() - 1; index >= 0; index = index - 1 {
    for node in levels[index] {
      search_tree.push(node)
    }
    level_starts.push(search_tree.length().to_uint64())
  }
  StaticRTree::with_leaves(
    coordinates,
    objects[:],
    search_tree[:],
    level_starts[:],
    branching_factor,
    leaf_node_size,
  )
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::build_file(
  input : ArrayView[Data],
  coordinates : CoordinateList,
  path : String,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> StaticRTree[Data] raise {
  let tree = StaticRTree::new(
    input,
    coordinates,
    branching_factor~,
    leaf_page_size~,
  )
  let descriptor = @sys.fileio_open(path, true, true, true, false, false)
  {
    errdefer (@sys.fileio_close(descriptor) catch { _ => () })
    let width = Data::byte_width()
    for data in tree.objects {
      let bytes = Data::to_bytes(data)
      if bytes.length() != width {
        raise @base.exception("invalid encoded R-tree edge width")
      }
      if @sys.fileio_write(descriptor, bytes, width.to_int64()) !=
        width.to_int64() {
        raise @base.exception("short write of R-tree edge file")
      }
    }
  }
  @sys.fileio_close(descriptor)
  tree
}

///|
/// Opens the leaf file and decodes each record once for the public objects view.
pub fn[Data : RTreeEdgeData] StaticRTree::open_file(
  path : String,
  coordinates : CoordinateList,
  decode_data : (BytesView) -> Data raise,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> StaticRTree[Data] raise {
  let width = Data::byte_width()
  let leaf_node_size = rtree_leaf_capacity(
    leaf_page_size, width, branching_factor,
  )
  let leaf_data = read_rtree_leaves(path, width)
  let count = leaf_data.length() / width
  let objects = Array(capacity=count)
  for index in 0..<count {
    let start = index * width
    objects.push(decode_data(leaf_data[start:start + width]))
  }
  StaticRTree::with_leaves(
    coordinates.data(),
    objects[:],
    [],
    [],
    branching_factor,
    leaf_node_size,
  )
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::from_file_parts(
  search_tree : @base.VectorView[TreeNode],
  level_starts : @base.VectorView[UInt64],
  path : String,
  coordinates : CoordinateList,
  decode_data : (BytesView) -> Data raise,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> StaticRTree[Data] raise {
  StaticRTree::open_file(
    path,
    coordinates,
    decode_data,
    branching_factor~,
    leaf_page_size~,
  ).with_tree_parts(search_tree.data(), level_starts.data())
}

///|
fn read_rtree_leaves(path : String, width : Int32) -> Bytes raise {
  let (file_size, regular) = @sys.stat_path(path)
  if !regular ||
    file_size < 0L ||
    file_size > 2147483647L ||
    file_size % width.to_int64() != 0L {
    raise @base.exception("invalid R-tree edge file")
  }
  let (address, size) = @sys.mmap_file_readonly(path)
  let bytes = {
    errdefer (@sys.munmap_file(address, size) catch { _ => () })
    if size != file_size {
      raise @base.exception("R-tree edge file size changed while opening")
    }
    let bytes = Bytes::make(size.to_int(), 0)
    if size > 0L {
      @sys.shm_read(address, 0, bytes, size.to_int())
    }
    bytes
  }
  @sys.munmap_file(address, size)
  bytes
}

///|
/// Loads fixed-width leaf records and snapshots coordinates for spatial queries.
/// Each record contains two adjacent little-endian UInt32 endpoint indices.
/// decode receives the buffer and the record's start offset, and must accept
/// every complete record with valid endpoints.
pub fn[Data] RTreeSearch::from_packed_file(
  search_tree : ArrayView[TreeNode],
  level_starts : ArrayView[UInt64],
  path : String,
  coordinates : CoordinateList,
  record_width~ : Int32,
  endpoints_offset~ : Int32,
  decode~ : (Bytes, Int32) -> Data,
  mask_directions~ : (Data, Bool, Bool) -> Data,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> RTreeSearch[Data] raise {
  let leaf_node_size = rtree_leaf_capacity(
    leaf_page_size, record_width, branching_factor,
  )
  guard endpoints_offset >= 0 && endpoints_offset <= record_width - 8 else {
    raise @base.exception("invalid R-tree endpoint offset")
  }
  let bytes = read_rtree_leaves(path, record_width)
  let leaf_count = bytes.length() / record_width
  validate_rtree_levels(
    search_tree.length(),
    level_starts,
    leaf_count,
    leaf_node_size,
    branching_factor,
  )
  let endpoints_at = index => {
    bytes.unsafe_read_uint64_le(index * record_width + endpoints_offset)
  }
  let coordinate_count = coordinates.size().reinterpret_as_uint()
  for index in 0..<leaf_count {
    let endpoints = endpoints_at(index)
    if endpoints.to_uint() >= coordinate_count ||
      (endpoints >> 32).to_uint() >= coordinate_count {
      raise @base.exception("invalid R-tree leaf endpoint index")
    }
  }
  {
    coordinates: RTreeCoordinates::flatten(coordinates.data()),
    leaf_count,
    endpoints_at,
    data_at: index => decode(bytes, index * record_width),
    mask_directions,
    search_tree,
    level_starts,
    branching_factor,
    leaf_node_size,
    nearest_queue: RTreeQueue::new(),
    nearest_query_active: false,
  }
}

///|
fn[Data] StaticRTree::with_tree_parts(
  self : StaticRTree[Data],
  search_tree : ArrayView[TreeNode],
  level_starts : ArrayView[UInt64],
) -> StaticRTree[Data] raise @base.Exception {
  validate_rtree_levels(
    search_tree.length(),
    level_starts,
    self.objects.length(),
    self.leaf_node_size,
    self.branching_factor,
  )
  let search = { ..self.search, search_tree, level_starts, }
  { ..self, search_tree, level_starts, search, }
}

///|
fn validate_rtree_levels(
  node_count : Int32,
  level_starts : ArrayView[UInt64],
  leaf_count : Int32,
  leaf_node_size : Int32,
  branching_factor : Int32,
) -> Unit raise @base.Exception {
  if level_starts.length() < 2 || level_starts[0] != 0UL {
    raise @base.exception("invalid R-tree level offsets")
  }
  let leaf_size = leaf_node_size.to_uint64()
  let branching_factor = branching_factor.to_uint64()
  let mut level_size = (leaf_count.to_uint64() + leaf_size - 1UL) / leaf_size
  let mut end = node_count.to_uint64()
  for index = level_starts.length() - 1; index > 0; index = index - 1 {
    if level_starts[index] != end || end < level_size {
      raise @base.exception("invalid R-tree level offsets")
    }
    end -= level_size
    if index == 1 {
      if end != 0UL || level_size > 1UL {
        raise @base.exception("invalid R-tree root level")
      }
    } else if level_size <= 1UL {
      raise @base.exception("invalid R-tree internal level")
    }
    level_size = (level_size + branching_factor - 1UL) / branching_factor
  }
}

///|
fn[Data] RTreeSearch::is_leaf(
  self : RTreeSearch[Data],
  index : TreeIndex,
) -> Bool {
  index.level == self.level_starts.length() - 2
}

///|
fn[Data] RTreeSearch::child_indexes(
  self : RTreeSearch[Data],
  parent : TreeIndex,
) -> (Int32, Int32) {
  if self.is_leaf(parent) {
    let start = parent.offset * self.leaf_node_size
    let count = self.leaf_count
    (start, start + self.leaf_node_size.min(count - start))
  } else {
    let next_level = self.level_starts[parent.level + 1].to_int()
    let level_end = self.level_starts[parent.level + 2].to_int()
    let start = next_level + parent.offset * self.branching_factor
    (start, start + self.branching_factor.min(level_end - start))
  }
}

///|
fn[Data] RTreeSearch::child_index(
  self : RTreeSearch[Data],
  parent : TreeIndex,
  index : Int32,
) -> TreeIndex {
  let level = parent.level + 1
  { level, offset: index - self.level_starts[level].to_int(), }
}

///|
fn[Data] RTreeSearch::visit_box(
  self : RTreeSearch[Data],
  rectangle : Rectangle,
  visit : (Int32) -> Unit raise?,
) -> Unit raise? {
  if self.search_tree.is_empty() {
    return
  }
  let projected = Rectangle::new(
    rectangle.min_lon,
    rectangle.max_lon,
    @geo.to_fixed_latitude(
      @geo.FloatLatitude(
        @geo.lat_to_y(@geo.to_floating_latitude(rectangle.min_lat)),
      ),
    ),
    @geo.to_fixed_latitude(
      @geo.FloatLatitude(
        @geo.lat_to_y(@geo.to_floating_latitude(rectangle.max_lat)),
      ),
    ),
  )
  let queue : Array[TreeIndex] = [{ level: 0, offset: 0, }]
  for cursor = 0; cursor < queue.length(); cursor = cursor + 1 {
    let index = queue[cursor]
    let (start, end) = self.child_indexes(index)
    if self.is_leaf(index) {
      for child in start..<end {
        let endpoints = (self.endpoints_at)(child)
        let u = endpoints.to_int()
        let v = (endpoints >> 32).to_int()
        let u_lon = self.coordinates.longitude(u)
        let v_lon = self.coordinates.longitude(v)
        let u_lat = self.coordinates.latitude(u)
        let v_lat = self.coordinates.latitude(v)
        if !(u_lon.max(v_lon) < rectangle.min_lon.0 ||
          u_lon.min(v_lon) > rectangle.max_lon.0 ||
          u_lat.max(v_lat) < rectangle.min_lat.0 ||
          u_lat.min(v_lat) > rectangle.max_lat.0) {
          visit(child)
        }
      }
    } else {
      for child in start..<end {
        if self.search_tree[child].minimum_bounding_rectangle.intersects(
            projected,
          ) {
          queue.push(self.child_index(index, child))
        }
      }
    }
  }
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::search_in_box(
  self : StaticRTree[Data],
  rectangle : Rectangle,
) -> Array[Data] {
  self.search.search_in_box(rectangle)
}

///|
pub fn[Data] RTreeSearch::search_in_box(
  self : RTreeSearch[Data],
  rectangle : Rectangle,
) -> Array[Data] {
  let results = []
  self.visit_box(rectangle, index => results.push((self.data_at)(index)))
  results
}

///|
#valtype
priv struct ProjectedRTreePoint {
  lon : Int32
  lat : Int32
}

///|
fn ProjectedRTreePoint::to_coordinate(
  self : ProjectedRTreePoint,
) -> @geo.Coordinate {
  @geo.Coordinate::new(
    @geo.FixedLongitude(self.lon),
    @geo.FixedLatitude(self.lat),
  )
}

///|
fn[Data] RTreeSearch::project_onto_segment(
  self : RTreeSearch[Data],
  query : @geo.FloatCoordinate,
  index : Int32,
) -> ProjectedRTreePoint {
  let endpoints = (self.endpoints_at)(index)
  let u = endpoints.to_int()
  let v = (endpoints >> 32).to_int()
  let source_lon = self.coordinates.longitude(u).to_double() /
    @geo.COORDINATE_PRECISION
  let target_lon = self.coordinates.longitude(v).to_double() /
    @geo.COORDINATE_PRECISION
  let source_lat = self.coordinates.projected_latitude(u)
  let target_lat = self.coordinates.projected_latitude(v)
  // Preserve the operation order and rounding of project_point_on_segment.
  let dx = target_lon - source_lon
  let dy = target_lat - source_lat
  let rx = query.lon.0 - source_lon
  let ry = query.lat.0 - source_lat
  let unnormed_ratio = dx * rx + dy * ry
  let squared_length = dx * dx + dy * dy
  let (lon, lat) = if squared_length < 2.220446049250313e-16 {
    (source_lon, source_lat)
  } else {
    let ratio = unnormed_ratio / squared_length
    let clamped = if ratio > 1.0 {
      1.0
    } else if ratio < 0.0 {
      0.0
    } else {
      ratio
    }
    (
      (1.0 - clamped) * source_lon + target_lon * clamped,
      (1.0 - clamped) * source_lat + target_lat * clamped,
    )
  }
  {
    lon: @geo.to_fixed_longitude(@geo.FloatLongitude(lon)).0,
    lat: @geo.to_fixed_latitude(@geo.FloatLatitude(lat)).0,
  }
}

///|
fn ProjectedRTreePoint::squared_distance(
  self : ProjectedRTreePoint,
  query : @geo.Coordinate,
) -> UInt64 {
  let dx = query.lon.0.to_int64() - self.lon.to_int64()
  let dy = query.lat.0.to_int64() - self.lat.to_int64()
  (dx * dx).to_uint64() + (dy * dy).to_uint64()
}

///|
/// The distance defines a search box. Results follow tree order.
pub fn[Data : RTreeEdgeData] StaticRTree::search_in_range(
  self : StaticRTree[Data],
  query : @geo.Coordinate,
  max_distance : Double,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
) -> Array[CandidateSegment[Data]] raise? {
  self.search.search_in_range(query, max_distance, filter)
}

///|
pub fn[Data] RTreeSearch::search_in_range(
  self : RTreeSearch[Data],
  query : @geo.Coordinate,
  max_distance : Double,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
) -> Array[CandidateSegment[Data]] raise? {
  let projected = @geo.Coordinate::from_float_coordinate(
    project_rtree_coordinate(query),
  )
  let projected = @geo.FloatCoordinate::from_coordinate(projected)
  let results = []
  self.visit_box(Rectangle::expand_meters(query, max_distance), fn(
    index,
  ) raise? {
    let data = (self.data_at)(index)
    let candidate = {
      fixed_projected_coordinate: self
      .project_onto_segment(projected, index)
      .to_coordinate(),
      data,
    }
    let (forward, reverse) = filter(candidate)
    if forward || reverse {
      results.push({
        ..candidate,
        data: (self.mask_directions)(data, forward, reverse),
      })
    }
  })
  results
}

///|
#valtype
priv enum RTreeQueueEntry {
  Node(TreeIndex)
  Segment(Int32, ProjectedRTreePoint)
}

///|
#valtype
priv struct RTreeQueueItem {
  distance : UInt64
  entry : RTreeQueueEntry
}

///|
priv struct RTreeQueue {
  values : Array[RTreeQueueItem]
}

///|
fn RTreeQueue::new() -> RTreeQueue {
  { values: [], }
}

///|
fn RTreeQueue::empty(self : RTreeQueue) -> Bool {
  self.values.is_empty()
}

///|
fn RTreeQueue::top(self : RTreeQueue) -> RTreeQueueItem {
  self.values[0]
}

///|
fn RTreeQueue::emplace(self : RTreeQueue, item : RTreeQueueItem) -> Unit {
  self.values.push(item)
  let mut index = self.values.length() - 1
  while index > 0 {
    let parent = (index - 1) / 2
    if self.values[parent].distance > self.values[index].distance {
      let parent_item = self.values[parent]
      self.values[parent] = self.values[index]
      self.values[index] = parent_item
      index = parent
    } else {
      break
    }
  }
}

///|
fn RTreeQueue::pop(self : RTreeQueue) -> Unit {
  guard self.values.pop() is Some(last) else { return }
  let length = self.values.length()
  if length == 0 {
    return
  }
  let mut hole = 0
  while hole < length / 2 {
    let left = 2 * hole + 1
    let right = left + 1
    let child = if right < length &&
      self.values[right].distance <= self.values[left].distance {
      right
    } else {
      left
    }
    self.values[hole] = self.values[child]
    hole = child
  }
  while hole > 0 {
    let parent = (hole - 1) / 2
    if self.values[parent].distance <= last.distance {
      break
    }
    self.values[hole] = self.values[parent]
    hole = parent
  }
  self.values[hole] = last
}

///|
fn RTreeQueue::clear(self : RTreeQueue) -> Unit {
  self.values.clear()
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::nearest(
  self : StaticRTree[Data],
  query : @geo.Coordinate,
  max_results : Int32,
) -> Array[CandidateSegment[Data]] {
  self.search.nearest(query, max_results)
}

///|
pub fn[Data] RTreeSearch::nearest(
  self : RTreeSearch[Data],
  query : @geo.Coordinate,
  max_results : Int32,
) -> Array[CandidateSegment[Data]] {
  self.nearest_with_filter(query, _ => (true, true), (count, _) => {
    count >= max_results
  })
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::nearest_with_filter(
  self : StaticRTree[Data],
  query : @geo.Coordinate,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
  terminate : (Int32, CandidateSegment[Data]) -> Bool raise?,
) -> Array[CandidateSegment[Data]] raise? {
  self.search.nearest_with_filter(query, filter, terminate)
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::nearest_with_filter_visit(
  self : StaticRTree[Data],
  query : @geo.Coordinate,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
  terminate : (Int32, CandidateSegment[Data]) -> Bool raise?,
  visit : (CandidateSegment[Data]) -> Unit raise?,
) -> Unit raise? {
  self.search.nearest_with_filter_visit(query, filter, terminate, visit)
}

///|
pub fn[Data] RTreeSearch::nearest_with_filter(
  self : RTreeSearch[Data],
  query : @geo.Coordinate,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
  terminate : (Int32, CandidateSegment[Data]) -> Bool raise?,
) -> Array[CandidateSegment[Data]] raise? {
  let results : Array[CandidateSegment[Data]] = []
  self.nearest_with_filter_visit(query, filter, terminate, candidate => {
    results.push(candidate)
  })
  results
}

///|
pub fn[Data] RTreeSearch::nearest_with_filter_visit(
  self : RTreeSearch[Data],
  query : @geo.Coordinate,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
  terminate : (Int32, CandidateSegment[Data]) -> Bool raise?,
  visit : (CandidateSegment[Data]) -> Unit raise?,
) -> Unit raise? {
  self.nearest_with_filter_visit_with_policy(
    query,
    filter,
    terminate,
    visit,
    reuse_queue=true,
  )
}

///|
fn[Data] RTreeSearch::nearest_with_filter_visit_with_policy(
  self : RTreeSearch[Data],
  query : @geo.Coordinate,
  filter : (CandidateSegment[Data]) -> (Bool, Bool) raise?,
  terminate : (Int32, CandidateSegment[Data]) -> Bool raise?,
  visit : (CandidateSegment[Data]) -> Unit raise?,
  reuse_queue~ : Bool,
) -> Unit raise? {
  if self.search_tree.is_empty() {
    return
  }
  let reentrant = self.nearest_query_active
  let previous_active = self.nearest_query_active
  self.nearest_query_active = true
  defer {
    self.nearest_query_active = previous_active
  }
  let mut result_count = 0
  let projected = project_rtree_coordinate(query)
  let fixed = @geo.Coordinate::from_float_coordinate(projected)
  let queue = if reentrant || !reuse_queue {
    RTreeQueue::new()
  } else {
    self.nearest_queue.clear()
    self.nearest_queue
  }
  queue.emplace({ distance: 0UL, entry: Node({ level: 0, offset: 0, }), })
  while !queue.empty() {
    let item = queue.top()
    queue.pop()
    match item.entry {
      Node(index) => {
        let (start, end) = self.child_indexes(index)
        if self.is_leaf(index) {
          for child in start..<end {
            // Rank by the squared distance between the fixed Mercator points.
            let nearest = self.project_onto_segment(projected, child)
            queue.emplace({
              distance: nearest.squared_distance(fixed),
              entry: Segment(child, nearest),
            })
          }
        } else {
          for child in start..<end {
            let bounds = self.search_tree[child].minimum_bounding_rectangle
            queue.emplace({
              distance: bounds.get_min_squared_dist(fixed),
              entry: Node(self.child_index(index, child)),
            })
          }
        }
      }
      Segment(index, nearest) => {
        let data = (self.data_at)(index)
        let candidate = {
          fixed_projected_coordinate: nearest.to_coordinate(),
          data,
        }
        if terminate(result_count, candidate) {
          break
        }
        let (forward, reverse) = filter(candidate)
        if forward || reverse {
          visit({
            ..candidate,
            data: (self.mask_directions)(data, forward, reverse),
          })
          result_count += 1
        }
      }
    }
  }
}

///|
pub fn TreeNode::to_bytes(self : TreeNode) -> Bytes {
  let bounds = self.minimum_bounding_rectangle
  encode_rtree_i32(bounds.min_lon.0) +
  encode_rtree_i32(bounds.max_lon.0) +
  encode_rtree_i32(bounds.min_lat.0) +
  encode_rtree_i32(bounds.max_lat.0)
}

///|
pub fn TreeNode::from_bytes(bytes : BytesView) -> TreeNode raise {
  if bytes.length() != 16 {
    raise @base.exception("invalid R-tree node width")
  }
  {
    minimum_bounding_rectangle: Rectangle::new(
      @geo.FixedLongitude(decode_rtree_i32(bytes[:4])),
      @geo.FixedLongitude(decode_rtree_i32(bytes[4:8])),
      @geo.FixedLatitude(decode_rtree_i32(bytes[8:12])),
      @geo.FixedLatitude(decode_rtree_i32(bytes[12:])),
    ),
  }
}

///|
fn ArchiveReader::read_tree_nodes(
  self : ArchiveReader,
  name : String,
) -> Array[TreeNode] raise {
  let count = self.read_element_count(name)
  let bytes = (self.read_bytes)(name)
  if bytes.length() != count * 16 {
    raise @base.exception("invalid serialized R-tree node length")
  }
  let nodes : Array[TreeNode] = Array(capacity=count)
  for index in 0..<count {
    nodes.push(TreeNode::from_bytes(bytes[index * 16:index * 16 + 16]))
  }
  nodes
}

///|
fn ArchiveWriter::write_tree_nodes(
  self : ArchiveWriter,
  name : String,
  nodes : ArrayView[TreeNode],
) -> Unit raise {
  let bytes = @buffer.new()
  for node in nodes {
    bytes.write_bytes(node.to_bytes())
  }
  self.write_element_count(name, nodes.length())
  (self.write_bytes)(name, bytes.to_bytes())
}

///|
/// Writes the RAM index. Leaf records live in the separate leaf file.
pub fn[Data] StaticRTree::write(
  self : StaticRTree[Data],
  writer : ArchiveWriter,
  name : String,
) -> Unit raise {
  let tree_name = name + "/search_tree"
  writer.write_tree_nodes(tree_name, self.search_tree)
  let levels = name + "/search_tree_level_starts"
  writer.write_element_count(levels, self.level_starts.length())
  (writer.write_words64)(levels, self.level_starts)
}

///|
/// Loads the RAM index for the leaves already attached to this tree.
pub fn[Data] StaticRTree::read(
  self : StaticRTree[Data],
  reader : ArchiveReader,
  name : String,
) -> StaticRTree[Data] raise {
  let tree_name = name + "/search_tree"
  let search_tree = reader.read_tree_nodes(tree_name)
  let levels = name + "/search_tree_level_starts"
  let starts = (reader.read_words64)(levels, reader.read_element_count(levels))
  self.with_tree_parts(search_tree[:], starts[:])
}
