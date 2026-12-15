// MoonRoute infrastructure, no OSRM source.

///|
fn[Data] load_facade_rtree(
  index : @io.SharedDataIndex,
  name : String,
  coordinates : @ds.CoordinateList,
  record_width~ : Int32,
  endpoints_offset~ : Int32,
  decode~ : (Bytes, Int32) -> Data,
  mask_directions~ : (Data, Bool, Bool) -> Data,
) -> @ds.RTreeSearch[Data] raise {
  let node_bytes = read_query_block(index, name + "/search_tree", 16UL)
  let nodes = Array(capacity=node_bytes.length() / 16)
  for offset = 0; offset < node_bytes.length(); offset = offset + 16 {
    nodes.push(@ds.TreeNode::from_bytes(node_bytes[offset:offset + 16]))
  }
  let level_starts : @base.VectorView[UInt64] = @storage.make_vector_view(
    index,
    name + "/search_tree_level_starts",
  )
  let path_bytes = read_query_block(index, name + "/file_index_path", 1UL)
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
  @ds.RTreeSearch::from_packed_file(
    nodes[:],
    level_starts.data(),
    path,
    coordinates,
    record_width~,
    endpoints_offset~,
    decode~,
    mask_directions~,
  )
}

///|
fn decode_search_segment(
  bytes : Bytes,
  offset : Int32,
) -> @model.EdgeBasedNodeSegment {
  let forward = bytes.unsafe_read_uint32_le(offset)
  let reverse = bytes.unsafe_read_uint32_le(offset + 4)
  let position = bytes.unsafe_read_uint32_le(offset + 16)
  {
    forward_segment_id: @base.SegmentID::new(
      forward & 0x7fffffffU,
      forward >> 31 == 1U,
    ),
    reverse_segment_id: @base.SegmentID::new(
      reverse & 0x7fffffffU,
      reverse >> 31 == 1U,
    ),
    u: bytes.unsafe_read_uint32_le(offset + 8),
    v: bytes.unsafe_read_uint32_le(offset + 12),
    fwd_segment_position: (position & 0x7fffU).to_uint16(),
    is_startpoint: (position & 0x8000U) != 0U,
  }
}

///|
fn mask_search_segment_directions(
  segment : @model.EdgeBasedNodeSegment,
  forward : Bool,
  reverse : Bool,
) -> @model.EdgeBasedNodeSegment {
  {
    ..segment,
    forward_segment_id: @base.SegmentID::new(
      segment.forward_segment_id.id,
      segment.forward_segment_id.enabled && forward,
    ),
    reverse_segment_id: @base.SegmentID::new(
      segment.reverse_segment_id.id,
      segment.reverse_segment_id.enabled && reverse,
    ),
  }
}

///|
fn decode_area_segment(
  bytes : Bytes,
  offset : Int32,
) -> @model.AreaPolygonSegment {
  {
    u: bytes.unsafe_read_uint32_le(offset),
    v: bytes.unsafe_read_uint32_le(offset + 4),
    vertices_offset: bytes.unsafe_read_uint32_le(offset + 8),
    num_vertices: bytes.unsafe_read_uint32_le(offset + 12),
    rings_offset: bytes.unsafe_read_uint32_le(offset + 16),
    num_rings: bytes.unsafe_read_uint32_le(offset + 20),
    walking_speed: bytes
    .unsafe_read_uint64_le(offset + 24)
    .reinterpret_as_double(),
  }
}
