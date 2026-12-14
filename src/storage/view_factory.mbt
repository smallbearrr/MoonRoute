// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/view_factory.hpp
//
// MoonBit views need managed backing arrays. Each factory decodes its own
// copy of the shared blocks. Use write_block_from_view to publish changes.

///|
const VIEW_CHUNK_BYTES = 1048576

///|
fn view_block_count(index : @io.SharedDataIndex, name : String) -> Int32 raise {
  let count = index.get_block_entries(name)
  guard count <= 2147483647UL else {
    raise @base.exception("data block exceeds array capacity: \{name}")
  }
  count.to_int()
}

///|
fn view_block_address(
  index : @io.SharedDataIndex,
  name : String,
  count : Int32,
  width : Int32,
) -> Int64 raise {
  guard width > 0 else {
    raise @base.exception("invalid data block element width: \{name}")
  }
  let byte_count = count.to_uint64() * width.to_uint64()
  guard byte_count <= index.get_block_size(name) else {
    raise @base.exception("data block is too small: \{name}")
  }
  index.get_block_ptr(name).reinterpret_as_int64()
}

///|
fn read_view_bytes(index : @io.SharedDataIndex, name : String) -> Bytes raise {
  let count = view_block_count(index, name)
  let address = view_block_address(index, name, count, 1)
  let bytes = Bytes::make(count, 0)
  if count != 0 {
    @sys.shm_read(address, 0, bytes, count)
  }
  bytes
}

///|
fn read_view_words(
  index : @io.SharedDataIndex,
  name : String,
  count : Int32,
) -> Array[UInt64] raise {
  let address = view_block_address(index, name, count, 8)
  let words = Array(capacity=count)
  let per_chunk = VIEW_CHUNK_BYTES / 8
  for start = 0; start < count; {
    let length = (count - start).min(per_chunk)
    let bytes = Bytes::make(length * 8, 0)
    @sys.shm_read(address + start.to_int64() * 8L, 0, bytes, bytes.length())
    for i in 0..<length {
      words.push(bytes.unsafe_read_uint64_le(i * 8))
    }
    continue start + length
  }
  words
}

///|
fn[T] decode_view_block(
  index : @io.SharedDataIndex,
  name : String,
  count : Int32,
  width : Int32,
  decode : (BytesView) -> T raise,
) -> Array[T] raise {
  let address = view_block_address(index, name, count, width)
  let per_chunk = (VIEW_CHUNK_BYTES / width).max(1)
  let values = Array(capacity=count)
  for start = 0; start < count; {
    let length = (count - start).min(per_chunk)
    let bytes = Bytes::make(length * width, 0)
    @sys.shm_read(
      address + start.to_int64() * width.to_int64(),
      0,
      bytes,
      bytes.length(),
    )
    for i in 0..<length {
      let offset = i * width
      values.push(decode(bytes[offset:offset + width]))
    }
    continue start + length
  }
  values
}

///|
fn[T : @io.Bytewise] read_block_array(
  index : @io.SharedDataIndex,
  name : String,
) -> Array[T] raise {
  decode_view_block(
    index,
    name,
    view_block_count(index, name),
    T::byte_width(),
    bytes => T::from_bytes(bytes),
  )
}

///|
/// Loads fixed-width elements. Packed boolean blocks use make_bool_vector_view.
pub fn[T : @io.Bytewise] make_vector_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[T] raise {
  @base.VectorView::new(read_block_array(index, name))
}

///|
/// Encodes the view's active span and writes it to a block with the same element count.
pub fn[T : @io.Bytewise] write_block_from_view(
  index : @io.SharedDataIndex,
  name : String,
  view : @base.VectorView[T],
) -> Unit raise {
  let count = view_block_count(index, name)
  guard view.size() == count else {
    raise @base.exception("view length does not match data block: \{name}")
  }
  let width = T::byte_width()
  let address = view_block_address(index, name, count, width)
  let per_chunk = (VIEW_CHUNK_BYTES / width).max(1)
  for start = 0; start < count; {
    let length = (count - start).min(per_chunk)
    let buffer = FixedArray::make(length * width, b'\x00')
    for i in 0..<length {
      let bytes = T::to_bytes(view[start + i])
      guard bytes.length() == width else {
        raise @base.exception(
          "encoded element width does not match data block: \{name}",
        )
      }
      let offset = i * width
      for j in 0..<width {
        buffer[offset + j] = bytes[j]
      }
    }
    let bytes = Bytes::from_array(buffer[:])
    @sys.shm_write(
      address + start.to_int64() * width.to_int64(),
      0,
      bytes,
      bytes.length(),
    )
    continue start + length
  }
}

