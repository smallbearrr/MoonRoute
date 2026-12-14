// MoonRoute infrastructure, no OSRM source.

///|
const MAX_HEADER_SIZE : Int32 = 65536

///|
const MAX_BLOB_SIZE : Int32 = 32 * 1024 * 1024

///|
priv struct PbfStream {
  input : Input
  entities : EntityBits
  read_meta : Bool
  mut block : Int64
}

///|
priv struct PbfBlob {
  number : Int64
  bytes : BytesView
}

///|
fn PbfStream::error(self : PbfStream, message : String) -> OsmError {
  OsmError("PBF block \{self.block}: \{message}")
}

///|
fn PbfStream::read_exact(
  self : PbfStream,
  count : Int32,
  allow_eof~ : Bool = false,
) -> BytesView? raise {
  guard self.input.take(min_int(count, 65536)) is Some(first) else {
    if allow_eof {
      return None
    }
    raise self.error("truncated input")
  }
  if first.length() == count {
    return Some(first)
  }
  let output = @buffer.Buffer(capacity=count)
  output.write_bytesview(first)
  while output.length() < count {
    match self.input.take(min_int(count - output.length(), 65536)) {
      Some(chunk) => output.write_bytesview(chunk)
      None => raise self.error("truncated input")
    }
  }
  Some(output.to_bytes()[:])
}

///|
fn PbfStream::read_blob(self : PbfStream, expected : String) -> PbfBlob? raise {
  self.block += 1L
  guard self.read_exact(4, allow_eof=true) is Some(prefix) else { return None }
  let length = (prefix[0].to_int() << 24) |
    (prefix[1].to_int() << 16) |
    (prefix[2].to_int() << 8) |
    prefix[3].to_int()
  if length <= 0 || length > MAX_HEADER_SIZE {
    raise self.error("BlobHeader size outside 1..65536")
  }
  let header = self.read_exact(length).unwrap()
  let size = parse_blob_header(header, expected) catch {
    OsmError(message) => raise self.error(message)
  }
  Some({ number: self.block, bytes: self.read_exact(size).unwrap(), })
}

///|
fn PbfBlob::decode(
  self : PbfBlob,
  entities : EntityBits,
  read_meta : Bool,
) -> Buffer raise OsmError {
  parse_primitive_block(parse_blob(self.bytes), entities, read_meta) catch {
    OsmError(message) => raise OsmError("PBF block \{self.number}: \{message}")
  }
}

///|
fn parse_blob_header(
  bytes : BytesView,
  expected : String,
) -> Int32 raise OsmError {
  let proto = Proto::new(bytes)
  let mut kind = ""
  let mut size = 0UL
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 => kind = pbf_string(proto.message(wire))
      3 => size = proto.number(wire)
      _ => proto.skip(field, wire)
    }
  }
  if kind != expected {
    raise OsmError("expected \{expected}, got \{kind}")
  }
  if size == 0UL || size > MAX_BLOB_SIZE.to_uint64() {
    raise OsmError("Blob size outside 1..33554432")
  }
  size.to_int()
}

///|
fn parse_blob(bytes : BytesView) -> BytesView raise OsmError {
  let proto = Proto::new(bytes)
  let mut data = None
  let mut compressed = false
  let mut raw_size = None
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 | 3 => {
        if data is Some(_) {
          raise OsmError("multiple Blob payloads")
        }
        data = Some(proto.message(wire))
        compressed = field == 3
      }
      2 => raw_size = Some(proto.number(wire))
      4..<=7 => raise OsmError("unsupported compression")
      _ => proto.skip(field, wire)
    }
  }
  guard data is Some(payload) else { raise OsmError("missing Blob payload") }
  if !compressed {
    return payload
  }
  guard raw_size is Some(size) && size <= MAX_BLOB_SIZE.to_uint64() else {
    raise OsmError("invalid Blob raw_size")
  }
  let output = @inflate.zlib_decompress(payload, max_output=size.to_int()) catch {
    error => raise OsmError("invalid zlib Blob: \{error.to_string()}")
  }
  if output.length() != size.to_int() {
    raise OsmError("Blob raw_size mismatch")
  }
  output[:]
}

///|
fn PbfStream::open(
  input : Input,
  entities : EntityBits,
  read_meta : Bool,
) -> (Header, PbfStream) raise {
  let stream = { input, entities, read_meta, block: 0L, }
  guard stream.read_blob("OSMHeader") is Some(blob) else {
    raise stream.error("missing OSMHeader")
  }
  let header = parse_pbf_header(parse_blob(blob.bytes)) catch {
    OsmError(message) => raise stream.error(message)
  }
  (header, stream)
}

///|
fn PbfStream::read(self : PbfStream) -> Buffer? raise {
  while self.read_blob("OSMData") is Some(blob) {
    let output = blob.decode(self.entities, self.read_meta)
    if output.len() != 0 {
      return Some(output)
    }
  }
  None
}

///|
fn parse_pbf_header(bytes : BytesView) -> Header raise OsmError {
  let proto = Proto::new(bytes)
  let header : Header = { values: {}, bounds: Box::new(), }
  while proto.has_next() {
    let (field, wire) = proto.field()
    match field {
      1 => header.bounds.extend_box(parse_pbf_bounds(proto.message(wire)))
      4 => {
        let feature = pbf_string(proto.message(wire))
        match feature {
          "OsmSchema-V0.6" | "DenseNodes" | "HistoricalInformation" => ()
          _ => raise OsmError("unknown required feature \{feature}")
        }
      }
      16 => header.values["generator"] = pbf_string(proto.message(wire))
      32 => {
        let seconds = proto.number(wire).reinterpret_as_int64()
        header.values["osmosis_replication_timestamp"] = format_utc(seconds)
      }
      33 =>
        header.values["osmosis_replication_sequence_number"] = proto
          .number(wire)
          .reinterpret_as_int64()
          .to_string()
      34 =>
        header.values["osmosis_replication_base_url"] = pbf_string(
          proto.message(wire),
        )
      _ => proto.skip(field, wire)
    }
  }
  header
}

///|
fn parse_pbf_bounds(bytes : BytesView) -> Box raise OsmError {
  let proto = Proto::new(bytes)
  let values : FixedArray[Int32?] = FixedArray::make(4, None)
  while proto.has_next() {
    let (field, wire) = proto.field()
    if field >= 1 && field <= 4 {
      values[field - 1] = Some(
        narrow_coordinate(zigzag(proto.number(wire)) / 100L),
      )
    } else {
      proto.skip(field, wire)
    }
  }
  guard values[0] is Some(left) &&
    values[1] is Some(right) &&
    values[2] is Some(top) &&
    values[3] is Some(bottom) else {
    raise OsmError("incomplete HeaderBBox")
  }
  { bottom_left: { x: left, y: bottom, }, top_right: { x: right, y: top, }, }
}
