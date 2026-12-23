// MoonRoute infrastructure, no OSRM source.

///|
priv struct FusedBlockResults {
  nodes : FusedNodeRecords?
  callbacks : @profile_api.ScriptingResults
  obstacles : Array[(Int64, @osm_ext.Obstacle)]
  way_wrappers : Int32
  way_refs : Int32
  way_tail_copy_us : Double
  way_wrapper_us : Double
  way_ref_rebuild_us : Double
  way_rebuild_us : Double
}

///|
const FUSED_NODE_START : Int32 = 4

///|
const FUSED_NODE_WIDTH : Int32 = 16

///|
priv struct FusedNodeRecords {
  bytes : Bytes
  count : Int32
}

///|
fn FusedNodeRecords::location_at(
  self : Self,
  offset : Int32,
) -> @osmium.Location {
  {
    x: self.bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int(),
    y: self.bytes.unsafe_read_uint32_le(offset + 12).reinterpret_as_int(),
  }
}

///|
fn ExtractorCallbacks::replay_fused_nodes(
  self : Self,
  nodes : FusedNodeRecords,
) -> Unit {
  let output = self.external_memory.all_nodes_list
  for index in 0..<nodes.count {
    let offset = FUSED_NODE_START + index * FUSED_NODE_WIDTH
    let location = nodes.location_at(offset)
    let id = @base.to_alias(nodes.bytes.unsafe_read_uint64_le(offset))
    // Coordinates were validated during decode. Keep conversion identical to
    // process_node while avoiding construction of an intermediate Node.
    let lon = @geo.to_fixed_longitude(
      @geo.FloatLongitude(location.lon_without_check()),
    )
    let lat = @geo.to_fixed_latitude(
      @geo.FloatLatitude(location.lat_without_check()),
    )
    output.push(@model.QueryNode::new(lon, lat, id))
    self.query_nodes_submitted += 1
    self.node_wrappers_skipped += 1
  }
}

///|
fn encode_fused_block_results(
  buffer : @osmium.Buffer,
  ways : Array[@profile_api.ExtractionWay],
  obstacles : Array[(Int64, @osm_ext.Obstacle)],
  capacity : Int32,
) -> Bytes? {
  let writer = @buffer.Buffer()
  let nodes = buffer.nodes()
  if !writer.write_fused_int(nodes.length(), capacity) {
    return None
  }
  for node in nodes {
    if !writer.write_fused_int64(node.id, capacity) ||
      !writer.write_fused_int(node.location.x, capacity) ||
      !writer.write_fused_int(node.location.y, capacity) {
      return None
    }
  }
  let input_ways = buffer.ways()
  if input_ways.length() != ways.length() {
    return None
  }
  if !writer.write_fused_int(input_ways.length(), capacity) {
    return None
  }
  for index, way in input_ways {
    if !writer.write_fused_int64(way.id, capacity) ||
      !writer.write_fused_int(way.nodes.length(), capacity) {
      return None
    }
    for node in way.nodes {
      if !writer.write_fused_int64(node.ref, capacity) {
        return None
      }
    }
    if !writer.write_fused_way_result(ways[index], capacity) {
      return None
    }
  }
  let relations = buffer.relations()
  if !writer.write_fused_int(relations.length(), capacity) {
    return None
  }
  for relation in relations {
    if !writer.write_fused_int64(relation.id, capacity) ||
      !writer.write_fused_int(relation.tags.size(), capacity) {
      return None
    }
    for tag in relation.tags.iter() {
      if !writer.write_fused_string(tag.key, capacity) ||
        !writer.write_fused_string(tag.value, capacity) {
        return None
      }
    }
    if !writer.write_fused_int(relation.members.length(), capacity) {
      return None
    }
    for member in relation.members {
      if !writer.write_fused_int64(member.ref, capacity) ||
        !writer.write_fused_byte(
          match member.member_type {
            Node => 0
            Way => 1
            Relation => 2
            _ => 3
          },
          capacity,
        ) ||
        !writer.write_fused_string(member.role, capacity) {
        return None
      }
    }
  }
  if !writer.write_fused_int(obstacles.length(), capacity) {
    return None
  }
  for (id, obstacle) in obstacles {
    let kind = match obstacle.kind {
      Combined(bits) => 0x10000 | bits.to_int()
      _ =>
        match @osm_ext.Type::or(obstacle.kind, None) {
          Combined(bits) => bits.to_int()
          _ => 0
        }
    }
    if !writer.write_fused_int64(id, capacity) ||
      !writer.write_fused_int(kind, capacity) ||
      !writer.write_fused_byte(
        match obstacle.direction {
          None => 0
          Forward => 1
          Backward => 2
          Both => 3
        },
        capacity,
      ) ||
      capacity - writer.length() < 8 {
      return None
    }
    writer.write_float_le(obstacle.duration)
    writer.write_float_le(obstacle.weight)
  }
  if writer.length() > capacity {
    return None
  }
  Some(writer.to_bytes())
}

///|
fn @buffer.Buffer::write_fused_int(
  self : Self,
  value : Int32,
  capacity : Int32,
) -> Bool {
  if capacity - self.length() < 4 {
    return false
  }
  self.write_int_le(value)
  true
}

