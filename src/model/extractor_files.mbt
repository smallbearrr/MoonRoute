// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/files.hpp

///|
pub impl @io.Bytewise for AreaPolygonSegment with fn byte_width() {
  32
}

///|
pub impl @io.Bytewise for AreaPolygonSegment with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.u)
  writer.write_from(value.v)
  writer.write_from(value.vertices_offset)
  writer.write_from(value.num_vertices)
  writer.write_from(value.rings_offset)
  writer.write_from(value.num_rings)
  writer.write_from(value.walking_speed)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for AreaPolygonSegment with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 32)
  target.write_uint_le(value.u)
  target.write_uint_le(value.v)
  target.write_uint_le(value.vertices_offset)
  target.write_uint_le(value.num_vertices)
  target.write_uint_le(value.rings_offset)
  target.write_uint_le(value.num_rings)
  target.write_double_le(value.walking_speed)
}

///|
pub impl @io.Bytewise for AreaPolygonSegment with fn from_bytes(bytes) {
  if bytes.length() != 32 {
    raise @base.exception("invalid open area width")
  }
  {
    u: bytes.unsafe_read_uint32_le(0),
    v: bytes.unsafe_read_uint32_le(4),
    vertices_offset: bytes.unsafe_read_uint32_le(8),
    num_vertices: bytes.unsafe_read_uint32_le(12),
    rings_offset: bytes.unsafe_read_uint32_le(16),
    num_rings: bytes.unsafe_read_uint32_le(20),
    walking_speed: bytes.unsafe_read_uint64_le(24).reinterpret_as_double(),
  }
}

///|
struct FileCoordinate {
  lon : Int32
  lat : Int32
}

///|
pub impl @io.Bytewise for FileCoordinate with fn byte_width() {
  8
}

///|
pub impl @io.Bytewise for FileCoordinate with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.lon)
  writer.write_from(value.lat)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for FileCoordinate with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 8)
  target.write_int_le(value.lon)
  target.write_int_le(value.lat)
}

///|
pub impl @io.Bytewise for FileCoordinate with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid coordinate width")
  }
  {
    lon: bytes.unsafe_read_uint32_le(0).reinterpret_as_int(),
    lat: bytes.unsafe_read_uint32_le(4).reinterpret_as_int(),
  }
}

///|
fn file_coordinates(
  values : ArrayView[@geo.Coordinate],
) -> Array[FileCoordinate] {
  values.map(value => { lon: value.lon.0, lat: value.lat.0, })
}

///|
fn decode_file_coordinates(
  values : Array[FileCoordinate],
) -> Array[@geo.Coordinate] {
  values.map(value => {
    @geo.Coordinate::new(
      @geo.FixedLongitude(value.lon),
      @geo.FixedLatitude(value.lat),
    )
  })
}

///|
pub fn write_open_areas(
  path : String,
  areas : ArrayView[AreaPolygonSegment],
  bbox_corners : ArrayView[@geo.Coordinate],
  vertices : ArrayView[@geo.Coordinate],
  ring_lengths : ArrayView[UInt32],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    @io.write_tar_array(writer, "/common/open_areas/areas", areas.to_owned())
    @io.write_tar_array(
      writer,
      "/common/open_areas/bbox_corners",
      file_coordinates(bbox_corners),
    )
    @io.write_tar_array(
      writer,
      "/common/open_areas/vertices",
      file_coordinates(vertices),
    )
    @io.write_tar_array(
      writer,
      "/common/open_areas/ring_lengths",
      ring_lengths.to_owned(),
    )
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_open_areas(
  path : String,
) -> (
  Array[AreaPolygonSegment],
  Array[@geo.Coordinate],
  Array[@geo.Coordinate],
  Array[UInt32],
) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let areas : Array[AreaPolygonSegment] = []
    let bbox_coordinates : Array[FileCoordinate] = []
    let vertex_coordinates : Array[FileCoordinate] = []
    let ring_lengths : Array[UInt32] = []
    @io.read_tar_array(reader, "/common/open_areas/areas", areas)
    @io.read_tar_array(
      reader, "/common/open_areas/bbox_corners", bbox_coordinates,
    )
    @io.read_tar_array(
      reader, "/common/open_areas/vertices", vertex_coordinates,
    )
    @io.read_tar_array(reader, "/common/open_areas/ring_lengths", ring_lengths)
    (
      areas,
      decode_file_coordinates(bbox_coordinates),
      decode_file_coordinates(vertex_coordinates),
      ring_lengths,
    )
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
fn write_extractor_archive(
  path : String,
  write : (@io.TarFileWriter) -> Unit raise,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  write(writer) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
/// Container form of `writeIntersections`, shared with `write_intersections_view`.
pub fn write_intersections(
  path : String,
  intersection_bearings : IntersectionBearingsContainer,
  entry_classes : ArrayView[EntryClass],
) -> Unit raise {
  write_intersections_view(path, intersection_bearings, entry_classes)
}

///|
/// View form of the same `writeIntersections` template as `write_intersections`.
pub fn write_intersections_view(
  path : String,
  intersection_bearings : IntersectionBearingsView,
  entry_classes : ArrayView[EntryClass],
) -> Unit raise {
  write_extractor_archive(path, writer => {
    write_intersection_bearings(
      writer, "/common/intersection_bearings", intersection_bearings,
    )
    write_serialized_array(writer, "/common/entry_classes", entry_classes)
  })
}

///|
pub fn read_intersections(
  path : String,
) -> (IntersectionBearingsContainer, Array[EntryClass]) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let intersection_bearings = read_intersection_bearings(
      reader, "/common/intersection_bearings",
    )
    let entry_classes : Array[EntryClass] = []
    @io.read_tar_array(reader, "/common/entry_classes", entry_classes)
    (intersection_bearings, entry_classes)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn read_intersections_into(
  path : String,
  intersection_bearings : IntersectionBearingsView,
) -> Array[EntryClass] raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    read_intersection_bearings_into(
      reader, "/common/intersection_bearings", intersection_bearings,
    )
    let entry_classes : Array[EntryClass] = []
    @io.read_tar_array(reader, "/common/entry_classes", entry_classes)
    entry_classes
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub impl @io.Bytewise for EntryClass with fn byte_width() {
  8
}

///|
pub impl @io.Bytewise for EntryClass with fn to_bytes(value) {
  @io.Bytewise::to_bytes(value.enabled_entries_flags)
}

///|
pub impl @io.Bytewise for EntryClass with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 8)
  target.write_uint64_le(value.enabled_entries_flags)
}