///|
pub fn make_bool_vector_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.PackedBoolVectorView raise {
  let count = view_block_count(index, name)
  let words = read_view_words(
    index,
    name,
    ((count.to_int64() + 63L) / 64L).to_int(),
  )
  @base.PackedBoolVectorView::new(words, count)
}

///|
fn read_bools(index : @io.SharedDataIndex, name : String) -> Array[Bool] raise {
  let view = make_bool_vector_view(index, name)
  Array::makei(view.size(), i => view.at(i))
}

///|
/// Holds decoded packed words. The logical size can be supplied separately.
pub struct PackedVectorView[T] {
  priv words : Array[UInt64]
  priv values : @ds.PackedVectorView[T]
  priv logical_size : Int32?
}

///|
/// Returns the maximum UInt64 sentinel while the logical size is unknown.
pub fn[T] PackedVectorView::size(self : Self[T]) -> UInt64 {
  match self.logical_size {
    Some(size) => size.to_uint64()
    None => 0xffffffffffffffffUL
  }
}

///|
pub fn[T : @ds.PackedValue] PackedVectorView::with_size(
  self : Self[T],
  size : Int32,
) -> Self[T] raise {
  let width = self.values.value_size()
  let values = @ds.PackedVector::new_view(width~, self.words, size)
  { ..self, values, logical_size: Some(size), }
}

///|
pub fn[T] PackedVectorView::data(self : Self[T]) -> @base.VectorView[UInt64] {
  @base.VectorView::new(self.words)
}

///|
#alias("_[_]")
pub fn[T : @ds.PackedValue] PackedVectorView::get(
  self : Self[T],
  i : Int32,
) -> T {
  self.values[i]
}

///|
pub fn[T : @ds.PackedValue] PackedVectorView::at(
  self : Self[T],
  i : Int32,
) -> T raise {
  self.values.at(i)
}

///|
#alias("_[_]=_")
pub fn[T : @ds.PackedValue] PackedVectorView::set(
  self : Self[T],
  i : Int32,
  value : T,
) -> Unit {
  self.values[i] = value
}

///|
pub fn[T : @ds.PackedValue] make_packed_vector_view(
  index : @io.SharedDataIndex,
  name : String,
  width : Int32,
) -> PackedVectorView[T] raise {
  guard width > 0 && width <= 64 else {
    raise @base.exception("invalid packed vector width")
  }
  let name = name + "/packed"
  let words = read_view_words(index, name, view_block_count(index, name))
  let capacity = (words.length().to_int64() * 64L / width.to_int64())
    .min(2147483647L)
    .to_int()
  let values = @ds.PackedVector::new_view(width~, words, capacity)
  { words, values, logical_size: None, }
}

///|
fn[T : @ds.PackedValue] read_packed_vector(
  index : @io.SharedDataIndex,
  name : String,
  width : Int32,
  size : Int32,
) -> @ds.PackedVectorView[T] raise {
  let name = name + "/packed"
  @ds.PackedVector::new_view(
    width~,
    read_view_words(index, name, view_block_count(index, name)),
    size,
  )
}

///|
pub fn make_string_table_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @model.StringTableView raise {
  let block_name = name + "/blocks"
  let blocks = decode_view_block(
    index,
    block_name,
    view_block_count(index, block_name),
    8,
    bytes => @ds.BlockReference::{
      offset: bytes.unsafe_read_uint32_le(0),
      descriptor: bytes.unsafe_read_uint32_le(4),
    },
  )
  let data = @ds.IndexedDataView::from_views(
    @base.VectorView::new(blocks),
    make_vector_view(index, name + "/values"),
  )
  @model.StringTable::from_view(data)
}

///|
pub fn make_lane_data_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@model.LaneTupleIdPair] raise {
  make_vector_view(index, name + "/data")
}

///|
pub fn make_turn_lane_description_views(
  index : @io.SharedDataIndex,
  name : String,
) -> (@base.VectorView[UInt32], @base.VectorView[@model.Mask]) raise {
  (
    make_vector_view(index, name + "/offsets"),
    make_vector_view(index, name + "/masks"),
  )
}

///|
pub fn make_ebn_data_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @model.EdgeBasedNodeDataView raise {
  @model.EdgeBasedNodeDataView::new(
    read_block_array(index, name + "/nodes"),
    read_block_array(index, name + "/annotations"),
  )
}

