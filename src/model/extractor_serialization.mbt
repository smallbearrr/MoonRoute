// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/serialization.hpp

///|
pub impl @io.Bytewise for EdgeBasedNode with fn byte_width() {
  12
}

///|
pub impl @io.Bytewise for EdgeBasedNode with fn to_bytes(value) {
  let geometry = (value.geometry_id.id & 0x7fffffffU) |
    (if value.geometry_id.forward { 1U << 31 } else { 0U })
  let component = (value.component_id.id & 0x7fffffffU) |
    (if value.component_id.is_tiny { 1U << 31 } else { 0U })
  let annotation = (value.annotation_id & 0x7fffffffU) |
    (if value.segregated { 1U << 31 } else { 0U })
  Bytes::from_array([
    geometry.to_byte(),
    (geometry >> 8).to_byte(),
    (geometry >> 16).to_byte(),
    (geometry >> 24).to_byte(),
    component.to_byte(),
    (component >> 8).to_byte(),
    (component >> 16).to_byte(),
    (component >> 24).to_byte(),
    annotation.to_byte(),
    (annotation >> 8).to_byte(),
    (annotation >> 16).to_byte(),
    (annotation >> 24).to_byte(),
  ])
}

///|
pub impl @io.Bytewise for EdgeBasedNode with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 12)
  let geometry = (value.geometry_id.id & 0x7fffffffU) |
    (if value.geometry_id.forward { 1U << 31 } else { 0U })
  let component = (value.component_id.id & 0x7fffffffU) |
    (if value.component_id.is_tiny { 1U << 31 } else { 0U })
  let annotation = (value.annotation_id & 0x7fffffffU) |
    (if value.segregated { 1U << 31 } else { 0U })
  target.write_uint_le(geometry)
  target.write_uint_le(component)
  target.write_uint_le(annotation)
}

///|
pub impl @io.Bytewise for EdgeBasedNode with fn from_bytes(bytes) {
  if bytes.length() != 12 {
    raise @base.exception("invalid edge-based node width")
  }
  let geometry = read_u32(bytes, 0)
  let component = read_u32(bytes, 4)
  let annotation = read_u32(bytes, 8)
  {
    geometry_id: @base.GeometryID::new(
      geometry & 0x7fffffffU,
      geometry >> 31 != 0U,
    ),
    component_id: {
      id: component & 0x7fffffffU,
      is_tiny: component >> 31 != 0U,
    },
    annotation_id: annotation & 0x7fffffffU,
    segregated: annotation >> 31 != 0U,
  }
}

///|
fn read_u32(bytes : BytesView, offset : Int32) -> UInt32 {
  bytes[offset].to_uint() |
  (bytes[offset + 1].to_uint() << 8) |
  (bytes[offset + 2].to_uint() << 16) |
  (bytes[offset + 3].to_uint() << 24)
}

///|
pub impl @io.Bytewise for Datasources with fn byte_width() {
  66048
}

///|
pub impl @io.Bytewise for Datasources with fn to_bytes(value) {
  let bytes : Array[Byte] = Array::make(66048, b'\x00')
  for id in 0..<255 {
    write_u32(bytes, id * 4, value.lengths[id])
  }
  for offset, byte in value.names {
    bytes[1020 + offset] = byte
  }
  Bytes::from_array(bytes)
}

///|
pub impl @io.Bytewise for Datasources with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 66048)
  for id in 0..<255 {
    target.write_uint_le(value.lengths[id])
  }
  for byte in value.names {
    target.write_byte(byte)
  }
  target.write_byte(0)
  target.write_byte(0)
  target.write_byte(0)
}

///|
pub impl @io.Bytewise for Datasources with fn from_bytes(bytes) {
  if bytes.length() != 66048 {
    raise @base.exception("invalid datasources width")
  }
  let sources = Datasources::new()
  for id in 0..<255 {
    let length = read_u32(bytes, id * 4)
    if length > 255U {
      raise @base.exception("invalid datasource name length")
    }
    sources.lengths[id] = length
  }
  for offset in 0..<sources.names.length() {
    sources.names[offset] = bytes[1020 + offset]
  }
  sources
}