///|
pub impl @io.Bytewise for EntryClass with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid entry class width")
  }
  { enabled_entries_flags: bytes.unsafe_read_uint64_le(0), }
}

///|
pub impl @io.Bytewise for LaneTupleIdPair with fn byte_width() {
  4
}

///|
pub impl @io.Bytewise for LaneTupleIdPair with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.first.lanes_in_turn)
  writer.write_from(value.first.first_lane_from_the_right)
  writer.write_from(value.second)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for LaneTupleIdPair with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 4)
  target.write_byte(value.first.lanes_in_turn)
  target.write_byte(value.first.first_lane_from_the_right)
  target.write_uint16_le(value.second)
}

///|
pub impl @io.Bytewise for LaneTupleIdPair with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid lane tuple width")
  }
  {
    first: { lanes_in_turn: bytes[0], first_lane_from_the_right: bytes[1], },
    second: bytes.unsafe_read_uint16_le(2),
  }
}

///|
pub impl @io.Bytewise for EdgeBasedEdge with fn byte_width() {
  24
}

///|
fn packed_edge_duration(data : EdgeData) -> UInt32 {
  let duration = data.duration.value().reinterpret_as_uint() & 0x3fffffffU
  let flags = (if data.forward { 1U << 30 } else { 0U }) |
    (if data.backward { 1U << 31 } else { 0U })
  duration | flags
}

///|
pub impl @io.Bytewise for EdgeBasedEdge with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.source)
  writer.write_from(value.target)
  writer.write_from(value.data.turn_id)
  writer.write_from(value.data.weight.value())
  writer.write_from(value.data.distance.value())
  writer.write_from(packed_edge_duration(value.data))
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for EdgeBasedEdge with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 24)
  target.write_uint_le(value.source)
  target.write_uint_le(value.target)
  target.write_uint_le(value.data.turn_id)
  target.write_int_le(value.data.weight.value())
  target.write_float_le(value.data.distance.value())
  target.write_uint_le(packed_edge_duration(value.data))
}

///|
pub impl @io.Bytewise for EdgeBasedEdge with fn from_bytes(bytes) {
  if bytes.length() != 24 {
    raise @base.exception("invalid edge-based edge width")
  }
  let source = bytes.unsafe_read_uint32_le(0)
  let target = bytes.unsafe_read_uint32_le(4)
  let turn_id = bytes.unsafe_read_uint32_le(8)
  let weight = @base.to_alias(
    bytes.unsafe_read_uint32_le(12).reinterpret_as_int(),
  )
  let distance = @base.to_alias(
    Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(16)),
  )
  let packed = bytes.unsafe_read_uint32_le(20)
  let duration = @base.to_alias((packed & 0x3fffffffU).reinterpret_as_int())
  EdgeBasedEdge::with_data(
    source,
    target,
    EdgeData::with_values(
      turn_id,
      weight,
      distance,
      duration,
      (packed & (1U << 30)) != 0U,
      (packed & (1U << 31)) != 0U,
    ),
  )
}

///|
pub impl @io.Bytewise for StorageManeuverOverride with fn byte_width() {
  24
}

