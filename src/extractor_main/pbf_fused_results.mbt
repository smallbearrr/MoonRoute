// MoonRoute infrastructure, no OSRM source.

///|
priv struct FusedBlockResults {
  callbacks : @profile_api.ScriptingResults
  obstacles : Array[(Int64, @osm_ext.Obstacle)]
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
fn decode_fused_block_results(bytes : Bytes) -> FusedBlockResults raise {
  let callbacks = @profile_api.ScriptingResults::new()
  let empty_tags = @osmium.TagList::new()
  let empty_node = @profile_api.ExtractionNode::new()
  let start = 4
  guard bytes.length() >= start else {
    raise @base.exception("missing fused node count")
  }
  let node_count = bytes.unsafe_read_uint32_le(0).reinterpret_as_int()
  let node_width = 16
  guard node_count >= 0 && node_count <= (bytes.length() - start) / node_width else {
    raise @base.exception("invalid fused node count")
  }
  callbacks.resulting_nodes = Array::makei(node_count, index => {
    let offset = start + index * node_width
    let id = bytes.unsafe_read_uint64_le(offset).reinterpret_as_int64()
    let x = bytes.unsafe_read_uint32_le(offset + 8).reinterpret_as_int()
    let y = bytes.unsafe_read_uint32_le(offset + 12).reinterpret_as_int()
    let node : @osmium.Node = {
      id,
      version: 0U,
      visible: true,
      timestamp: 0L,
      uid: 0,
      changeset: 0L,
      user: "",
      tags: empty_tags,
      location: { x, y, },
    }
    (node, empty_node)
  })
  let reader = @io.BufferReader::new(
    bytes[start + node_count * node_width:].to_owned(),
  )
  let way_count : Int32 = reader.read_into()
  guard way_count >= 0 else { raise @base.exception("invalid way count") }
  for _ in 0..<way_count {
    let id : Int64 = reader.read_into()
    let node_count : Int32 = reader.read_into()
    guard node_count >= 0 else {
      raise @base.exception("invalid way node count")
    }
    let nodes = []
    for _ in 0..<node_count {
      let ref : Int64 = reader.read_into()
      nodes.push(@osmium.NodeRef::new(ref~))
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
  }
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
  guard reader.get_position() ==
    bytes.length() - start - node_count * node_width else {
    raise @base.exception("unexpected fused block result size")
  }
  callbacks.osmium_buffer = Some(relations)
  { callbacks, obstacles, }
}
