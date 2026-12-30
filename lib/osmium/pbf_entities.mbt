// MoonRoute infrastructure, no OSRM source.

///|
priv struct Metadata {
  mut version : UInt32
  mut visible : Bool
  mut timestamp : Int64
  mut uid : Int32
  mut changeset : Int64
  mut user : String
}

///|
fn Metadata::new() -> Metadata {
  {
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
  }
}

///|
priv struct PrimitiveBlock {
  strings : Array[String]
  groups : Array[BytesView]
  mut granularity : Int64
  mut date_granularity : Int64
  mut lat_offset : Int64
  mut lon_offset : Int64
}

///|
fn PrimitiveBlock::string(
  self : PrimitiveBlock,
  index : UInt64,
) -> String raise OsmError {
  if index >= self.strings.length().to_uint64() {
    raise OsmError("string table index \{index} out of bounds")
  }
  self.strings[index.to_int()]
}

///|
fn PrimitiveBlock::location(
  self : PrimitiveBlock,
  lon : Int64,
  lat : Int64,
) -> Location raise OsmError {
  {
    x: narrow_coordinate(
      checked_add(self.lon_offset, scale(lon, self.granularity)) / 100L,
    ),
    y: narrow_coordinate(
      checked_add(self.lat_offset, scale(lat, self.granularity)) / 100L,
    ),
  }
}

///|
fn positive_pbf_int(value : UInt64) -> Int64 raise OsmError {
  if value == 0UL || value > 2147483647UL {
    raise OsmError("invalid PrimitiveBlock granularity")
  }
  value.reinterpret_as_int64()
}

///|
fn parse_primitive_block(
  bytes : BytesView,
  entities : EntityBits,
  read_meta : Bool,
  stats~ : PbfPhaseStats? = None,
  timed~ : Bool = false,
) -> Buffer raise OsmError {
  let proto = Proto::new(bytes)
  let block : PrimitiveBlock = {
    strings: [],
    groups: [],
    granularity: 100L,
    date_granularity: 1000L,
    lat_offset: 0L,
    lon_offset: 0L,
  }
  let mut has_table = false
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 => {
        has_table = true
        let table = Proto::new(proto.message(wire))
        while table.has_next() {
          let (field, wire) = table.field()
          if field == 1 {
            block.strings.push(pbf_string(table.message(wire)))
          } else {
            table.skip(field, wire)
          }
        }
      }
      2 => block.groups.push(proto.message(wire))
      17 => block.granularity = positive_pbf_int(proto.number(wire))
      18 => block.date_granularity = positive_pbf_int(proto.number(wire))
      19 => block.lat_offset = proto.number(wire).reinterpret_as_int64()
      20 => block.lon_offset = proto.number(wire).reinterpret_as_int64()
      _ => proto.skip(field, wire)
    }
  }
  if !has_table || block.strings.get(0) != Some("") {
    raise OsmError("missing empty first entry in string table")
  }
  if stats is Some(stats) && timed {
    return parse_primitive_block_diagnostic(
      block, entities, read_meta, stats, timed,
    )
  }
  let buffer = Buffer::new()
  for group in block.groups {
    let proto = Proto::new(group)
    while proto.has_next() {
      let (field, wire) = proto.field()
      match field {
        1 if entities.contains(Node) => {
          let payload = proto.message(wire)
          let before = buffer.len()
          block.read_entity(payload, Node, read_meta, buffer)
          match stats {
            Some(stats) => {
              stats.node_input_bytes += payload.length().to_int64()
              stats.node_count += (buffer.len() - before).to_int64()
            }
            None => ()
          }
        }
        2 if entities.contains(Node) => {
          let payload = proto.message(wire)
          let before = buffer.len()
          block.read_dense(payload, read_meta, buffer)
          match stats {
            Some(stats) => {
              stats.dense_input_bytes += payload.length().to_int64()
              stats.dense_count += (buffer.len() - before).to_int64()
            }
            None => ()
          }
        }
        3 if entities.contains(Way) => {
          let payload = proto.message(wire)
          let before = buffer.len()
          block.read_entity(payload, Way, read_meta, buffer)
          match stats {
            Some(stats) => {
              stats.way_input_bytes += payload.length().to_int64()
              stats.way_count += (buffer.len() - before).to_int64()
            }
            None => ()
          }
        }
        4 if entities.contains(Relation) => {
          let payload = proto.message(wire)
          let before = buffer.len()
          block.read_entity(payload, Relation, read_meta, buffer)
          match stats {
            Some(stats) => {
              stats.relation_input_bytes += payload.length().to_int64()
              stats.relation_count += (buffer.len() - before).to_int64()
            }
            None => ()
          }
        }
        _ => proto.skip(field, wire)
      }
    }
  }
  buffer
}