///|
fn @buffer.Buffer::write_fused_int64(
  self : Self,
  value : Int64,
  capacity : Int32,
) -> Bool {
  if capacity - self.length() < 8 {
    return false
  }
  self.write_int64_le(value)
  true
}

///|
fn @buffer.Buffer::write_fused_byte(
  self : Self,
  value : Byte,
  capacity : Int32,
) -> Bool {
  if capacity - self.length() < 1 {
    return false
  }
  self.write_byte(value)
  true
}

///|
fn @buffer.Buffer::write_fused_string(
  self : Self,
  value : String,
  capacity : Int32,
) -> Bool {
  let remaining = capacity - self.length()
  if remaining < 4 || value.length() > remaining - 4 {
    return false
  }
  let budget = remaining - 4
  // Every UTF-16 unit contributes at most three UTF-8 bytes. Only
  // measure the exact length when that upper bound cannot fit.
  if value.length() > budget / 3 {
    let mut available = budget
    for ch in value.iter() {
      let code = ch.to_int()
      let width = if code < 0x80 {
        1
      } else if code < 0x800 {
        2
      } else if code < 0x10000 {
        3
      } else {
        4
      }
      if width > available {
        return false
      }
      available -= width
    }
  }
  let bytes = @utf8.encode(value)
  self.write_int_le(bytes.length())
  self.write_bytesview(bytes[:])
  true
}

///|
fn @buffer.Buffer::write_fused_classes(
  self : Self,
  classes : Map[String, Bool],
  capacity : Int32,
) -> Bool {
  if capacity - self.length() < 4 {
    return false
  }
  self.write_int_le(classes.length())
  for name, enabled in classes {
    if !self.write_fused_string(name, capacity) || capacity - self.length() < 1 {
      return false
    }
    self.write_byte(if enabled { 1 } else { 0 })
  }
  true
}

///|
fn @buffer.Buffer::write_fused_way_result(
  self : Self,
  way : @profile_api.ExtractionWay,
  capacity : Int32,
) -> Bool {
  if capacity - self.length() < 48 {
    return false
  }
  self.write_double_le(way.forward_speed)
  self.write_double_le(way.backward_speed)
  self.write_double_le(way.forward_rate)
  self.write_double_le(way.backward_rate)
  self.write_double_le(way.duration)
  self.write_double_le(way.weight)
  if self.length() > capacity ||
    !self.write_fused_string(way.name, capacity) ||
    !self.write_fused_string(way.forward_ref, capacity) ||
    !self.write_fused_string(way.backward_ref, capacity) ||
    !self.write_fused_string(way.pronunciation, capacity) ||
    !self.write_fused_string(way.destinations, capacity) ||
    !self.write_fused_string(way.exits, capacity) ||
    !self.write_fused_string(way.turn_lanes_forward, capacity) ||
    !self.write_fused_string(way.turn_lanes_backward, capacity) ||
    !self.write_fused_classes(way.forward_classes, capacity) ||
    !self.write_fused_classes(way.backward_classes, capacity) ||
    capacity - self.length() < 8 {
    return false
  }
  self.write_byte(way.forward_travel_mode)
  self.write_byte(way.backward_travel_mode)
  self.write_byte(way.highway_turn_classification)
  self.write_byte(way.access_turn_classification)
  let road = way.road_classification
  self.write_byte(road.get_class())
  self.write_byte(road.get_number_of_lanes())
  let flags : ArrayView[Bool] = [
    road.is_motorway_class() || road.is_ramp_class(),
    road.is_link_class(),
    road.is_low_priority_road_class(),
    way.roundabout,
    way.circular,
    way.is_startpoint,
    way.forward_restricted,
    way.backward_restricted,
    way.is_left_hand_driving,
  ]
  let mut packed = 0
  for index, flag in flags {
    if flag {
      packed = packed | (1 << index)
    }
  }
  self.write_uint16_le(packed.to_uint16())
  true
}