///|
pub impl @io.Bytewise for StorageManeuverOverride with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.node_sequence_offset_begin)
  writer.write_from(value.node_sequence_offset_end)
  writer.write_from(value.start_node)
  writer.write_from(value.instruction_node)
  writer.write_from(value.override_type.to_int())
  writer.write_from(value.direction.to_int())
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for StorageManeuverOverride with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 24)
  target.write_uint_le(value.node_sequence_offset_begin)
  target.write_uint_le(value.node_sequence_offset_end)
  target.write_uint_le(value.start_node)
  target.write_uint_le(value.instruction_node)
  target.write_int_le(value.override_type.to_int())
  target.write_int_le(value.direction.to_int())
}

///|
pub impl @io.Bytewise for StorageManeuverOverride with fn from_bytes(bytes) {
  if bytes.length() != 24 {
    raise @base.exception("invalid maneuver override width")
  }
  let begin_offset = bytes.unsafe_read_uint32_le(0)
  let end_offset = bytes.unsafe_read_uint32_le(4)
  let start_node = bytes.unsafe_read_uint32_le(8)
  let instruction_node = bytes.unsafe_read_uint32_le(12)
  let override_type = bytes.unsafe_read_uint32_le(16).reinterpret_as_int()
  let direction = bytes.unsafe_read_uint32_le(20).reinterpret_as_int()
  {
    node_sequence_offset_begin: begin_offset,
    node_sequence_offset_end: end_offset,
    start_node,
    instruction_node,
    override_type: override_type.to_byte(),
    direction: direction.to_byte(),
  }
}

///|
pub impl @io.Bytewise for QueryNode with fn byte_width() {
  16
}

///|
pub impl @io.Bytewise for QueryNode with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.lon.0)
  writer.write_from(value.lat.0)
  writer.write_from(value.node_id.value())
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for QueryNode with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 16)
  target.write_int_le(value.lon.0)
  target.write_int_le(value.lat.0)
  target.write_uint64_le(value.node_id.value())
}

///|
pub impl @io.Bytewise for QueryNode with fn from_bytes(bytes) {
  if bytes.length() != 16 {
    raise @base.exception("invalid query node width")
  }
  QueryNode::new(
    @geo.FixedLongitude(bytes.unsafe_read_uint32_le(0).reinterpret_as_int()),
    @geo.FixedLatitude(bytes.unsafe_read_uint32_le(4).reinterpret_as_int()),
    @base.to_alias(bytes.unsafe_read_uint64_le(8)),
  )
}

///|
pub impl @io.Bytewise for NBGToEBG with fn byte_width() {
  16
}

///|
pub impl @io.Bytewise for NBGToEBG with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.u)
  writer.write_from(value.v)
  writer.write_from(value.forward_ebg_node)
  writer.write_from(value.backward_ebg_node)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for NBGToEBG with fn encode(value, target, expected_width) {
  check_serialized_width(expected_width, 16)
  target.write_uint_le(value.u)
  target.write_uint_le(value.v)
  target.write_uint_le(value.forward_ebg_node)
  target.write_uint_le(value.backward_ebg_node)
}

///|
pub impl @io.Bytewise for NBGToEBG with fn from_bytes(bytes) {
  if bytes.length() != 16 {
    raise @base.exception("invalid graph mapping width")
  }
  let u = bytes.unsafe_read_uint32_le(0)
  let v = bytes.unsafe_read_uint32_le(4)
  let forward_ebg_node = bytes.unsafe_read_uint32_le(8)
  let backward_ebg_node = bytes.unsafe_read_uint32_le(12)
  { u, v, forward_ebg_node, backward_ebg_node, }
}

///|
pub impl @io.Bytewise for CompressedNodeBasedGraphEdge with fn byte_width() {
  8
}

///|
pub impl @io.Bytewise for CompressedNodeBasedGraphEdge with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.source)
  writer.write_from(value.target)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for CompressedNodeBasedGraphEdge with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 8)
  target.write_uint_le(value.source)
  target.write_uint_le(value.target)
}

///|
pub impl @io.Bytewise for CompressedNodeBasedGraphEdge with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid compressed graph edge width")
  }
  let source = bytes.unsafe_read_uint32_le(0)
  let target = bytes.unsafe_read_uint32_le(4)
  { source, target, }
}

///|
pub impl @io.Bytewise for NodeBasedEdge with fn byte_width() {
  32
}

