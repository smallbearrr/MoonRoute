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
  {
    coordinates,
    objects: objects[:],
    search_tree: search_tree[:],
    level_starts: level_starts[:],
    branching_factor,
    leaf_node_size,
  }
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
  let width = Data::byte_width()
  for data in tree.objects {
    let bytes = RTreeEdgeData::to_bytes(data)
    if bytes.length() != width {
      raise @base.exception("invalid encoded R-tree edge width")
    }
    let _ = @sys.fileio_write(descriptor, bytes, bytes.length().to_int64())
  }
  @sys.fileio_close(descriptor)
  tree
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::open_file(
  path : String,
  coordinates : CoordinateList,
  decode_data : (BytesView) -> Data raise,
  branching_factor~ : Int32 = 64,
  leaf_page_size~ : Int32 = 4096,
) -> StaticRTree[Data] raise {
  let width = Data::byte_width()
  let (size, regular) = @sys.stat_path(path)
  if !regular || width < 1 || size % width.to_int64() != 0L {
    raise @base.exception("invalid R-tree edge file")
  }
  let leaf_node_size = rtree_leaf_capacity(
    leaf_page_size, width, branching_factor,
  )
  let descriptor = @sys.fileio_open(path, false, false, false, false, false)
  let count = (size / width.to_int64()).to_int()
  let objects : Array[Data] = Array(capacity=count)
  for _ in 0..<count {
    let bytes = Bytes::make(width, 0)
    if @sys.fileio_read(descriptor, bytes, width.to_int64()) != width.to_int64() {
      raise @base.exception("short read of R-tree edge file")
    }
    objects.push(decode_data(bytes[:]))
  }
  @sys.fileio_close(descriptor)
  {
    coordinates: coordinates.data(),
    objects: objects[:],
    search_tree: [],
    level_starts: [],
    branching_factor,
    leaf_node_size,
  }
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
fn[Data] StaticRTree::with_tree_parts(
  self : StaticRTree[Data],
  search_tree : ArrayView[TreeNode],
  level_starts : ArrayView[UInt64],
) -> StaticRTree[Data] raise @base.Exception {
  if level_starts.length() < 2 || level_starts[0] != 0UL {
    raise @base.exception("invalid R-tree level offsets")
  }
  let mut level_size = (self.objects.length() + self.leaf_node_size - 1) /
    self.leaf_node_size
  let mut end = search_tree.length().to_uint64()
  for index = level_starts.length() - 1; index > 0; index = index - 1 {
    if level_starts[index] != end || end < level_size.to_uint64() {
      raise @base.exception("invalid R-tree level offsets")
    }
    end -= level_size.to_uint64()
    if index == 1 {
      if end != 0UL || level_size > 1 {
        raise @base.exception("invalid R-tree root level")
      }
    } else if level_size <= 1 {
      raise @base.exception("invalid R-tree internal level")
    }
    level_size = (level_size + self.branching_factor - 1) /
      self.branching_factor
  }
  { ..self, search_tree, level_starts, }
}

///|
fn[Data] StaticRTree::is_leaf(
  self : StaticRTree[Data],
  index : TreeIndex,
) -> Bool {
  index.level == self.level_starts.length() - 2
}

///|
fn[Data] StaticRTree::child_indexes(
  self : StaticRTree[Data],
  parent : TreeIndex,
) -> (Int32, Int32) {
  if self.is_leaf(parent) {
    let start = parent.offset * self.leaf_node_size
    (start, start + self.leaf_node_size.min(self.objects.length() - start))
  } else {
    let next_level = self.level_starts[parent.level + 1].to_int()
    let level_end = self.level_starts[parent.level + 2].to_int()
    let start = next_level + parent.offset * self.branching_factor
    (start, start + self.branching_factor.min(level_end - start))
  }
}

///|
fn[Data] StaticRTree::child_index(
  self : StaticRTree[Data],
  parent : TreeIndex,
  index : Int32,
) -> TreeIndex {
  let level = parent.level + 1
  { level, offset: index - self.level_starts[level].to_int(), }
}

///|
fn[Data : RTreeEdgeData] StaticRTree::visit_box(
  self : StaticRTree[Data],
  rectangle : Rectangle,
  visit : (Data) -> Unit raise?,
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
        let data = self.objects[child]
        let (u, v) = rtree_endpoints(self.coordinates, data)
        if rtree_segment_bounds(u, v).intersects(rectangle) {
          visit(data)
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
  let results = []
  self.visit_box(rectangle, data => results.push(data))
  results
}

///|
fn[Data : RTreeEdgeData] StaticRTree::project_onto_segment(
  self : StaticRTree[Data],
  query : @geo.FloatCoordinate,
  data : Data,
) -> @geo.Coordinate {
  let (u, v) = rtree_endpoints(self.coordinates, data)
  let (_, nearest) = @geo.project_point_on_segment(
    project_rtree_coordinate(u),
    project_rtree_coordinate(v),
    query,
  )
  @geo.Coordinate::from_float_coordinate(nearest)
}

///|
/// The distance defines a search box. Results follow tree order.
pub fn[Data : RTreeEdgeData] StaticRTree::search_in_range(
  self : StaticRTree[Data],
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
    data,
  ) raise? {
    let candidate = {
      fixed_projected_coordinate: self.project_onto_segment(projected, data),
      data,
    }
    let (forward, reverse) = filter(candidate)
    if forward || reverse {
      results.push({
        ..candidate,
        data: Data::mask_directions(data, forward, reverse),
      })
    }
  })
  results
}

///|
priv enum RTreeQueueEntry {
  Node(TreeIndex)
  Segment(Int32, @geo.Coordinate)
}

///|
priv struct RTreeQueueItem {
  distance : UInt64
  entry : RTreeQueueEntry
}

///|
impl Eq for RTreeQueueItem with fn equal(self, other) {
  self.distance == other.distance
}

///|
impl Compare for RTreeQueueItem with fn compare(self, other) {
  other.distance.compare(self.distance)
}

///|
pub fn[Data : RTreeEdgeData] StaticRTree::nearest(
  self : StaticRTree[Data],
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
  if self.search_tree.is_empty() {
    return []
  }
  let results = []
  let projected = project_rtree_coordinate(query)
  let fixed = @geo.Coordinate::from_float_coordinate(projected)
  let queue : BinaryHeap[RTreeQueueItem] = BinaryHeap::new()
  queue.emplace({ distance: 0UL, entry: Node({ level: 0, offset: 0, }), })
  while queue.top() is Some(item) {
    queue.pop()
    match item.entry {
      Node(index) => {
        let (start, end) = self.child_indexes(index)
        if self.is_leaf(index) {
          for child in start..<end {
            // Rank by the squared distance between the fixed Mercator points.
            let nearest = self.project_onto_segment(
              projected,
              self.objects[child],
            )
            queue.emplace({
              distance: @geo.squared_euclidean_distance(fixed, nearest),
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
        let data = self.objects[index]
        let candidate = { fixed_projected_coordinate: nearest, data, }
        if terminate(results.length(), candidate) {
          break
        }
        let (forward, reverse) = filter(candidate)
        if forward || reverse {
          results.push({
            ..candidate,
            data: Data::mask_directions(data, forward, reverse),
          })
        }
      }
    }
  }
  results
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