///|
fn decode_fused_block_results(
  bytes : Bytes,
  direct_nodes~ : Bool = false,
  measure_way_timing~ : Bool = false,
) -> FusedBlockResults raise {
  let callbacks = @profile_api.ScriptingResults::new()
  let empty_tags = @osmium.TagList::new()
  guard bytes.length() >= FUSED_NODE_START else {
    raise @base.exception("missing fused node count")
  }
  let node_count = bytes.unsafe_read_uint32_le(0).reinterpret_as_int()
  guard node_count >= 0 &&
    node_count <= (bytes.length() - FUSED_NODE_START) / FUSED_NODE_WIDTH else {
    raise @base.exception("invalid fused node count")
  }
  let records = { bytes, count: node_count, }
  let nodes = if direct_nodes {
    // Validate every compact node before any decoded payload is exposed.
    for index in 0..<node_count {
      guard records
        .location_at(FUSED_NODE_START + index * FUSED_NODE_WIDTH)
        .valid() else {
        raise @base.exception("invalid fused node location")
      }
    }
    Some(records)
  } else {
    let empty_node = @profile_api.ExtractionNode::new()
    callbacks.resulting_nodes = Array::makei(node_count, index => {
      let offset = FUSED_NODE_START + index * FUSED_NODE_WIDTH
      let id = bytes.unsafe_read_uint64_le(offset).reinterpret_as_int64()
      let node : @osmium.Node = {
        id,
        version: 0U,
        visible: true,
        timestamp: 0L,
        uid: 0,
        changeset: 0L,
        user: "",
        tags: empty_tags,
        location: records.location_at(offset),
      }
      (node, empty_node)
    })
    None
  }
  let tail = FUSED_NODE_START + node_count * FUSED_NODE_WIDTH
  let tail_copy_start = if measure_way_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let tail_bytes = bytes[tail:].to_owned()
  let way_tail_copy_us = if tail_copy_start is Some(start) {
    @bench.monotonic_clock_end(start)
  } else {
    0.0
  }
  let reader = @io.BufferReader::new(tail_bytes)
  let way_count : Int32 = reader.read_into()
  guard way_count >= 0 else { raise @base.exception("invalid way count") }
  let mut way_refs = 0
  let mut way_wrapper_us = 0.0
  let mut way_ref_rebuild_us = 0.0
  for _ in 0..<way_count {
    let wrapper_start = if measure_way_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    let id : Int64 = reader.read_into()
    let node_count : Int32 = reader.read_into()
    guard node_count >= 0 else {
      raise @base.exception("invalid way node count")
    }
    let nodes = []
    let refs_start = if measure_way_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    for _ in 0..<node_count {
      let ref : Int64 = reader.read_into()
      nodes.push(@osmium.NodeRef::new(ref~))
      way_refs += 1
    }
    if refs_start is Some(start) {
      way_ref_rebuild_us += @bench.monotonic_clock_end(start)
    }
    let way : @osmium.Way = {
      id,
      version: 0U,
      visible: true,
      timestamp: 0L,
      uid: 0,
      changeset: 0L,
      user: "",
      tags: empty_tags,
      nodes,
    }
    callbacks.resulting_ways.push((way, reader.read_way_result()))
    if wrapper_start is Some(start) {
      way_wrapper_us += @bench.monotonic_clock_end(start)
    }
  }
  let way_rebuild_us = way_wrapper_us
  let relation_count : Int32 = reader.read_into()
  guard relation_count >= 0 else {
    raise @base.exception("invalid relation count")
  }
  let relations = @osmium.Buffer::new()
  for _ in 0..<relation_count {
    let id : Int64 = reader.read_into()
    let tag_count : Int32 = reader.read_into()
    guard tag_count >= 0 else {
      raise @base.exception("invalid relation tag count")
    }
    let tags = []
    for _ in 0..<tag_count {
      tags.push((reader.read_way_string(), reader.read_way_string()))
    }
    let member_count : Int32 = reader.read_into()
    guard member_count >= 0 else {
      raise @base.exception("invalid relation member count")
    }
    let members = []
    for _ in 0..<member_count {
      let ref : Int64 = reader.read_into()
      let kind : Byte = reader.read_into()
      let member_type = match kind {
        0 => @osmium.ItemType::Node
        1 => @osmium.ItemType::Way
        2 => @osmium.ItemType::Relation
        _ => raise @base.exception("invalid fused relation member type")
      }
      let role = reader.read_way_string()
      members.push(@osmium.RelationMember::new(ref~, member_type~, role~))
    }
    ignore(relations.add_relation(id~, members~, tags~))
  }
  let obstacle_count : Int32 = reader.read_into()
  guard obstacle_count >= 0 else {
    raise @base.exception("invalid obstacle count")
  }
  let obstacles = []
  for _ in 0..<obstacle_count {
    let id : Int64 = reader.read_into()
    let kind_code : Int32 = reader.read_into()
    let direction_code : Byte = reader.read_into()
    let kind = match kind_code {
      0x01C0 => @osm_ext.Type::Turning
      0x01C1 => @osm_ext.Type::Incompressible
      0xFFFF => @osm_ext.Type::All
      _ => {
        let mut kind = @osm_ext.Type::Combined(kind_code.to_uint16())
        if kind_code < 0x10000 {
          for (_, candidate) in @osm_ext.enum_type_initializer_list {
            if candidate.or(None) == kind {
              kind = candidate
              break
            }
          }
        }
        kind
      }
    }
    let direction : @osm_ext.Direction = match direction_code {
      0 => None
      1 => Forward
      2 => Backward
      3 => Both
      _ => raise @base.exception("invalid fused obstacle direction")
    }
    let duration : Float = reader.read_into()
    let weight : Float = reader.read_into()
    obstacles.push(
      (id, @osm_ext.Obstacle::new(kind, direction~, duration~, weight~)),
    )
  }
  guard reader.get_position() == bytes.length() - tail else {
    raise @base.exception("unexpected fused block result size")
  }
  callbacks.osmium_buffer = Some(relations)
  {
    nodes,
    callbacks,
    obstacles,
    way_wrappers: way_count,
    way_refs,
    way_tail_copy_us,
    way_wrapper_us,
    way_ref_rebuild_us,
    way_rebuild_us,
  }
}