///|
pub impl @io.Bytewise for NodeBasedEdge with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.source)
  writer.write_from(value.target)
  writer.write_from(value.weight.value())
  writer.write_from(value.duration.value())
  writer.write_from(value.distance.value())
  let geometry = value.geometry_id.id |
    (if value.geometry_id.forward { 1U << 31 } else { 0U })
  writer.write_from(geometry)
  writer.write_from(value.annotation_data)
  let flags = value.flags
  let road = flags.road_classification
  let edge_flags = (if flags.forward { 1U } else { 0U }) |
    (if flags.backward { 1U << 1 } else { 0U }) |
    (if flags.is_split { 1U << 2 } else { 0U }) |
    (if flags.roundabout { 1U << 3 } else { 0U }) |
    (if flags.circular { 1U << 4 } else { 0U }) |
    (if flags.startpoint { 1U << 5 } else { 0U }) |
    (if flags.restricted { 1U << 6 } else { 0U })
  let road_flags = (if road.motorway_class { 1U } else { 0U }) |
    (if road.link_class { 1U << 1 } else { 0U }) |
    (if road.may_be_ignored { 1U << 2 } else { 0U }) |
    ((road.road_priority_class.to_uint() & 31U) << 3)
  let turns = (flags.highway_turn_classification.to_uint() & 15U) |
    ((flags.access_turn_classification.to_uint() & 15U) << 4)
  writer.write_from(edge_flags.to_byte())
  writer.write_from(road_flags.to_byte())
  writer.write_from(road.number_of_lanes)
  writer.write_from(turns.to_byte())
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for NodeBasedEdge with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 32)
  target.write_uint_le(value.source)
  target.write_uint_le(value.target)
  target.write_int_le(value.weight.value())
  target.write_int_le(value.duration.value())
  target.write_float_le(value.distance.value())
  let geometry = value.geometry_id.id |
    (if value.geometry_id.forward { 1U << 31 } else { 0U })
  target.write_uint_le(geometry)
  target.write_uint_le(value.annotation_data)
  let flags = value.flags
  let road = flags.road_classification
  let edge_flags = (if flags.forward { 1U } else { 0U }) |
    (if flags.backward { 1U << 1 } else { 0U }) |
    (if flags.is_split { 1U << 2 } else { 0U }) |
    (if flags.roundabout { 1U << 3 } else { 0U }) |
    (if flags.circular { 1U << 4 } else { 0U }) |
    (if flags.startpoint { 1U << 5 } else { 0U }) |
    (if flags.restricted { 1U << 6 } else { 0U })
  let road_flags = (if road.motorway_class { 1U } else { 0U }) |
    (if road.link_class { 1U << 1 } else { 0U }) |
    (if road.may_be_ignored { 1U << 2 } else { 0U }) |
    ((road.road_priority_class.to_uint() & 31U) << 3)
  let turns = (flags.highway_turn_classification.to_uint() & 15U) |
    ((flags.access_turn_classification.to_uint() & 15U) << 4)
  target.write_byte(edge_flags.to_byte())
  target.write_byte(road_flags.to_byte())
  target.write_byte(road.number_of_lanes)
  target.write_byte(turns.to_byte())
}

///|
pub impl @io.Bytewise for NodeBasedEdge with fn from_bytes(bytes) {
  if bytes.length() != 32 {
    raise @base.exception("invalid node-based edge width")
  }
  let source = bytes.unsafe_read_uint32_le(0)
  let target = bytes.unsafe_read_uint32_le(4)
  let weight = @base.to_alias(
    bytes.unsafe_read_uint32_le(8).reinterpret_as_int(),
  )
  let duration = @base.to_alias(
    bytes.unsafe_read_uint32_le(12).reinterpret_as_int(),
  )
  let distance = @base.to_alias(
    Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(16)),
  )
  let geometry = bytes.unsafe_read_uint32_le(20)
  let annotation_data = bytes.unsafe_read_uint32_le(24)
  let edge_flags = bytes[28]
  let road_flags = bytes[29]
  let lanes = bytes[30]
  let turns = bytes[31]
  let flags = NodeBasedEdgeClassification::with_values(
    (edge_flags & 1) != 0,
    (edge_flags & 2) != 0,
    (edge_flags & 4) != 0,
    (edge_flags & 8) != 0,
    (edge_flags & 16) != 0,
    (edge_flags & 32) != 0,
    (edge_flags & 64) != 0,
    RoadClassification::with_values(
      (road_flags & 1) != 0,
      (road_flags & 2) != 0,
      (road_flags & 4) != 0,
      (road_flags >> 3) & 31,
      lanes,
    ),
    turns & 15,
    (turns >> 4) & 15,
  )
  NodeBasedEdge::with_values(
    source,
    target,
    weight,
    duration,
    distance,
    @base.GeometryID::new(geometry & 0x7fffffffU, geometry >> 31 != 0U),
    annotation_data,
    flags,
  )
}

///|
/// Container form of `writeNodes`, shared with `write_nodes_view`.
pub fn write_nodes(
  path : String,
  coordinates : ArrayView[@geo.Coordinate],
  osm_node_ids : PackedOSMIDs,
) -> Unit raise {
  write_nodes_view(path, coordinates, osm_node_ids)
}

///|
/// View form of the same `writeNodes` template as `write_nodes`.
pub fn write_nodes_view(
  path : String,
  coordinates : ArrayView[@geo.Coordinate],
  osm_node_ids : PackedOSMIDsView,
) -> Unit raise {
  write_extractor_archive(path, writer => {
    @io.write_tar_array(
      writer,
      "/common/nbn_data/coordinates",
      file_coordinates(coordinates),
    )
    osm_node_ids.write(
      extractor_archive_writer(writer),
      "/common/nbn_data/osm_node_ids",
    )
  })
}