///|
// Timed diagnostics retain the PrimitiveBlock field order. Entity payloads
// are decoded at the point where production sees them, so malformed later
// fields keep the same first-error behavior as Reader::read.
fn parse_primitive_block_diagnostic(
  block : PrimitiveBlock,
  entities : EntityBits,
  read_meta : Bool,
  stats : PbfPhaseStats,
  timed : Bool,
) -> Buffer raise OsmError {
  let output = Buffer::new()
  let mut stage_kind = 0
  let mut stage_start = @bench.monotonic_clock_start()
  for group in block.groups {
    let proto = Proto::new(group)
    while proto.has_next() {
      let (field, wire) = proto.field()
      let next_stage = match field {
        1 if entities.contains(Node) => 1
        2 if entities.contains(Node) => 2
        3 if entities.contains(Way) => 3
        4 if entities.contains(Relation) => 4
        _ => 0
      }
      if next_stage != stage_kind {
        if stage_kind != 0 {
          pbf_record_stage(
            stats,
            stage_kind,
            @bench.monotonic_clock_end(stage_start),
          )
        }
        stage_kind = next_stage
        if stage_kind != 0 {
          stage_start = @bench.monotonic_clock_start()
        }
      }
      match field {
        1 if entities.contains(Node) => {
          let payload = proto.message(wire)
          stats.node_input_bytes += payload.length().to_int64()
          let before = output.len()
          block.read_entity(payload, Node, read_meta, output)
          stats.node_count += (output.len() - before).to_int64()
        }
        2 if entities.contains(Node) => {
          let payload = proto.message(wire)
          stats.dense_input_bytes += payload.length().to_int64()
          let before = output.len()
          block.read_dense(
            payload,
            read_meta,
            output,
            stats=Some(stats),
            timed~,
          )
          stats.dense_count += (output.len() - before).to_int64()
        }
        3 if entities.contains(Way) => {
          let payload = proto.message(wire)
          stats.way_input_bytes += payload.length().to_int64()
          let before = output.len()
          block.read_entity(payload, Way, read_meta, output)
          stats.way_count += (output.len() - before).to_int64()
        }
        4 if entities.contains(Relation) => {
          let payload = proto.message(wire)
          stats.relation_input_bytes += payload.length().to_int64()
          let before = output.len()
          block.read_entity(payload, Relation, read_meta, output)
          stats.relation_count += (output.len() - before).to_int64()
        }
        _ => proto.skip(field, wire)
      }
    }
  }
  if stage_kind != 0 {
    pbf_record_stage(stats, stage_kind, @bench.monotonic_clock_end(stage_start))
  }
  output
}

///|
fn PrimitiveBlock::read_info(
  self : PrimitiveBlock,
  bytes : BytesView,
  read_meta : Bool,
  meta : Metadata,
) -> Unit raise OsmError {
  let proto = Proto::new(bytes)
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 if read_meta => meta.version = positive_version(proto.number(wire))
      2 if read_meta =>
        meta.timestamp = scale(
            proto.number(wire).reinterpret_as_int64(),
            self.date_granularity,
          ) /
          1000L
      3 if read_meta =>
        meta.changeset = proto.number(wire).reinterpret_as_int64()
      4 if read_meta => meta.uid = proto.number(wire).to_int()
      5 if read_meta => meta.user = self.string(proto.number(wire))
      6 => meta.visible = proto.number(wire) != 0UL
      _ => proto.skip(field, wire)
    }
  }
}