///|
fn write_u32(bytes : Array[Byte], offset : Int32, value : UInt32) -> Unit {
  bytes[offset] = value.to_byte()
  bytes[offset + 1] = (value >> 8).to_byte()
  bytes[offset + 2] = (value >> 16).to_byte()
  bytes[offset + 3] = (value >> 24).to_byte()
}

///|
pub impl @io.Bytewise for ProfileProperties with fn byte_width() {
  2112
}

///|
pub impl @io.Bytewise for ProfileProperties with fn to_bytes(value) {
  let bytes : Array[Byte] = Array::make(2112, b'\x00')
  write_bytes(bytes, 0, @io.Bytewise::to_bytes(value.traffic_signal_penalty)[:])
  write_bytes(bytes, 4, @io.Bytewise::to_bytes(value.u_turn_penalty)[:])
  write_bytes(
    bytes,
    8,
    @io.Bytewise::to_bytes(value.max_speed_for_map_matching)[:],
  )
  write_bytes(bytes, 16, @io.Bytewise::to_bytes(value.max_collapse_distance)[:])
  bytes[24] = bool_to_byte(value.continue_straight_at_waypoint)
  bytes[25] = bool_to_byte(value.use_turn_restrictions)
  bytes[26] = bool_to_byte(value.left_hand_driving)
  bytes[27] = bool_to_byte(value.fallback_to_duration)
  // The original fixed-width char arrays can retain old name bytes after
  // the NUL terminator. Zero padding leaves the name and decoded value intact.
  write_profile_name(bytes, 28, value.weight_name, MAX_WEIGHT_NAME_LENGTH)
  for index in 0..<7 {
    write_profile_name(
      bytes,
      284 + index * 256,
      value.class_names[index],
      MAX_CLASS_NAME_LENGTH,
    )
  }
  for index in 0..<7 {
    bytes[2076 + index] = value.excludable_classes[index]
  }
  write_bytes(bytes, 2084, @io.Bytewise::to_bytes(value.weight_precision)[:])
  bytes[2088] = bool_to_byte(value.force_split_edges)
  bytes[2089] = bool_to_byte(value.call_tagless_node_function)
  bytes[2090] = bool_to_byte(value.area_emit_visibility_graph)
  write_bytes(bytes, 2096, @io.Bytewise::to_bytes(value.area_walking_speed)[:])
  write_bytes(
    bytes,
    2104,
    @io.Bytewise::to_bytes(value.area_simplify_threshold)[:],
  )
  Bytes::from_array(bytes)
}

///|
pub impl @io.Bytewise for ProfileProperties with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 2112)
  target.write_int_le(value.traffic_signal_penalty)
  target.write_int_le(value.u_turn_penalty)
  target.write_double_le(value.max_speed_for_map_matching)
  target.write_double_le(value.max_collapse_distance)
  target.write_byte(bool_to_byte(value.continue_straight_at_waypoint))
  target.write_byte(bool_to_byte(value.use_turn_restrictions))
  target.write_byte(bool_to_byte(value.left_hand_driving))
  target.write_byte(bool_to_byte(value.fallback_to_duration))
  write_profile_name_to_buffer(
    target,
    value.weight_name,
    MAX_WEIGHT_NAME_LENGTH,
  )
  for index in 0..<7 {
    write_profile_name_to_buffer(
      target,
      value.class_names[index],
      MAX_CLASS_NAME_LENGTH,
    )
  }
  for byte in value.excludable_classes {
    target.write_byte(byte)
  }
  target.write_byte(0)
  target.write_uint_le(value.weight_precision)
  target.write_byte(bool_to_byte(value.force_split_edges))
  target.write_byte(bool_to_byte(value.call_tagless_node_function))
  target.write_byte(bool_to_byte(value.area_emit_visibility_graph))
  for _ in 0..<5 {
    target.write_byte(0)
  }
  target.write_double_le(value.area_walking_speed)
  target.write_double_le(value.area_simplify_threshold)
}