///|
pub fn read_nodes(
  path : String,
) -> (Array[@geo.Coordinate], PackedOSMIDs) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let file_values : Array[FileCoordinate] = []
    @io.read_tar_array(reader, "/common/nbn_data/coordinates", file_values)
    let coordinates = decode_file_coordinates(file_values)
    let osm_node_ids = PackedOSMIDs::read(
      extractor_archive_reader(reader),
      "/common/nbn_data/osm_node_ids",
    )
    (coordinates, osm_node_ids)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
/// Binds a view to the packed ID words so that writes to the view share storage.
pub fn PackedOSMIDs::view(
  self : PackedOSMIDs,
) -> PackedOSMIDsView raise @base.Exception {
  let packed = self.values
  {
    values: @ds.PackedVector::new_view(
      width=PACKED_OSM_ID_BITS,
      packed.words,
      packed.size(),
      offset=packed.word_offset,
      length=packed.view_word_count.unwrap_or(
        packed.words.length() - packed.word_offset,
      ),
    ),
  }
}

///|
/// Reads the node coordinates and packed IDs into caller-provided storage.
pub fn read_nodes_into(
  path : String,
  coordinates : @base.VectorView[@geo.Coordinate],
  osm_node_ids : PackedOSMIDsView,
) -> Unit raise {
  let (decoded_coordinates, decoded_ids) = read_nodes(path)
  check_archive_view_capacity(decoded_coordinates.length(), coordinates.size())
  let destination = osm_node_ids.values
  let source = decoded_ids.values
  let ids = if destination.view_word_count is Some(_) {
    let view = bind_packed_archive_view(destination, source)
    source.words.blit_to(view.words, dst_offset=view.word_offset)
    view
  } else {
    source
  }
  for index, coordinate in decoded_coordinates {
    coordinates[index] = coordinate
  }
  coordinates.reset_length(decoded_coordinates.length())
  osm_node_ids.values = ids
}

///|
pub fn read_node_coordinates(path : String) -> Array[@geo.Coordinate] raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let file_values : Array[FileCoordinate] = []
    @io.read_tar_array(reader, "/common/nbn_data/coordinates", file_values)
    decode_file_coordinates(file_values)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn read_raw_nb_graph(
  path : String,
) -> (Array[@geo.Coordinate], PackedOSMIDs, Array[NodeBasedEdge]) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let raw_nodes : Array[QueryNode] = []
    @io.read_tar_array(reader, "/extractor/nodes", raw_nodes)
    let coordinates : Array[@geo.Coordinate] = []
    let osm_node_ids = PackedOSMIDs::new()
    for node in raw_nodes {
      coordinates.push(@geo.Coordinate::new(node.lon, node.lat))
      checkPackedOSMNodeIdFits(node.node_id)
      osm_node_ids.push_back(node.node_id)
    }
    let edges : Array[NodeBasedEdge] = []
    @io.read_tar_array(reader, "/extractor/edges", edges)
    (coordinates, osm_node_ids, edges)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
/// Container form of `writeSegmentData`, shared with `write_segment_data_file_view`.
pub fn write_segment_data_file(
  path : String,
  segment_data : SegmentDataContainer,
) -> Unit raise {
  write_segment_data_file_view(path, segment_data)
}

///|
/// View form of the same `writeSegmentData` template as `write_segment_data_file`.
pub fn write_segment_data_file_view(
  path : String,
  segment_data : SegmentDataView,
) -> Unit raise {
  write_extractor_archive(path, writer => {
    write_segment_data(writer, "/common/segment_data", segment_data)
  })
}

///|
pub fn read_segment_data_file(path : String) -> SegmentDataContainer raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = read_segment_data(reader, "/common/segment_data") catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn read_segment_data_file_into(
  path : String,
  view : SegmentDataView,
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  read_segment_data_into(reader, "/common/segment_data", view) catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
}

///|
/// Container form of `writeNames`, shared with `write_names_view`.
pub fn write_names(path : String, table : StringTable) -> Unit raise {
  write_names_view(path, table)
}

///|
/// View form of the same `writeNames` template as `write_names`.
pub fn write_names_view(path : String, table : StringTableView) -> Unit raise {
  write_extractor_archive(path, writer => {
    write_string_table(writer, "/common/names", table)
  })
}

///|
pub fn read_names(path : String) -> StringTable raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = read_string_table(reader, "/common/names") catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn read_names_into(path : String, view : StringTableView) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  read_string_table_into(reader, "/common/names", view) catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
}

///|
pub fn write_profile_properties_file(
  path : String,
  properties : ProfileProperties,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  write_profile_properties(writer, "/common/properties", properties) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_profile_properties_file(path : String) -> ProfileProperties raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let value = read_profile_properties(reader, "/common/properties") catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  value
}