///|
pub fn make_turn_data_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @model.TurnDataView raise {
  let lane_data_ids = read_block_array(index, name + "/lane_data_ids")
  @model.TurnDataView::new(
    read_block_array(index, name + "/turn_instructions"),
    lane_data_ids,
    read_block_array(index, name + "/entry_class_ids"),
    read_block_array(index, name + "/pre_turn_bearings"),
    read_block_array(index, name + "/post_turn_bearings"),
  )
}

///|
pub fn make_segment_data_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @model.SegmentDataView raise {
  let indices = read_block_array(index, name + "/index")
  let nodes : Array[@base.NodeID] = read_block_array(index, name + "/nodes")
  let size = nodes.length()
  let forward_weights = read_packed_vector(
    index,
    name + "/forward_weights",
    @base.SEGMENT_WEIGHT_BITS,
    size,
  )
  let reverse_weights = read_packed_vector(
    index,
    name + "/reverse_weights",
    @base.SEGMENT_WEIGHT_BITS,
    size,
  )
  let forward_durations = read_packed_vector(
    index,
    name + "/forward_durations",
    @base.SEGMENT_DURATION_BITS,
    size,
  )
  let reverse_durations = read_packed_vector(
    index,
    name + "/reverse_durations",
    @base.SEGMENT_DURATION_BITS,
    size,
  )
  @model.SegmentDataContainerImpl::new(
    indices,
    nodes,
    forward_weights,
    reverse_weights,
    forward_durations,
    reverse_durations,
    read_view_bytes(index, name + "/forward_data_sources").to_array(),
    read_view_bytes(index, name + "/reverse_data_sources").to_array(),
  )
}

///|
pub fn make_coordinates_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@geo.Coordinate] raise {
  let coordinates = decode_view_block(
    index,
    name,
    view_block_count(index, name),
    8,
    bytes => {
      @geo.Coordinate::new(
        @geo.FixedLongitude(bytes.unsafe_read_uint32_le(0).reinterpret_as_int()),
        @geo.FixedLatitude(bytes.unsafe_read_uint32_le(4).reinterpret_as_int()),
      )
    },
  )
  @base.VectorView::new(coordinates)
}

///|
pub fn make_osm_ids_view(
  index : @io.SharedDataIndex,
  name : String,
) -> PackedVectorView[@base.OSMNodeID] raise {
  make_packed_vector_view(index, name, @model.PACKED_OSM_ID_BITS)
}

///|
pub fn make_nbn_data_view(
  index : @io.SharedDataIndex,
  name : String,
) -> (@base.VectorView[@geo.Coordinate], PackedVectorView[@base.OSMNodeID]) raise {
  (
    make_coordinates_view(index, name + "/coordinates"),
    make_osm_ids_view(index, name + "/osm_node_ids"),
  )
}

///|
fn[T : @io.Bytewise, Tag] read_alias_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@base.Alias[T, Tag]] raise {
  let values = decode_view_block(
    index,
    name,
    view_block_count(index, name),
    T::byte_width(),
    bytes => @base.to_alias(T::from_bytes(bytes)),
  )
  @base.VectorView::new(values)
}

///|
pub fn make_turn_weight_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@base.TurnPenalty] raise {
  read_alias_view(index, name + "/weight")
}

///|
pub fn make_turn_duration_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@base.TurnPenalty] raise {
  read_alias_view(index, name + "/duration")
}

///|
pub fn make_open_areas_view(
  index : @io.SharedDataIndex,
  name : String,
) -> (
  @base.VectorView[@model.AreaPolygonSegment],
  @base.VectorView[@geo.Coordinate],
  @base.VectorView[@geo.Coordinate],
  @base.VectorView[UInt32],
) raise {
  (
    make_vector_view(index, name + "/areas"),
    make_coordinates_view(index, name + "/bbox_corners"),
    make_coordinates_view(index, name + "/vertices"),
    make_vector_view(index, name + "/ring_lengths"),
  )
}

