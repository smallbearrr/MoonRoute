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
  mut diagnostic : PbfPhaseStats?
}

///|
// This is only populated by the whitebox diagnostic. The regular reader keeps
// the field empty and does not pay for phase counters or clocks.
priv struct PbfPhaseStats {
  mut frame_us : Double
  mut header_us : Double
  mut read_us : Double
  mut decode_us : Double
  mut content_us : Double
  mut materialize_us : Double
  mut input_bytes : Int64
  mut compressed_bytes : Int64
  mut decompressed_bytes : Int64
  mut dense_count : Int64
  mut dense_input_bytes : Int64
  mut dense_us : Double
  mut dense_packed_us : Double
  mut dense_delta_materialize_us : Double
  mut node_count : Int64
  mut node_input_bytes : Int64
  mut node_us : Double
  mut way_count : Int64
  mut way_input_bytes : Int64
  mut way_us : Double
  mut relation_count : Int64
  mut relation_input_bytes : Int64
  mut relation_us : Double
}

///|
fn PbfPhaseStats::new() -> PbfPhaseStats {
  let stats : PbfPhaseStats = {
    frame_us: 0.0,
    header_us: 0.0,
    read_us: 0.0,
    decode_us: 0.0,
    content_us: 0.0,
    materialize_us: 0.0,
    input_bytes: 0L,
    compressed_bytes: 0L,
    decompressed_bytes: 0L,
    dense_count: 0L,
    dense_input_bytes: 0L,
    dense_us: 0.0,
    dense_packed_us: 0.0,
    dense_delta_materialize_us: 0.0,
    node_count: 0L,
    node_input_bytes: 0L,
    node_us: 0.0,
    way_count: 0L,
    way_input_bytes: 0L,
    way_us: 0.0,
    relation_count: 0L,
    relation_input_bytes: 0L,
    relation_us: 0.0,
  }
  // Whitebox-only reporting reads these fields. Touching them here keeps the
  // production package warning-free when the whitebox file is excluded.
  ignore(stats.frame_us)
  ignore(stats.header_us)
  ignore(stats.read_us)
  ignore(stats.decode_us)
  ignore(stats.content_us)
  ignore(stats.materialize_us)
  ignore(stats.input_bytes)
  ignore(stats.compressed_bytes)
  ignore(stats.decompressed_bytes)
  ignore(stats.dense_count)
  ignore(stats.dense_input_bytes)
  ignore(stats.dense_us)
  ignore(stats.dense_packed_us)
  ignore(stats.dense_delta_materialize_us)
  ignore(stats.node_count)
  ignore(stats.node_input_bytes)
  ignore(stats.node_us)
  ignore(stats.way_count)
  ignore(stats.way_input_bytes)
  ignore(stats.way_us)
  ignore(stats.relation_count)
  ignore(stats.relation_input_bytes)
  ignore(stats.relation_us)
  stats.mark_reported()
  stats
}

///|
fn PbfPhaseStats::mark_reported(self : PbfPhaseStats) -> Unit {
  self.read_us += 0.0
  self.content_us += 0.0
  self.input_bytes += 0L
  self.dense_us += 0.0
  self.node_us += 0.0
  self.way_us += 0.0
  self.relation_us += 0.0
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
fn PbfStream::set_diagnostic(self : PbfStream, stats : PbfPhaseStats) -> Unit {
  self.diagnostic = Some(stats)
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
  let frame_start = match self.diagnostic {
    Some(_) => Some(@bench.monotonic_clock_start())
    None => None
  }
  let size = parse_blob_header(header, expected) catch {
    OsmError(message) => raise self.error(message)
  }
  match (self.diagnostic, frame_start) {
    (Some(stats), Some(start)) =>
      stats.frame_us += @bench.monotonic_clock_end(start)
    _ => ()
  }
  Some({ number: self.block, bytes: self.read_exact(size).unwrap(), })
}

///|
fn PbfBlob::decode(
  self : PbfBlob,
  entities : EntityBits,
  read_meta : Bool,
  stats~ : PbfPhaseStats? = None,
  timed~ : Bool = false,
) -> Buffer raise OsmError {
  if stats is Some(stats) {
    stats.compressed_bytes += self.bytes.length().to_int64()
  }
  let raw = parse_blob(self.bytes) catch {
    OsmError(message) => raise OsmError("PBF block \{self.number}: \{message}")
  }
  match stats {
    Some(stats) => stats.decompressed_bytes += raw.length().to_int64()
    None => ()
  }
  // The untimed diagnostic deliberately uses this same production decode
  // entry. Only the explicit timed path enables the diagnostic scanner.
  parse_primitive_block(raw, entities, read_meta, stats~, timed~) catch {
    OsmError(message) => raise OsmError("PBF block \{self.number}: \{message}")
  }
}

///|
fn parse_blob_timed(bytes : BytesView) -> (BytesView, Double) raise OsmError {
  let start = @bench.monotonic_clock_start()
  let output = parse_blob(bytes)
  (output, @bench.monotonic_clock_end(start))
}

///|
fn PbfBlob::decode_timed(
  self : PbfBlob,
  entities : EntityBits,
  read_meta : Bool,
  stats : PbfPhaseStats,
) -> Buffer raise OsmError {
  stats.compressed_bytes += self.bytes.length().to_int64()
  let (raw, inflate_us) = parse_blob_timed(self.bytes) catch {
    OsmError(message) => raise OsmError("PBF block \{self.number}: \{message}")
  }
  stats.decompressed_bytes += raw.length().to_int64()
  stats.decode_us += inflate_us
  let start = @bench.monotonic_clock_start()
  let output = parse_primitive_block(
    raw,
    entities,
    read_meta,
    stats=Some(stats),
    timed=true,
  ) catch {
    OsmError(message) => raise OsmError("PBF block \{self.number}: \{message}")
  }
  stats.decode_us += @bench.monotonic_clock_end(start)
  output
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
  diagnostic~ : PbfPhaseStats? = None,
) -> (Header, PbfStream) raise {
  let stream = { input, entities, read_meta, block: 0L, diagnostic, }
  guard stream.read_blob("OSMHeader") is Some(blob) else {
    raise stream.error("missing OSMHeader")
  }
  let header_start = match stream.diagnostic {
    Some(_) => Some(@bench.monotonic_clock_start())
    None => None
  }
  let header = parse_pbf_header(parse_blob(blob.bytes)) catch {
    OsmError(message) => raise stream.error(message)
  }
  match (stream.diagnostic, header_start) {
    (Some(stats), Some(start)) =>
      stats.header_us += @bench.monotonic_clock_end(start)
    (None, _) => ()
    _ => ()
  }
  (header, stream)
}

///|
fn PbfStream::read(self : PbfStream) -> Buffer? raise {
  while self.read_blob("OSMData") is Some(blob) {
    let output = blob.decode(
      self.entities,
      self.read_meta,
      stats=self.diagnostic,
      timed=false,
    )
    if output.len() != 0 {
      return Some(output)
    }
  }
  None
}

///|
fn PbfStream::read_timed(self : PbfStream) -> Buffer? raise {
  while self.read_blob("OSMData") is Some(blob) {
    let stats = self.diagnostic.unwrap()
    let output = blob.decode_timed(self.entities, self.read_meta, stats)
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