///|
fn[T : @io.Bytewise] read_file_array(
  path : String,
  name : String,
) -> Array[T] raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let values : Array[T] = []
    @io.read_tar_array(reader, name, values)
    values
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
fn[T : @io.Bytewise] write_file_array(
  path : String,
  name : String,
  values : ArrayView[T],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @io.write_tar_array(writer, name, values.to_owned()) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn[T : @io.Bytewise] read_compressed_node_based_graph(
  path : String,
) -> Array[T] raise {
  read_file_array(path, "/extractor/cnbg")
}

///|
pub fn[T : @io.Bytewise] write_compressed_node_based_graph(
  path : String,
  edges : ArrayView[T],
) -> Unit raise {
  write_file_array(path, "/extractor/cnbg", edges)
}

///|
pub fn[T : @io.Bytewise] read_nbg_mapping(path : String) -> Array[T] raise {
  read_file_array(path, "/common/cnbg_to_ebg")
}

///|
pub fn[T : @io.Bytewise] write_nbg_mapping(
  path : String,
  mapping : ArrayView[T],
) -> Unit raise {
  write_file_array(path, "/common/cnbg_to_ebg", mapping)
}

///|
pub fn read_datasources_file(path : String) -> Datasources raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let value = read_datasources(reader, "/common/data_sources_names") catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  value
}

///|
pub fn write_datasources_file(
  path : String,
  sources : Datasources,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  write_datasources(writer, "/common/data_sources_names", sources) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_timestamp(path : String) -> String raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let value = @io.read_tar_string(reader, "/common/timestamp") catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  value
}

///|
pub fn write_timestamp(path : String, timestamp : String) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  @io.write_tar_string(writer, "/common/timestamp", timestamp) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_edge_based_node_weights(
  path : String,
) -> Array[@base.EdgeWeight] raise {
  let values : Array[Int32] = read_file_array(
    path, "/extractor/edge_based_node_weights",
  )
  values.map(value => @base.to_alias(value))
}

///|
pub fn read_edge_based_node_distances(
  path : String,
) -> Array[@base.EdgeDistance] raise {
  let values : Array[Float] = read_file_array(
    path, "/extractor/edge_based_node_distances",
  )
  values.map(value => @base.to_alias(value))
}