///|
pub fn make_intersection_bearings_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @model.IntersectionBearingsView raise {
  let offsets = read_block_array(
    index,
    name + "/class_id_to_ranges/block_offsets",
  )
  let block_name = name + "/class_id_to_ranges/diff_blocks"
  let blocks : @ds.BlockContainerT = decode_view_block(
    index,
    block_name,
    view_block_count(index, block_name),
    16,
    bytes => Array::makei(16, i => bytes[i]),
  )
  let values : Array[@base.DiscreteBearing] = read_block_array(
    index,
    name + "/bearing_values",
  )
  let ranges = @ds.RangeTable::new_encoded(
    block_size=16,
    offsets,
    blocks,
    values.length().reinterpret_as_uint(),
  )
  @model.IntersectionBearingsContainer::from_arrays(
    values,
    read_block_array(index, name + "/node_to_class_id"),
    ranges,
  )
}

///|
pub fn make_entry_classes_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @base.VectorView[@model.EntryClass] raise {
  make_vector_view(index, name)
}

///|
fn read_static_nodes(
  index : @io.SharedDataIndex,
  name : String,
) -> Array[@ds.NodeArrayEntry] raise {
  decode_view_block(index, name, view_block_count(index, name), 4, bytes => @ds.NodeArrayEntry::{
    first_edge: bytes.unsafe_read_uint32_le(0),
  })
}

///|
fn read_contracted_edges(
  index : @io.SharedDataIndex,
  name : String,
) -> Array[@ds.EdgeArrayEntry[@ch_data.EdgeData]] raise {
  decode_view_block(index, name, view_block_count(index, name), 20, bytes => {
    let turn_and_shortcut = bytes.unsafe_read_uint32_le(4)
    let duration_and_direction = bytes.unsafe_read_uint32_le(12)
    @ds.EdgeArrayEntry::{
      target: bytes.unsafe_read_uint32_le(0),
      data: @ch_data.EdgeData::{
        turn_id: turn_and_shortcut & 0x7fffffffU,
        shortcut: turn_and_shortcut >> 31 == 1U,
        weight: @base.to_alias(
          bytes.unsafe_read_uint32_le(8).reinterpret_as_int(),
        ),
        duration: (duration_and_direction & 0x3fffffffU).reinterpret_as_int(),
        forward: (duration_and_direction >> 30) & 1U,
        backward: duration_and_direction >> 31,
        distance: @base.to_alias(
          Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(16)),
        ),
      },
    }
  })
}

///|
pub fn make_contracted_metric_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @ch_data.ContractedMetricView raise {
  let graph = @ch_data.QueryGraphView::from_views(
    @base.VectorView::new(
      read_static_nodes(index, name + "/contracted_graph/node_array"),
    ),
    @base.VectorView::new(
      read_contracted_edges(index, name + "/contracted_graph/edge_array"),
    ),
  )
  let filters = index
    .list(name + "/exclude")
    .map(filter_name => @base.VectorView::new(read_bools(index, filter_name)))
  { graph, edge_filter: @base.Vector::new(data=filters), }
}

///|
pub fn make_partition_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @mld_data.MultiLevelPartitionView raise {
  let level_name = name + "/level_data"
  let level_count = view_block_count(index, level_name)
  guard level_count == 1 else {
    raise @base.exception(
      "expected one partition level-data record: \{level_name}",
    )
  }
  let levels = decode_view_block(index, level_name, level_count, 272, bytes => @mld_data.LevelData::{
    num_level: bytes.unsafe_read_uint32_le(0),
    lidx_to_offset: Array::makei(15, i => bytes[4 + i]),
    lidx_to_mask: Array::makei(15, i => bytes.unsafe_read_uint64_le(24 + 8 * i)),
    bit_to_level: Array::makei(64, i => bytes[144 + i]),
    lidx_to_children_offsets: Array::makei(15, i => {
      bytes.unsafe_read_uint32_le(208 + 4 * i)
    }),
  })
  @mld_data.MultiLevelPartitionView::new(
    Some(levels[0]),
    make_vector_view(index, name + "/partition"),
    make_vector_view(index, name + "/cell_to_children"),
  )
}

///|
pub fn make_timestamp_view(
  index : @io.SharedDataIndex,
  name : String,
) -> String raise {
  let bytes = read_view_bytes(index, name)
  @utf8.decode(bytes[:]) catch {
    _ => raise @base.exception("invalid timestamp encoding")
  }
}

///|
pub fn make_cell_storage_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @mld_data.CellStorageView raise {
  @mld_data.CellStorageView::from_views(
    make_vector_view(index, name + "/source_boundary"),
    make_vector_view(index, name + "/destination_boundary"),
    make_vector_view(index, name + "/cells"),
    make_vector_view(index, name + "/level_to_cell_offset"),
  )
}