///|
pub impl @io.Bytewise for ProfileProperties with fn from_bytes(bytes) {
  if bytes.length() != 2112 {
    raise @base.exception("invalid profile properties width")
  }
  let value = ProfileProperties::new()
  value.traffic_signal_penalty = @io.Bytewise::from_bytes(bytes[0:4])
  value.u_turn_penalty = @io.Bytewise::from_bytes(bytes[4:8])
  value.max_speed_for_map_matching = @io.Bytewise::from_bytes(bytes[8:16])
  value.max_collapse_distance = @io.Bytewise::from_bytes(bytes[16:24])
  value.continue_straight_at_waypoint = bytes[24] != b'\x00'
  value.use_turn_restrictions = bytes[25] != b'\x00'
  value.left_hand_driving = bytes[26] != b'\x00'
  value.fallback_to_duration = bytes[27] != b'\x00'
  value.weight_name = read_profile_name_bytes(bytes[28:284])
  for index in 0..<7 {
    let start = 284 + index * 256
    value.class_names[index] = read_profile_name_bytes(bytes[start:start + 256])
  }
  for index in 0..<7 {
    value.excludable_classes[index] = bytes[2076 + index]
  }
  value.weight_precision = @io.Bytewise::from_bytes(bytes[2084:2088])
  value.force_split_edges = bytes[2088] != b'\x00'
  value.call_tagless_node_function = bytes[2089] != b'\x00'
  value.area_emit_visibility_graph = bytes[2090] != b'\x00'
  value.area_walking_speed = @io.Bytewise::from_bytes(bytes[2096:2104])
  value.area_simplify_threshold = @io.Bytewise::from_bytes(bytes[2104:2112])
  value
}

///|
fn bool_to_byte(value : Bool) -> Byte {
  if value {
    b'\x01'
  } else {
    b'\x00'
  }
}

///|
fn write_profile_name(
  destination : Array[Byte],
  offset : Int32,
  name : String,
  max_bytes : Int32,
) -> Unit {
  let encoded = @utf8.encode(name)
  let count = profile_name_end(encoded[:max_bytes.min(encoded.length())])
  for index in 0..<count {
    destination[offset + index] = encoded[index]
  }
}

///|
fn write_profile_name_to_buffer(
  destination : @buffer.Buffer,
  name : String,
  max_bytes : Int32,
) -> Unit {
  let encoded = @utf8.encode(name)
  let count = profile_name_end(encoded[:max_bytes.min(encoded.length())])
  for index in 0..<(max_bytes + 1) {
    destination.write_byte(if index < count { encoded[index] } else { 0 })
  }
}

///|
fn write_bytes(dst : Array[Byte], offset : Int32, src : BytesView) -> Unit {
  for index in 0..<src.length() {
    dst[offset + index] = src[index]
  }
}

///|
pub fn read_profile_properties(
  reader : @io.TarFileReader,
  name : String,
) -> ProfileProperties raise {
  reader.read_one(name)
}

///|
pub fn write_profile_properties(
  writer : @io.TarFileWriter,
  name : String,
  properties : ProfileProperties,
) -> Unit raise {
  writer.write_element_count64(name, 1UL)
  writer.write_one(name, properties)
}

///|
pub fn read_datasources(
  reader : @io.TarFileReader,
  name : String,
) -> Datasources raise {
  reader.read_one(name)
}

///|
pub fn write_datasources(
  writer : @io.TarFileWriter,
  name : String,
  sources : Datasources,
) -> Unit raise {
  writer.write_element_count64(name, 1UL)
  writer.write_one(name, sources)
}

///|
pub impl @io.Bytewise for NodeBasedEdgeAnnotation with fn byte_width() {
  8
}