///|
pub fn read_edge_based_node_weights_durations(
  path : String,
) -> (Array[@base.EdgeWeight], Array[@base.EdgeDuration]) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let weights : Array[Int32] = []
    let durations : Array[Int32] = []
    @io.read_tar_array(reader, "/extractor/edge_based_node_weights", weights)
    @io.read_tar_array(
      reader, "/extractor/edge_based_node_durations", durations,
    )
    (
      weights.map(value => @base.to_alias(value)),
      durations.map(value => @base.to_alias(value)),
    )
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn write_edge_based_node_weights_durations(
  path : String,
  weights : ArrayView[@base.EdgeWeight],
  durations : ArrayView[@base.EdgeDuration],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    @io.write_tar_array(
      writer,
      "/extractor/edge_based_node_weights",
      weights.map(value => value.value()),
    )
    @io.write_tar_array(
      writer,
      "/extractor/edge_based_node_durations",
      durations.map(value => value.value()),
    )
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn write_edge_based_node_weights_durations_distances(
  path : String,
  weights : ArrayView[Int32],
  durations : ArrayView[Int32],
  distances : ArrayView[Float],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    @io.write_tar_array(
      writer,
      "/extractor/edge_based_node_weights",
      weights.to_owned(),
    )
    @io.write_tar_array(
      writer,
      "/extractor/edge_based_node_durations",
      durations.to_owned(),
    )
    @io.write_tar_array(
      writer,
      "/extractor/edge_based_node_distances",
      distances.to_owned(),
    )
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
struct RamIndexArchiveNode(@ds.TreeNode)

///|
impl @io.Bytewise for RamIndexArchiveNode with fn byte_width() {
  16
}

///|
impl @io.Bytewise for RamIndexArchiveNode with fn to_bytes(node) {
  node.0.to_bytes()
}

///|
impl @io.Bytewise for RamIndexArchiveNode with fn encode(
  node,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 16)
  let bounds = node.0.minimum_bounding_rectangle
  target.write_int_le(bounds.min_lon.0)
  target.write_int_le(bounds.max_lon.0)
  target.write_int_le(bounds.min_lat.0)
  target.write_int_le(bounds.max_lat.0)
}

///|
impl @io.Bytewise for RamIndexArchiveNode with fn from_bytes(bytes) {
  RamIndexArchiveNode(@ds.TreeNode::from_bytes(bytes))
}

///|
/// Loads the RAM index and returns it with the supplied tree's leaf data.
pub fn[Data] read_ram_index(
  path : String,
  rtree : @ds.StaticRTree[Data],
  name~ : String = "/common/rtree",
) -> @ds.StaticRTree[Data] raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = @io.read_static_rtree(reader, name, rtree) catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
/// View form of the same `readRamIndex` template as `read_ram_index`.
pub fn read_ram_index_into(
  path : String,
  search_tree : @base.VectorView[@ds.TreeNode],
  level_starts : @base.VectorView[UInt64],
  name~ : String = "/common/rtree",
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let (nodes, levels) : (Array[RamIndexArchiveNode], Array[UInt64]) = try {
    let tree_name = name + "/search_tree"
    let levels_name = name + "/search_tree_level_starts"
    let node_count = reader.read_element_count64(tree_name)
    let level_count = reader.read_element_count64(levels_name)
    if node_count > search_tree.size().to_uint64() ||
      level_count > level_starts.size().to_uint64() {
      raise @base.exception("extractor archive destination view is too small")
    }
    (
      reader.read_into(tree_name, count=node_count.to_int()),
      reader.read_into(levels_name, count=level_count.to_int()),
    )
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  for index, node in nodes {
    search_tree[index] = node.0
  }
  for index, level in levels {
    level_starts[index] = level
  }
  search_tree.reset_length(nodes.length())
  level_starts.reset_length(levels.length())
}

///|
/// Container form of `writeRamIndex`, shared with `write_ram_index_view`.
pub fn[Data] write_ram_index(
  path : String,
  rtree : @ds.StaticRTree[Data],
  name~ : String = "/common/rtree",
) -> Unit raise {
  write_ram_index_view(path, rtree, name~)
}

///|
/// View form of the same `writeRamIndex` template as `write_ram_index`.
pub fn[Data] write_ram_index_view(
  path : String,
  rtree : @ds.StaticRTree[Data],
  name~ : String = "/common/rtree",
) -> Unit raise {
  write_extractor_archive(path, writer => {
    @io.write_static_rtree(writer, name, rtree)
  })
}

///|
pub fn[T : @io.Bytewise] read_turn_penalties_index(
  path : String,
) -> Array[T] raise {
  read_file_array(path, "/extractor/turn_index")
}

///|
pub fn[T : @io.Bytewise] write_turn_penalties_index(
  path : String,
  index : ArrayView[T],
) -> Unit raise {
  write_file_array(path, "/extractor/turn_index", index)
}

///|
pub fn read_conditional_restrictions(
  path : String,
) -> Array[ConditionalTurnPenalty] raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let values = read_conditional_turn_penalties(
    reader, "/common/conditional_restrictions",
  ) catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  values
}

///|
pub fn write_conditional_restrictions(
  path : String,
  restrictions : ArrayView[ConditionalTurnPenalty],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  write_conditional_turn_penalties(
    writer, "/common/conditional_restrictions", restrictions,
  ) catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_edge_based_graph(
  path : String,
) -> (UInt32, Array[EdgeBasedEdge], UInt32) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let node_count : UInt32 = reader.read_one(
      "/common/number_of_edge_based_nodes",
    )
    let name = "/common/edge_based_edge_list"
    let count = reader.read_element_count64(name)
    guard count <= 2147483647UL else {
      raise @base.exception("vector exceeds array capacity")
    }
    let edges : Array[EdgeBasedEdge] = reader.read_into(
      name,
      count=count.to_int(),
    )
    let checksum : UInt32 = reader.read_one("/common/connectivity_checksum")
    (node_count, edges, checksum)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn write_edge_based_graph(
  path : String,
  number_of_edge_based_nodes : UInt32,
  edge_based_edge_list : ArrayView[EdgeBasedEdge],
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    writer.write_element_count64("/common/number_of_edge_based_nodes", 1UL)
    writer.write_one(
      "/common/number_of_edge_based_nodes", number_of_edge_based_nodes,
    )
    let name = "/common/edge_based_edge_list"
    let count = edge_based_edge_list.length()
    writer.write_element_count64(name, count.to_uint64())
    // Bound the temporary payload and retain streaming for large entries.
    if count <= 32 * 1024 * 1024 / 24 {
      let bytes = FixedArray::make(count * 24, b'\x00')
      for i, edge in edge_based_edge_list {
        let data = edge.data
        let offset = i * 24
        // Each record owns six words within the checked payload.
        bytes.unsafe_write_uint32_le(offset, edge.source)
        bytes.unsafe_write_uint32_le(offset + 4, edge.target)
        bytes.unsafe_write_uint32_le(offset + 8, data.turn_id)
        bytes.unsafe_write_uint32_le(
          offset + 12,
          data.weight.value().reinterpret_as_uint(),
        )
        bytes.unsafe_write_uint32_le(
          offset + 16,
          data.distance.value().reinterpret_as_uint(),
        )
        bytes.unsafe_write_uint32_le(offset + 20, packed_edge_duration(data))
      }
      writer.write_bytes_entry(name, Bytes::from_array(bytes))
    } else {
      writer.write_from(name, edge_based_edge_list)
    }
    writer.write_element_count64("/common/connectivity_checksum", 1UL)
    writer.write_one("/common/connectivity_checksum", connectivity_checksum)
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_node_data(path : String) -> EdgeBasedNodeDataContainer raise {
  let result = EdgeBasedNodeDataContainer::new()
  read_node_data_archive(path, result)
  result
}

///|
/// View form of the same `readNodeData` template as `read_node_data`.
pub fn read_node_data_into(
  path : String,
  node_data : EdgeBasedNodeDataView,
) -> Unit raise {
  read_node_data_archive(path, node_data)
}

///|
/// External container form of the same `readNodeData` template as `read_node_data`.
pub fn read_node_data_external(
  path : String,
) -> EdgeBasedNodeDataExternalContainer raise {
  let result = EdgeBasedNodeDataExternalContainer::new()
  read_node_data_archive(path, result)
  result
}

///|
fn[T : EdgeBasedNodeDataArchive] read_node_data_archive(
  path : String,
  node_data : T,
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  read_edge_based_node_data_into(reader, "/common/ebg_node_data", node_data) catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
}

///|
/// Container form of `writeNodeData`, shared with the view and external container forms.
pub fn write_node_data(
  path : String,
  node_data : EdgeBasedNodeDataContainer,
) -> Unit raise {
  write_node_data_archive(path, node_data)
}

///|
/// View form of the same `writeNodeData` template as `write_node_data`.
pub fn write_node_data_view(
  path : String,
  node_data : EdgeBasedNodeDataView,
) -> Unit raise {
  write_node_data_archive(path, node_data)
}

///|
/// External container form of the same `writeNodeData` template as `write_node_data`.
pub fn write_node_data_external(
  path : String,
  node_data : EdgeBasedNodeDataExternalContainer,
) -> Unit raise {
  write_node_data_archive(path, node_data)
}

///|
fn[T : EdgeBasedNodeDataArchive] write_node_data_archive(
  path : String,
  node_data : T,
) -> Unit raise {
  write_extractor_archive(path, writer => {
    write_edge_based_node_data(writer, "/common/ebg_node_data", node_data)
  })
}

///|
pub fn read_turn_lane_descriptions(
  path : String,
) -> (Array[UInt32], Array[Mask]) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let offsets : Array[UInt32] = []
    let masks : Array[Mask] = []
    @io.read_tar_array(reader, "/common/turn_lanes/offsets", offsets)
    @io.read_tar_array(reader, "/common/turn_lanes/masks", masks)
    (offsets, masks)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn write_turn_lane_descriptions(
  path : String,
  offsets : ArrayView[UInt32],
  masks : ArrayView[Mask],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    @io.write_tar_array(
      writer,
      "/common/turn_lanes/offsets",
      offsets.to_owned(),
    )
    @io.write_tar_array(writer, "/common/turn_lanes/masks", masks.to_owned())
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}

///|
pub fn read_turn_lane_data(path : String) -> Array[LaneTupleIdPair] raise {
  read_file_array(path, "/common/turn_lanes/data")
}

///|
pub fn write_turn_lane_data(
  path : String,
  turn_lane_data : ArrayView[LaneTupleIdPair],
) -> Unit raise {
  write_file_array(path, "/common/turn_lanes/data", turn_lane_data)
}

///|
pub fn read_turn_weight_penalty(
  path : String,
) -> Array[@base.TurnPenalty] raise {
  let values : Array[Int16] = read_file_array(
    path, "/common/turn_penalty/weight",
  )
  values.map(value => @base.to_alias(value))
}

///|
pub fn write_turn_weight_penalty(
  path : String,
  penalty : ArrayView[@base.TurnPenalty],
) -> Unit raise {
  write_file_array(
    path,
    "/common/turn_penalty/weight",
    penalty.map(value => value.value()),
  )
}

///|
pub fn read_turn_duration_penalty(
  path : String,
) -> Array[@base.TurnPenalty] raise {
  let values : Array[Int16] = read_file_array(
    path, "/common/turn_penalty/duration",
  )
  values.map(value => @base.to_alias(value))
}

///|
pub fn write_turn_duration_penalty(
  path : String,
  penalty : ArrayView[@base.TurnPenalty],
) -> Unit raise {
  write_file_array(
    path,
    "/common/turn_penalty/duration",
    penalty.map(value => value.value()),
  )
}

///|
pub fn read_maneuver_overrides(
  path : String,
) -> (Array[StorageManeuverOverride], Array[@base.NodeID]) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let result = try {
    let overrides : Array[StorageManeuverOverride] = []
    let node_sequences : Array[@base.NodeID] = []
    @io.read_tar_array(
      reader, "/common/maneuver_overrides/overrides", overrides,
    )
    @io.read_tar_array(
      reader, "/common/maneuver_overrides/node_sequences", node_sequences,
    )
    (overrides, node_sequences)
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  result
}

///|
pub fn write_maneuver_overrides(
  path : String,
  maneuver_overrides : ArrayView[StorageManeuverOverride],
  node_sequences : ArrayView[@base.NodeID],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    @io.write_tar_array(
      writer,
      "/common/maneuver_overrides/overrides",
      maneuver_overrides.to_owned(),
    )
    @io.write_tar_array(
      writer,
      "/common/maneuver_overrides/node_sequences",
      node_sequences.to_owned(),
    )
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}
