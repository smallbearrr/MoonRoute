// MoonRoute infrastructure, no OSRM source.

///|
let empty_dense_tags : TagList = { values: [], }

///|
fn PrimitiveBlock::read_dense(
  self : PrimitiveBlock,
  bytes : BytesView,
  read_meta : Bool,
  buffer : Buffer,
  stats~ : PbfPhaseStats? = None,
  timed~ : Bool = false,
) -> Unit raise OsmError {
  let packed_start = if timed && stats is Some(_) {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let proto = Proto::new(bytes)
  let ids = []
  let lats = []
  let lons = []
  let flat_tags = []
  let info : FixedArray[Array[UInt64]] = FixedArray::makei(6, _ => [])
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 => proto.repeated(wire, ids)
      5 => {
        let dense = Proto::new(proto.message(wire))
        while dense.has_next() {
          let (field, wire) = dense.field()
          if field == 6 || (read_meta && field >= 1 && field <= 5) {
            dense.repeated(wire, info[field - 1])
          } else {
            dense.skip(field, wire)
          }
        }
      }
      8 => proto.repeated(wire, lats)
      9 => proto.repeated(wire, lons)
      10 => proto.repeated(wire, flat_tags)
      _ => proto.skip(field, wire)
    }
  }
  let count = ids.length()
  if lats.length() != count || lons.length() != count {
    raise OsmError("DenseNodes coordinate arrays have different lengths")
  }
  for values in info {
    if !values.is_empty() && values.length() != count {
      raise OsmError("DenseInfo length differs from the number of nodes")
    }
  }
  if timed {
    match stats {
      Some(stats) =>
        stats.dense_packed_us += @bench.monotonic_clock_end(
          packed_start.unwrap(),
        )
      None => ()
    }
  }
  let mut id = 0L
  let mut lat = 0L
  let mut lon = 0L
  let mut timestamp = 0L
  let mut changeset = 0L
  let mut uid = 0L
  let mut user_sid = 0L
  let mut tag_index = 0
  let has_tags = !flat_tags.is_empty()
  let materialize_start = if timed && stats is Some(_) {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  for i in 0..<count {
    id = checked_add(id, zigzag(ids[i]))
    lat = checked_add(lat, zigzag(lats[i]))
    lon = checked_add(lon, zigzag(lons[i]))
    let mut tags = empty_dense_tags
    if has_tags {
      if tag_index >= flat_tags.length() {
        raise OsmError("missing DenseNodes tag separator")
      }
      if flat_tags[tag_index] == 0UL {
        tag_index += 1
      } else {
        let values = []
        while true {
          if tag_index >= flat_tags.length() {
            raise OsmError("missing DenseNodes tag separator")
          }
          let key = flat_tags[tag_index]
          tag_index += 1
          if key == 0UL {
            break
          }
          if tag_index >= flat_tags.length() {
            raise OsmError("missing DenseNodes tag value")
          }
          let value = flat_tags[tag_index]
          tag_index += 1
          values.push(Tag::{ key: self.string(key), value: self.string(value), })
        }
        tags = { values, }
      }
    }
    let meta = Metadata::new()
    if !info[0].is_empty() {
      // Version is stored directly. The following four fields hold deltas.
      meta.version = positive_version(info[0][i])
    }
    if !info[1].is_empty() {
      timestamp = checked_add(timestamp, zigzag(info[1][i]))
      meta.timestamp = scale(timestamp, self.date_granularity) / 1000L
    }
    if !info[2].is_empty() {
      changeset = checked_add(changeset, zigzag(info[2][i]))
      meta.changeset = changeset
    }
    if !info[3].is_empty() {
      uid = checked_add(uid, zigzag(info[3][i]))
      if uid < -2147483648L || uid > 2147483647L {
        raise OsmError("DenseInfo uid exceeds the signed 32-bit range")
      }
      meta.uid = uid.to_int()
    }
    if !info[4].is_empty() {
      user_sid = checked_add(user_sid, zigzag(info[4][i]))
      meta.user = self.string(user_sid.reinterpret_as_uint64())
    }
    if !info[5].is_empty() {
      meta.visible = info[5][i] != 0UL
    }
    push_node(buffer, id, meta, tags, self.location(lon, lat))
  }
  if tag_index != flat_tags.length() {
    raise OsmError("extra DenseNodes tag data")
  }
  if timed {
    match stats {
      Some(stats) =>
        stats.dense_delta_materialize_us += @bench.monotonic_clock_end(
          materialize_start.unwrap(),
        )
      None => ()
    }
  }
}