///|
fn make_cell_metric_values(
  index : @io.SharedDataIndex,
  prefix : String,
) -> @mld_data.CellMetricView raise {
  @mld_data.CellMetricView::new(
    read_alias_view(index, prefix + "/weights"),
    read_alias_view(index, prefix + "/durations"),
    read_alias_view(index, prefix + "/distances"),
  )
}

///|
pub fn make_filtered_cell_metric_view(
  index : @io.SharedDataIndex,
  name : String,
  exclude_index : Int32,
) -> @mld_data.CellMetricView raise {
  make_cell_metric_values(index, name + "/exclude/" + exclude_index.to_string())
}

///|
pub fn make_cell_metric_view(
  index : @io.SharedDataIndex,
  name : String,
) -> Array[@mld_data.CellMetricView] raise {
  index
  .list(name + "/exclude/")
  .map(prefix => make_cell_metric_values(index, prefix))
}

///|
pub fn make_multi_level_graph_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @mld_data.MultiLevelEdgeBasedGraphView raise {
  let nodes = read_static_nodes(index, name + "/node_array")
  let edge_name = name + "/edge_array"
  let edges = decode_view_block(
    index,
    edge_name,
    view_block_count(index, edge_name),
    8,
    bytes => @ds.EdgeArrayEntry::{
      target: bytes.unsafe_read_uint32_le(0),
      data: @mld_data.EdgeBasedGraphEdgeData::with_values(
        bytes.unsafe_read_uint32_le(4),
        @base.to_alias(0),
        @base.to_alias(0.0F),
        @base.to_alias(0),
        false,
        false,
      ),
    },
  )
  @mld_data.CustomizerMultiLevelGraph::from_arrays(
    @base.VectorView::new(nodes),
    @base.VectorView::new(edges),
    make_vector_view(index, name + "/node_to_edge_offset"),
    read_alias_view(index, name + "/node_weights"),
    read_alias_view(index, name + "/node_durations"),
    read_alias_view(index, name + "/node_distances"),
    @base.VectorView::new(read_bools(index, name + "/is_forward_edge")),
    @base.VectorView::new(read_bools(index, name + "/is_backward_edge")),
  )
}

///|
pub fn make_maneuver_overrides_views(
  index : @io.SharedDataIndex,
  name : String,
) -> (
  @base.VectorView[@model.StorageManeuverOverride],
  @base.VectorView[@base.NodeID],
) raise {
  (
    make_vector_view(index, name + "/overrides"),
    make_vector_view(index, name + "/node_sequences"),
  )
}

///|
pub fn make_filtered_graph_view(
  index : @io.SharedDataIndex,
  name : String,
  exclude_index : Int32,
) -> @ds.FilteredGraphView[@ch_data.EdgeData] raise {
  let prefix = name + "/exclude/" + exclude_index.to_string()
  let filter = read_bools(index, prefix + "/edge_filter")
  let nodes = read_static_nodes(index, name + "/contracted_graph/node_array")
  let edges = read_contracted_edges(
    index,
    name + "/contracted_graph/edge_array",
  )
  @ds.FilteredGraphView::new(@ds.StaticGraph::from_arrays(nodes, edges), filter)
}

///|
pub struct SearchTreeSegment {
  data : @model.EdgeBasedNodeSegment
}

///|
/// Returns the segment for the facade's spatial index adapter.
pub fn SearchTreeSegment::get_data(
  self : SearchTreeSegment,
) -> @model.EdgeBasedNodeSegment {
  self.data
}

///|
pub impl @ds.RTreeEdgeData for SearchTreeSegment with fn endpoints(self) {
  (self.data.u, self.data.v)
}

///|
pub impl @ds.RTreeEdgeData for SearchTreeSegment with fn mask_directions(
  self,
  forward,
  backward,
) {
  {
    data: {
      ..self.data,
      forward_segment_id: @base.SegmentID::new(
        self.data.forward_segment_id.id,
        self.data.forward_segment_id.enabled && forward,
      ),
      reverse_segment_id: @base.SegmentID::new(
        self.data.reverse_segment_id.id,
        self.data.reverse_segment_id.enabled && backward,
      ),
    },
  }
}

///|
pub impl @ds.RTreeEdgeData for SearchTreeSegment with fn byte_width() {
  20
}