///|
pub impl @io.Bytewise for NodeBasedEdgeAnnotation with fn to_bytes(value) {
  let bytes : Array[Byte] = Array::make(8, 0)
  write_u32(bytes, 0, value.string_view_id)
  write_bytes(bytes, 4, @io.Bytewise::to_bytes(value.lane_description_id)[:])
  bytes[6] = value.classes
  bytes[7] = (value.travel_mode & 15) |
    (bool_to_byte(value.is_left_hand_driving) << 4)
  Bytes::from_array(bytes)
}

///|
pub impl @io.Bytewise for NodeBasedEdgeAnnotation with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 8)
  target.write_uint_le(value.string_view_id)
  target.write_uint16_le(value.lane_description_id)
  target.write_byte(value.classes)
  target.write_byte(
    (value.travel_mode & 15) | (bool_to_byte(value.is_left_hand_driving) << 4),
  )
}

///|
pub impl @io.Bytewise for NodeBasedEdgeAnnotation with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid edge annotation width")
  }
  {
    string_view_id: read_u32(bytes, 0),
    lane_description_id: @io.Bytewise::from_bytes(bytes[4:6]),
    classes: bytes[6],
    travel_mode: bytes[7] & 15,
    is_left_hand_driving: (bytes[7] & 16) != 0,
  }
}

///|
pub fn read_edge_based_node_data(
  reader : @io.TarFileReader,
  name : String,
) -> EdgeBasedNodeDataContainer raise {
  let container = EdgeBasedNodeDataContainer::new()
  read_edge_based_node_data_into(reader, name, container)
  container
}

///|
pub trait EdgeBasedNodeDataArchive {
  fn node_data_storage(Self) -> EdgeBasedNodeDataContainerImpl
}

///|
pub impl EdgeBasedNodeDataArchive for EdgeBasedNodeDataContainerImpl with fn node_data_storage(
  self,
) {
  self
}

///|
pub impl EdgeBasedNodeDataArchive for EdgeBasedNodeDataContainer with fn node_data_storage(
  self,
) {
  self.data
}

///|
pub impl EdgeBasedNodeDataArchive for EdgeBasedNodeDataExternalContainer with fn node_data_storage(
  self,
) {
  self.data
}

///|
pub impl EdgeBasedNodeDataArchive for EdgeBasedNodeDataView with fn node_data_storage(
  self,
) {
  self.data
}

///|
pub fn[T : EdgeBasedNodeDataArchive] read_edge_based_node_data_into(
  reader : @io.TarFileReader,
  name : String,
  data : T,
) -> Unit raise {
  data
  .node_data_storage()
  .read((_, _) => {
    let nodes : Array[EdgeBasedNode] = []
    let annotations : Array[NodeBasedEdgeAnnotation] = []
    @io.read_tar_array(reader, name + "/nodes", nodes)
    @io.read_tar_array(reader, name + "/annotations", annotations)
    (nodes, annotations)
  })
}

///|
pub fn[T : EdgeBasedNodeDataArchive] write_edge_based_node_data(
  writer : @io.TarFileWriter,
  name : String,
  data : T,
) -> Unit raise {
  data
  .node_data_storage()
  .write((nodes, annotations) => {
    write_serialized_array(writer, name + "/nodes", nodes)
    write_serialized_array(writer, name + "/annotations", annotations)
  })
}

///|
fn extractor_archive_reader(reader : @io.TarFileReader) -> @ds.ArchiveReader {
  {
    read_bytes: name => reader.read_entry_bytes(name),
    read_words32: (name, count) => reader.read_into(name, count~),
    read_words64: (name, count) => reader.read_into(name, count~),
  }
}

///|
fn extractor_archive_writer(writer : @io.TarFileWriter) -> @ds.ArchiveWriter {
  {
    write_bytes: (name, bytes) => writer.write_bytes_entry(name, bytes),
    write_words32: (name, values) => writer.write_from(name, values),
    write_words64: (name, values) => writer.write_from(name, values),
  }
}

///|
pub fn read_intersection_bearings(
  reader : @io.TarFileReader,
  name : String,
) -> IntersectionBearingsContainer raise {
  IntersectionBearingsContainer::read(extractor_archive_reader(reader), name)
}