///|
fn positive_version(value : UInt64) -> UInt32 {
  let version = value.to_int()
  if version < 0 {
    0U
  } else {
    version.reinterpret_as_uint()
  }
}

///|
fn PrimitiveBlock::tags(
  self : PrimitiveBlock,
  keys : Array[UInt64],
  values : Array[UInt64],
) -> TagList raise OsmError {
  if keys.length() != values.length() {
    raise OsmError("tag keys and values have different lengths")
  }
  let tags = []
  for i, key in keys {
    tags.push(Tag::{ key: self.string(key), value: self.string(values[i]), })
  }
  { values: tags, }
}

///|
fn PrimitiveBlock::read_entity(
  self : PrimitiveBlock,
  bytes : BytesView,
  kind : ItemType,
  read_meta : Bool,
  buffer : Buffer,
) -> Unit raise OsmError {
  let proto = Proto::new(bytes)
  let meta = Metadata::new()
  let keys = []
  let values = []
  let refs = []
  let roles = []
  let types = []
  let mut object_id = None
  let mut lon = None
  let mut lat = None
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 => object_id = Some(proto.number(wire))
      2 => proto.repeated(wire, keys)
      3 => proto.repeated(wire, values)
      4 => self.read_info(proto.message(wire), read_meta, meta)
      8 if kind is Node => lat = Some(zigzag(proto.number(wire)))
      9 if kind is Node => lon = Some(zigzag(proto.number(wire)))
      8 if kind is Way => proto.repeated(wire, refs)
      8 if kind is Relation => proto.repeated(wire, roles)
      9 if kind is Relation => proto.repeated(wire, refs)
      10 if kind is Relation => proto.repeated(wire, types)
      _ => proto.skip(field, wire)
    }
  }
  guard object_id is Some(raw_id) else { raise OsmError("missing entity id") }
  let tags = self.tags(keys, values)
  match kind {
    Node => {
      guard lon is Some(x) && lat is Some(y) else {
        raise OsmError("missing node coordinate")
      }
      push_node(buffer, zigzag(raw_id), meta, tags, self.location(x, y))
    }
    Way => {
      let nodes = []
      let mut node_id = 0L
      for delta in refs {
        node_id = checked_add(node_id, zigzag(delta))
        nodes.push(NodeRef::new(ref=node_id))
      }
      push_way(buffer, raw_id.reinterpret_as_int64(), meta, tags, nodes)
    }
    Relation => {
      if roles.length() != refs.length() || types.length() != refs.length() {
        raise OsmError("relation member arrays have different lengths")
      }
      let members = []
      let mut member_id = 0L
      for i, delta in refs {
        member_id = checked_add(member_id, zigzag(delta))
        let member_type = match types[i] {
          0UL => ItemType::Node
          1UL => ItemType::Way
          2UL => ItemType::Relation
          _ => raise OsmError("invalid relation member type")
        }
        let role = self.string(roles[i])
        members.push({ ref: member_id, member_type, role, })
      }
      push_relation(buffer, raw_id.reinterpret_as_int64(), meta, tags, members)
    }
    _ => ()
  }
}

///|
fn pbf_record_stage(
  stats : PbfPhaseStats,
  kind : Int32,
  elapsed : Double,
) -> Unit {
  stats.materialize_us += elapsed
  match kind {
    1 => stats.node_us += elapsed
    2 => stats.dense_us += elapsed
    3 => stats.way_us += elapsed
    4 => stats.relation_us += elapsed
    _ => ()
  }
}