///|
pub impl @ds.RTreeEdgeData for SearchTreeSegment with fn to_bytes(self) {
  let words = [
    self.data.forward_segment_id.id |
    (if self.data.forward_segment_id.enabled { 0x80000000U } else { 0U }),
    self.data.reverse_segment_id.id |
    (if self.data.reverse_segment_id.enabled { 0x80000000U } else { 0U }),
    self.data.u,
    self.data.v,
    self.data.fwd_segment_position.to_uint() |
    (if self.data.is_startpoint { 0x8000U } else { 0U }),
  ]
  let bytes : Array[Byte] = []
  for word in words {
    for byte in @io.Bytewise::to_bytes(word) {
      bytes.push(byte)
    }
  }
  Bytes::from_array(bytes)
}

///|
pub impl @ds.RTreeEdgeData for SearchTreeSegment with fn from_bytes(bytes) {
  if bytes.length() != 20 {
    raise @base.exception("invalid edge segment width")
  }
  let forward = bytes.unsafe_read_uint32_le(0)
  let backward = bytes.unsafe_read_uint32_le(4)
  let position = bytes.unsafe_read_uint32_le(16).to_uint16()
  {
    data: @model.EdgeBasedNodeSegment::{
      forward_segment_id: @base.SegmentID::new(
        forward & 0x7fffffffU,
        forward >> 31 == 1U,
      ),
      reverse_segment_id: @base.SegmentID::new(
        backward & 0x7fffffffU,
        backward >> 31 == 1U,
      ),
      u: bytes.unsafe_read_uint32_le(8),
      v: bytes.unsafe_read_uint32_le(12),
      fwd_segment_position: position & 0x7fffU.to_uint16(),
      is_startpoint: position.to_uint() >> 15 == 1U,
    },
  }
}

///|
pub struct OpenAreaTreeSegment {
  data : @model.AreaPolygonSegment
}

///|
/// Returns the area for the facade's spatial index adapter.
pub fn OpenAreaTreeSegment::get_data(
  self : OpenAreaTreeSegment,
) -> @model.AreaPolygonSegment {
  self.data
}

///|
pub impl @ds.RTreeEdgeData for OpenAreaTreeSegment with fn endpoints(self) {
  (self.data.u, self.data.v)
}

///|
pub impl @ds.RTreeEdgeData for OpenAreaTreeSegment with fn mask_directions(
  self,
  _,
  _,
) {
  self
}

///|
pub impl @ds.RTreeEdgeData for OpenAreaTreeSegment with fn byte_width() {
  32
}

///|
pub impl @ds.RTreeEdgeData for OpenAreaTreeSegment with fn to_bytes(self) {
  @io.Bytewise::to_bytes(self.data)
}

///|
pub impl @ds.RTreeEdgeData for OpenAreaTreeSegment with fn from_bytes(bytes) {
  { data: @io.Bytewise::from_bytes(bytes), }
}

///|
fn[Data : @ds.RTreeEdgeData] make_rtree_view(
  index : @io.SharedDataIndex,
  name : String,
  coordinate_name : String,
) -> @ds.StaticRTree[Data] raise {
  let tree_name = name + "/search_tree"
  let nodes = decode_view_block(
    index,
    tree_name,
    view_block_count(index, tree_name),
    16,
    bytes => @ds.TreeNode::from_bytes(bytes),
  )
  let starts = make_vector_view(index, name + "/search_tree_level_starts")
  let coordinates = make_coordinates_view(index, coordinate_name)
  let path_bytes = read_view_bytes(index, name + "/file_index_path")
  let mut end = 0
  while end < path_bytes.length() && path_bytes[end] != 0 {
    end += 1
  }
  let path = @utf8.decode(path_bytes[:end]) catch {
    _ => raise @base.exception("invalid file path encoding")
  }
  let status = @sys.fs_path_status(path)
  if status == -2 || status == -20 {
    raise @base.exception(
      "Could not load " + path + "Does the leaf file exist?",
    )
  }
  @ds.StaticRTree::from_file_parts(
    @base.VectorView::new(nodes),
    starts,
    path,
    coordinates,
    bytes => Data::from_bytes(bytes),
  )
}

///|
pub fn make_search_tree_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @ds.StaticRTree[SearchTreeSegment] raise {
  make_rtree_view(index, name, "/common/nbn_data/coordinates")
}

///|
pub fn make_open_area_tree_view(
  index : @io.SharedDataIndex,
  name : String,
) -> @ds.StaticRTree[OpenAreaTreeSegment] raise {
  make_rtree_view(index, name, "/common/open_areas/bbox_corners")
}