///|
pub fn read_intersection_bearings_into(
  reader : @io.TarFileReader,
  name : String,
  view : IntersectionBearingsView,
) -> Unit raise {
  let ranges = view.ranges
  let data = IntersectionBearingsContainer::read(
    extractor_archive_reader(reader),
    name,
    block_size=ranges.block_size(),
  )
  let (value_count, node_count, block_count) = data.archive_lengths()
  let (value_capacity, node_capacity, block_capacity) = view.archive_lengths()
  check_archive_view_capacity(value_count, value_capacity)
  check_archive_view_capacity(node_count, node_capacity)
  check_archive_view_capacity(
    block_count,
    block_capacity.min(ranges.diff_blocks.length()),
  )
  for index in 0..<block_count {
    check_archive_view_capacity(
      data.ranges.diff_blocks[index].length(),
      ranges.diff_blocks[index].length(),
    )
  }

  data.values.blit_to(view.values)
  data.node_to_class_id.blit_to(view.node_to_class_id)
  data.ranges.block_offsets.blit_to(ranges.block_offsets)
  for index in 0..<block_count {
    data.ranges.diff_blocks[index].blit_to(ranges.diff_blocks[index])
  }
  view.ranges = @ds.RangeTable::new_encoded(
    block_size=ranges.block_size(),
    ranges.block_offsets,
    ranges.diff_blocks,
    data.ranges.sum_lengths,
  )
  view.archive_view_lengths = Some((value_count, node_count, block_count))
}

///|
pub fn write_intersection_bearings(
  writer : @io.TarFileWriter,
  name : String,
  data : IntersectionBearingsContainer,
) -> Unit raise {
  data.write(extractor_archive_writer(writer), name)
}

///|
pub fn read_segment_data(
  reader : @io.TarFileReader,
  name : String,
) -> SegmentDataContainer raise {
  SegmentDataContainerImpl::read(extractor_archive_reader(reader), name)
}

///|
pub fn read_segment_data_into(
  reader : @io.TarFileReader,
  name : String,
  view : SegmentDataView,
) -> Unit raise {
  let data = read_segment_data(reader, name)
  let (index_count, node_count, forward_count, reverse_count) = data.archive_lengths()
  let (index_capacity, node_capacity, forward_capacity, reverse_capacity) = view.archive_lengths()
  check_archive_view_capacity(index_count, index_capacity)
  check_archive_view_capacity(node_count, node_capacity)
  check_archive_view_capacity(forward_count, forward_capacity)
  check_archive_view_capacity(reverse_count, reverse_capacity)
  let forward_weights = bind_packed_archive_view(
    view.forward_weights,
    data.forward_weights,
  )
  let reverse_weights = bind_packed_archive_view(
    view.reverse_weights,
    data.reverse_weights,
  )
  let forward_durations = bind_packed_archive_view(
    view.forward_durations,
    data.forward_durations,
  )
  let reverse_durations = bind_packed_archive_view(
    view.reverse_durations,
    data.reverse_durations,
  )

  data.index.blit_to(view.index)
  data.nodes.blit_to(view.nodes)
  data.forward_datasources.blit_to(view.forward_datasources)
  data.reverse_datasources.blit_to(view.reverse_datasources)
  data.forward_weights.words.blit_to(
    forward_weights.words,
    dst_offset=forward_weights.word_offset,
  )
  data.reverse_weights.words.blit_to(
    reverse_weights.words,
    dst_offset=reverse_weights.word_offset,
  )
  data.forward_durations.words.blit_to(
    forward_durations.words,
    dst_offset=forward_durations.word_offset,
  )
  data.reverse_durations.words.blit_to(
    reverse_durations.words,
    dst_offset=reverse_durations.word_offset,
  )
  view.forward_weights = forward_weights
  view.reverse_weights = reverse_weights
  view.forward_durations = forward_durations
  view.reverse_durations = reverse_durations
  view.archive_view_lengths = Some(
    (index_count, node_count, forward_count, reverse_count),
  )
}

///|
fn check_archive_view_capacity(
  count : Int32,
  available : Int32,
) -> Unit raise @base.Exception {
  if count > available {
    raise @base.exception("extractor archive destination view is too small")
  }
}

///|
fn[T : @ds.PackedValue] bind_packed_archive_view(
  destination : @ds.PackedVector[T],
  source : @ds.PackedVector[T],
) -> @ds.PackedVectorView[T] raise @base.Exception {
  if destination.value_size() != source.value_size() {
    raise @base.exception("mismatched packed vector width")
  }
  let available_words = destination.view_word_count.unwrap_or(
    destination.words.length() - destination.word_offset,
  )
  check_archive_view_capacity(source.words.length(), available_words)
  @ds.PackedVector::new_view(
    width=source.value_size(),
    destination.words,
    source.size(),
    offset=destination.word_offset,
    length=source.words.length(),
  )
}

///|
pub fn write_segment_data(
  writer : @io.TarFileWriter,
  name : String,
  data : SegmentDataContainer,
) -> Unit raise {
  data.write(extractor_archive_writer(writer), name)
}

///|
pub fn read_string_table(
  reader : @io.TarFileReader,
  name : String,
) -> StringTable raise {
  StringTable::read(extractor_archive_reader(reader), name)
}

///|
pub fn read_string_table_into(
  reader : @io.TarFileReader,
  name : String,
  view : StringTableView,
) -> Unit raise {
  let data = view.data
  let _ = @io.read_indexed_data_view(
    reader,
    name,
    data.blocks,
    data.bytes,
    block_size=data.block_size(),
    variable=data.variable,
  )
}

///|
pub fn write_string_table(
  writer : @io.TarFileWriter,
  name : String,
  table : StringTable,
) -> Unit raise {
  table.write(extractor_archive_writer(writer), name)
}

///|
fn read_condition_count(reader : @io.BufferReader) -> Int32 raise {
  let count = reader.read_element_count64()
  if count > 2147483647UL {
    raise @base.exception("condition vector exceeds array capacity")
  }
  count.to_int()
}

///|
fn encode_condition_modifier(value : @ds.Modifier) -> Int32 {
  match value {
    Unknown => 0
    Open => 1
    Closed => 2
    Off => 3
    Is24_7 => 4
  }
}

///|
fn decode_condition_modifier(value : Int32) -> @ds.Modifier raise {
  match value {
    0 => Unknown
    1 => Open
    2 => Closed
    3 => Off
    4 => Is24_7
    _ => raise @base.exception("invalid condition modifier")
  }
}

///|
fn write_condition_time(writer : @io.BufferWriter, value : @ds.Time) -> Unit {
  let event : Byte = match value.event {
    Invalid => 0
    NoEvent => 1
    Dawn => 2
    Sunrise => 3
    Sunset => 4
    Dusk => 5
  }
  writer.write_from([event, 0, 0, 0])
  writer.write_from(value.minutes)
}

///|
fn read_condition_time(reader : @io.BufferReader) -> @ds.Time raise {
  let event : UInt32 = reader.read_into()
  let event = match event & 255U {
    0U => @ds.Invalid
    1U => @ds.NoEvent
    2U => @ds.Dawn
    3U => @ds.Sunrise
    4U => @ds.Sunset
    5U => @ds.Dusk
    _ => raise @base.exception("invalid condition time event")
  }
  { event, minutes: reader.read_into(), }
}

///|
fn write_condition_monthday(
  writer : @io.BufferWriter,
  value : @ds.Monthday,
) -> Unit {
  writer.write_from(value.year)
  writer.write_from([value.month.to_byte(), value.day.to_byte(), 0, 0])
}

///|
fn read_condition_monthday(reader : @io.BufferReader) -> @ds.Monthday raise {
  let year = reader.read_into()
  let fields : UInt32 = reader.read_into()
  let month = (fields & 255U).reinterpret_as_int()
  let day = ((fields >> 8) & 255U).reinterpret_as_int()
  {
    year,
    month: if month < 128 {
      month
    } else {
      month - 256
    },
    day: if day < 128 {
      day
    } else {
      day - 256
    },
  }
}

///|
pub fn write_conditional_turn_penalty(
  writer : @io.BufferWriter,
  penalty : ConditionalTurnPenalty,
) -> Unit {
  writer.write_from(penalty.turn_offset)
  writer.write_from(penalty.location.lat.0)
  writer.write_from(penalty.location.lon.0)
  writer.write_element_count64(penalty.conditions.length().to_uint64())
  for condition in penalty.conditions {
    writer.write_from(encode_condition_modifier(condition.modifier))
    writer.write_element_count64(condition.times.length().to_uint64())
    for span in condition.times {
      write_condition_time(writer, span.from)
      write_condition_time(writer, span.to)
    }
    writer.write_element_count64(condition.weekdays.length().to_uint64())
    for span in condition.weekdays {
      writer.write_from(span.weekdays)
      writer.write_from(span.overnight_weekdays)
    }
    writer.write_element_count64(condition.monthdays.length().to_uint64())
    for span in condition.monthdays {
      write_condition_monthday(writer, span.from)
      write_condition_monthday(writer, span.to)
    }
  }
}

///|
pub fn read_conditional_turn_penalty(
  reader : @io.BufferReader,
) -> ConditionalTurnPenalty raise {
  let turn_offset = reader.read_into()
  let lat = @geo.FixedLatitude(reader.read_into())
  let lon = @geo.FixedLongitude(reader.read_into())
  let conditions : Array[@ds.OpeningHours] = []
  for _ in 0..<read_condition_count(reader) {
    let modifier = decode_condition_modifier(reader.read_into())
    let times : Array[@ds.TimeSpan] = []
    for _ in 0..<read_condition_count(reader) {
      let from = read_condition_time(reader)
      let to = read_condition_time(reader)
      times.push({ from, to, })
    }
    let weekdays : Array[@ds.WeekdayRange] = []
    for _ in 0..<read_condition_count(reader) {
      let weekdays_bits = reader.read_into()
      let overnight_weekdays = reader.read_into()
      weekdays.push({ weekdays: weekdays_bits, overnight_weekdays, })
    }
    let monthdays : Array[@ds.MonthdayRange] = []
    for _ in 0..<read_condition_count(reader) {
      let from = read_condition_monthday(reader)
      let to = read_condition_monthday(reader)
      monthdays.push({ from, to, })
    }
    conditions.push({ times, weekdays, monthdays, modifier, })
  }
  { turn_offset, location: @geo.Coordinate::new(lon, lat), conditions, }
}

///|
pub fn write_conditional_turn_penalties_to_buffer(
  writer : @io.BufferWriter,
  penalties : ArrayView[ConditionalTurnPenalty],
) -> Unit {
  writer.write_element_count64(penalties.length().to_uint64())
  for penalty in penalties {
    write_conditional_turn_penalty(writer, penalty)
  }
}

///|
pub fn read_conditional_turn_penalties_from_buffer(
  reader : @io.BufferReader,
) -> Array[ConditionalTurnPenalty] raise {
  let penalties = []
  for _ in 0..<read_condition_count(reader) {
    penalties.push(read_conditional_turn_penalty(reader))
  }
  penalties
}

///|
pub fn write_conditional_turn_penalties(
  writer : @io.TarFileWriter,
  name : String,
  penalties : ArrayView[ConditionalTurnPenalty],
) -> Unit raise {
  let buffer = @io.BufferWriter::new()
  write_conditional_turn_penalties_to_buffer(buffer, penalties)
  @io.write_tar_bytes(writer, name, buffer.get_buffer())
}

///|
pub fn read_conditional_turn_penalties(
  reader : @io.TarFileReader,
  name : String,
) -> Array[ConditionalTurnPenalty] raise {
  let bytes = @io.read_tar_bytes(reader, name)
  read_conditional_turn_penalties_from_buffer(@io.BufferReader::new(bytes))
}
