// MoonRoute infrastructure, no OSRM source.

///|
struct PbfDiagnosticSource {
  descriptor : Int32
  max_chunk : Int32
  timed : Bool
  stats : PbfPhaseStats
}

///|
impl ByteSource for PbfDiagnosticSource with fn read(self, max) {
  let limit = min_int(max, self.max_chunk)
  let bytes = Bytes::make(limit, 0)
  let start = if self.timed {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let count = @sys.fileio_read(self.descriptor, bytes, limit.to_int64())
  if self.timed {
    self.stats.read_us += @bench.monotonic_clock_end(start.unwrap())
  }
  if count <= 0L {
    return None
  }
  self.stats.input_bytes += count
  Some(bytes[:count.to_int()].to_owned())
}

///|
struct PbfDiagnosticBytesSource {
  bytes : Bytes
  max_chunk : Int32
  timed : Bool
  mut offset : Int32
  stats : PbfPhaseStats
}

///|
impl ByteSource for PbfDiagnosticBytesSource with fn read(self, max) {
  let count = min_int(
    min_int(max, self.max_chunk),
    self.bytes.length() - self.offset,
  )
  if count <= 0 {
    return None
  }
  let start = if self.timed {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let end = self.offset + count
  let output = self.bytes[self.offset:end].to_owned()
  self.offset = end
  if self.timed {
    self.stats.read_us += @bench.monotonic_clock_end(start.unwrap())
  }
  self.stats.input_bytes += count.to_int64()
  Some(output)
}

///|
struct PbfDiagnosticReport {
  digest : UInt64
  count : Int64
  blocks : Int32
  input_bytes : Int64
  compressed_bytes : Int64
  decompressed_bytes : Int64
  read_us : Double
  decode_us : Double
  content_us : Double
  materialize_us : Double
  frame_us : Double
  header_us : Double
  dense_count : Int64
  dense_input_bytes : Int64
  dense_us : Double
  dense_packed_us : Double
  dense_delta_materialize_us : Double
  node_count : Int64
  node_input_bytes : Int64
  node_us : Double
  way_count : Int64
  way_input_bytes : Int64
  way_us : Double
  relation_count : Int64
  relation_input_bytes : Int64
  relation_us : Double
  wall_us : Double
  cpu_us : Int64?
}

///|
fn pbf_mix_digest(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 1099511628211UL
}

///|
fn pbf_digest_text(hash : UInt64, value : String) -> UInt64 {
  let mut result = hash
  for byte in @utf8.encode(value) {
    result = pbf_mix_digest(result, byte.to_uint64())
  }
  pbf_mix_digest(result, 255UL)
}

///|
fn pbf_item_digest(hash : UInt64, item : Item) -> UInt64 {
  let mut result = pbf_mix_digest(
    hash,
    match item.item_type() {
      Node => 1UL
      Way => 2UL
      Relation => 3UL
      Area => 4UL
      _ => 0UL
    },
  )
  result = pbf_mix_digest(result, item.id().reinterpret_as_uint64())
  result = pbf_mix_digest(result, item.version().to_uint64())
  let tags = item.tags()
  result = pbf_mix_digest(result, tags.size().to_uint64())
  for tag in tags.iter() {
    result = pbf_digest_text(result, tag.key)
    result = pbf_digest_text(result, tag.value)
  }
  match item {
    Node(node) => {
      result = pbf_mix_digest(result, node.timestamp.reinterpret_as_uint64())
      result = pbf_mix_digest(result, node.uid.to_uint64())
      result = pbf_mix_digest(result, node.changeset.reinterpret_as_uint64())
      result = pbf_digest_text(result, node.user)
      result = pbf_mix_digest(result, node.location.x.to_uint64())
      result = pbf_mix_digest(result, node.location.y.to_uint64())
      pbf_mix_digest(result, if node.visible { 1UL } else { 0UL })
    }
    Way(way) => {
      result = pbf_mix_digest(result, way.timestamp.reinterpret_as_uint64())
      result = pbf_mix_digest(result, way.uid.to_uint64())
      result = pbf_mix_digest(result, way.changeset.reinterpret_as_uint64())
      result = pbf_digest_text(result, way.user)
      result = pbf_mix_digest(result, way.nodes.length().to_uint64())
      for node in way.nodes {
        result = pbf_mix_digest(result, node.ref.reinterpret_as_uint64())
        result = pbf_mix_digest(result, node.location.x.to_uint64())
        result = pbf_mix_digest(result, node.location.y.to_uint64())
      }
      pbf_mix_digest(result, if way.visible { 1UL } else { 0UL })
    }
    Relation(relation) => {
      result = pbf_mix_digest(
        result,
        relation.timestamp.reinterpret_as_uint64(),
      )
      result = pbf_mix_digest(result, relation.uid.to_uint64())
      result = pbf_mix_digest(
        result,
        relation.changeset.reinterpret_as_uint64(),
      )
      result = pbf_digest_text(result, relation.user)
      result = pbf_mix_digest(result, relation.members.length().to_uint64())
      for member in relation.members {
        result = pbf_mix_digest(result, member.ref.reinterpret_as_uint64())
        result = pbf_mix_digest(
          result,
          match member.member_type {
            Node => 0UL
            Way => 1UL
            Relation => 2UL
            _ => 3UL
          },
        )
        result = pbf_digest_text(result, member.role)
      }
      pbf_mix_digest(result, if relation.visible { 1UL } else { 0UL })
    }
    Area(area) => pbf_mix_digest(result, area.rings.length().to_uint64())
  }
}

///|
test "diagnostic digest distinguishes same-shape content and metadata" {
  let node_a = Node::{
    id: 7L,
    version: 2U,
    visible: true,
    timestamp: 10L,
    uid: 3,
    changeset: 4L,
    user: "alice",
    tags: TagList::new(values=[Tag::{ key: "name", value: "one", }]),
    location: Location::new(lon=1.0, lat=2.0),
  }
  let node_b = Node::{
    id: 7L,
    version: 2U,
    visible: true,
    timestamp: 10L,
    uid: 3,
    changeset: 4L,
    user: "alice",
    tags: TagList::new(values=[Tag::{ key: "name", value: "two", }]),
    location: Location::new(lon=1.0, lat=2.0),
  }
  assert_true(
    pbf_item_digest(0UL, Node(node_a)) != pbf_item_digest(0UL, Node(node_b)),
  )
  let way_a = Way::{
    id: 8L,
    version: 1U,
    visible: true,
    timestamp: 11L,
    uid: 4,
    changeset: 5L,
    user: "bob",
    tags: TagList::new(),
    nodes: [NodeRef::new(ref=9L, location=Location::new(lon=3.0, lat=4.0))],
  }
  let way_b = Way::{
    id: 8L,
    version: 1U,
    visible: true,
    timestamp: 11L,
    uid: 4,
    changeset: 5L,
    user: "bob",
    tags: TagList::new(),
    nodes: [NodeRef::new(ref=9L, location=Location::new(lon=3.0, lat=5.0))],
  }
  assert_true(
    pbf_item_digest(0UL, Way(way_a)) != pbf_item_digest(0UL, Way(way_b)),
  )
  assert_true(
    pbf_item_digest(0UL, Node(node_a)) != pbf_item_digest(0UL, Way(way_a)),
  )
  let relation_a = Relation::{
    id: 9L,
    version: 1U,
    visible: true,
    timestamp: 12L,
    uid: 5,
    changeset: 6L,
    user: "carol",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=10L, member_type=ItemType::Node, role="x"),
    ],
  }
  let relation_b = Relation::{
    id: 9L,
    version: 1U,
    visible: true,
    timestamp: 12L,
    uid: 5,
    changeset: 6L,
    user: "carol",
    tags: TagList::new(),
    members: [RelationMember::new(ref=10L, member_type=ItemType::Way, role="x")],
  }
  assert_true(
    pbf_item_digest(0UL, Relation(relation_a)) !=
    pbf_item_digest(0UL, Relation(relation_b)),
  )
}

///|
fn pbf_diagnostic_reader_timed(reader : Reader) -> Buffer? raise {
  let result = match reader.decoder {
    Some(XmlDecoder(stream)) => stream.read()
    Some(PbfDecoder(stream)) => stream.read_timed()
    None => return None
  }
  if result is None {
    reader.close()
  }
  result
}

///|
fn pbf_diagnostic_attach(reader : Reader, stats : PbfPhaseStats) -> Unit {
  match reader.decoder {
    Some(PbfDecoder(stream)) => stream.set_diagnostic(stats)
    _ => ()
  }
}

///|
struct PbfDiagnosticAccumulator {
  mut digest : UInt64
  mut count : Int64
  mut blocks : Int32
}

///|
fn PbfDiagnosticAccumulator::add(
  self : PbfDiagnosticAccumulator,
  buffer : Buffer,
  stats : PbfPhaseStats,
  timed : Bool,
) -> Unit {
  self.blocks += 1
  let content_start = if timed {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  for item in buffer.iter() {
    self.digest = pbf_item_digest(self.digest, item)
    self.count += 1L
  }
  if timed {
    stats.content_us += @bench.monotonic_clock_end(content_start.unwrap())
  }
}

///|
fn pbf_diagnostic_consume(
  source : &ByteSource,
  stats : PbfPhaseStats,
  timed : Bool,
  relation_only : Bool,
  read_meta : Bool,
) -> PbfDiagnosticReport raise {
  let entities = if relation_only {
    EntityBits::relation()
  } else {
    EntityBits::all()
  }
  let accumulator : PbfDiagnosticAccumulator = {
    digest: 1469598103934665603UL,
    count: 0L,
    blocks: 0,
  }
  if timed {
    let input : Input = { source, pending: b""[:], }
    let (_, stream) = PbfStream::open(
      input,
      entities,
      read_meta,
      diagnostic=Some(stats),
    )
    while stream.read_timed() is Some(buffer) {
      accumulator.add(buffer, stats, timed)
    }
  } else {
    let reader = Reader::new(source, format=Format::Pbf, entities~, read_meta~)
    // This keeps the ordinary Reader::read/PbfBlob::decode path. The attached
    // stats object is used only for byte accounting after successful decode.
    pbf_diagnostic_attach(reader, stats)
    while reader.read() is Some(buffer) {
      accumulator.add(buffer, stats, timed)
    }
  }
  {
    digest: accumulator.digest,
    count: accumulator.count,
    blocks: accumulator.blocks,
    input_bytes: stats.input_bytes,
    compressed_bytes: stats.compressed_bytes,
    decompressed_bytes: stats.decompressed_bytes,
    read_us: stats.read_us,
    decode_us: stats.decode_us,
    content_us: stats.content_us,
    materialize_us: stats.materialize_us,
    frame_us: stats.frame_us,
    header_us: stats.header_us,
    dense_count: stats.dense_count,
    dense_input_bytes: stats.dense_input_bytes,
    dense_us: stats.dense_us,
    dense_packed_us: stats.dense_packed_us,
    dense_delta_materialize_us: stats.dense_delta_materialize_us,
    node_count: stats.node_count,
    node_input_bytes: stats.node_input_bytes,
    node_us: stats.node_us,
    way_count: stats.way_count,
    way_input_bytes: stats.way_input_bytes,
    way_us: stats.way_us,
    relation_count: stats.relation_count,
    relation_input_bytes: stats.relation_input_bytes,
    relation_us: stats.relation_us,
    wall_us: 0.0,
    cpu_us: None,
  }
}

///|
fn pbf_diagnostic_run(
  path : String,
  timed : Bool,
  relation_only : Bool,
  read_meta : Bool,
  max_chunk : Int32,
) -> PbfDiagnosticReport raise {
  let descriptor = @sys.fileio_open(path, false, false, false, false, false)
  defer @sys.fileio_close(descriptor)
  let stats = PbfPhaseStats::new()
  let source : PbfDiagnosticSource = {
    descriptor,
    max_chunk: max_int(1, max_chunk),
    timed,
    stats,
  }
  let cpu_start = @sys.spmd_cpu_time_microseconds()
  let wall_start = @bench.monotonic_clock_start()
  let report = pbf_diagnostic_consume(
    source, stats, timed, relation_only, read_meta,
  )
  let wall_us = @bench.monotonic_clock_end(wall_start)
  let cpu_end = @sys.spmd_cpu_time_microseconds()
  let cpu_us = match (cpu_start, cpu_end) {
    (Some(start), Some(end)) => Some(end - start)
    _ => None
  }
  { ..report, wall_us, cpu_us, }
}

///|
fn pbf_diagnostic_run_bytes(
  bytes : Bytes,
  timed : Bool,
  relation_only : Bool,
  read_meta : Bool,
  max_chunk : Int32,
) -> PbfDiagnosticReport raise {
  let stats = PbfPhaseStats::new()
  let source : PbfDiagnosticBytesSource = {
    bytes,
    max_chunk: max_int(1, max_chunk),
    timed,
    offset: 0,
    stats,
  }
  pbf_diagnostic_consume(source, stats, timed, relation_only, read_meta)
}

///|
fn pbf_diagnostic_report_line(
  path : String,
  timed : Bool,
  relation_only : Bool,
  read_meta : Bool,
  report : PbfDiagnosticReport,
) -> String {
  let entity_mode = if relation_only { "relation-only" } else { "all" }
  let peak = @sys.peak_resident_memory_bytes()
  "pbf_diagnostic path=\{path} timed=\{timed} entities=\{entity_mode} metadata=\{read_meta} blocks=\{report.blocks} count=\{report.count} digest=\{report.digest} input_bytes=\{report.input_bytes} compressed_bytes=\{report.compressed_bytes} decompressed_bytes=\{report.decompressed_bytes} frame_us=\{report.frame_us} header_us=\{report.header_us} read_us=\{report.read_us} decode_us=\{report.decode_us} content_us=\{report.content_us} materialize_us=\{report.materialize_us} dense=(\{report.dense_count},\{report.dense_input_bytes},\{report.dense_us},packed=\{report.dense_packed_us},delta_materialize=\{report.dense_delta_materialize_us}) node=(\{report.node_count},\{report.node_input_bytes},\{report.node_us}) way=(\{report.way_count},\{report.way_input_bytes},\{report.way_us}) relation=(\{report.relation_count},\{report.relation_input_bytes},\{report.relation_us}) wall_us=\{report.wall_us} peak_rss=\{peak} cpu_us=\{Repr(report.cpu_us)}"
}

///|
pub fn pbf_run_local_diagnostic(
  path : String,
  timed : Bool,
  relation_only : Bool,
  read_meta : Bool,
) -> Unit raise {
  let report = pbf_diagnostic_run(path, timed, relation_only, read_meta, 65536)
  println(
    pbf_diagnostic_report_line(path, timed, relation_only, read_meta, report),
  )
}

///|
// A native whitebox executable launched with `--pbf-diagnostic` can forward
// the following four arguments: path, timed|untimed, all|relation-only, and
// metadata|no-metadata.
fn pbf_run_local_diagnostic_args(args : Array[String]) -> Unit raise {
  guard args.length() == 4 else {
    raise OsmError(
      "usage: pbf_run_local_diagnostic <path> <timed|untimed> <all|relation-only> <metadata|no-metadata>",
    )
  }
  let timed = match args[1] {
    "timed" => true
    "untimed" => false
    _ => raise OsmError("mode must be timed or untimed")
  }
  let relation_only = match args[2] {
    "all" => false
    "relation-only" => true
    _ => raise OsmError("entity mode must be all or relation-only")
  }
  let read_meta = match args[3] {
    "metadata" => true
    "no-metadata" => false
    _ => raise OsmError("metadata mode must be metadata or no-metadata")
  }
  pbf_run_local_diagnostic(args[0], timed, relation_only, read_meta)
}

///|
test "native whitebox reads optional PBF diagnostic environment" {
  let path = @sys.fs_getenv("MOONROUTE_PBF_DIAGNOSTIC_PATH")
  let timing = @sys.fs_getenv("MOONROUTE_PBF_DIAGNOSTIC_TIMING")
  let entities = @sys.fs_getenv("MOONROUTE_PBF_DIAGNOSTIC_ENTITIES")
  let metadata = @sys.fs_getenv("MOONROUTE_PBF_DIAGNOSTIC_METADATA")
  match (path, timing, entities, metadata) {
    (None, None, None, None) => ()
    (Some(path), Some(timing), Some(entities), Some(metadata)) =>
      pbf_run_local_diagnostic_args([path, timing, entities, metadata])
    _ =>
      raise OsmError(
        "PBF diagnostic environment requires PATH, TIMING, ENTITIES, and METADATA together",
      )
  }
}

///|
fn pbf_native_process_args() -> Array[String] raise {
  let descriptor = @sys.fileio_open(
    "/proc/self/cmdline", false, false, false, false, false,
  )
  defer @sys.fileio_close(descriptor)
  let raw = @buffer.Buffer()
  while true {
    let chunk = Bytes::make(4096, 0)
    let count = @sys.fileio_read(descriptor, chunk, 4096L)
    if count <= 0L {
      break
    }
    raw.write_bytesview(chunk[:count.to_int()])
  }
  let bytes = raw.to_bytes()
  let args = []
  let mut start = 0
  for index in 0..<bytes.length() {
    if bytes[index] == 0 {
      args.push(@utf8.decode_lossy(bytes[start:index]))
      start = index + 1
    }
  }
  if start < bytes.length() {
    args.push(@utf8.decode_lossy(bytes[start:]))
  }
  args
}

///|
test "native whitebox dispatches optional PBF diagnostic command arguments" {
  if @sys.fileio_platform() is @sys.Linux {
    let args = pbf_native_process_args()
    let mut marker = None
    for index, arg in args {
      if arg == "--pbf-diagnostic" {
        marker = Some(index)
        break
      }
    }
    match marker {
      Some(index) if args.length() >= index + 5 =>
        pbf_run_local_diagnostic_args(args[index + 1:index + 5].to_array())
      Some(_) => raise OsmError("incomplete PBF diagnostic command arguments")
      None => ()
    }
  }
}

///|
fn pbf_diagnostic_file(block : Bytes) -> Bytes {
  let compressed = pbf_diagnostic_zlib_deflate(block)
  let blob = pbf_bench_field(2, block.length().to_uint64()) +
    pbf_bench_message(3, compressed)
  pbf_bench_frame(b"OSMHeader", pbf_bench_message(1, b"")) +
  pbf_bench_frame(b"OSMData", blob)
}

///|
fn pbf_diagnostic_zlib_deflate(input : Bytes) -> Bytes {
  // Re-wrap the fixed-Huffman DEFLATE body from gzip_compress in zlib's
  // envelope. This keeps the diagnostic fixture on a real DEFLATE path.
  let gzip = @inflate.gzip_compress(input)
  let body = gzip[10:gzip.length() - 8].to_owned()
  let checksum = @inflate.adler32(1U, input[:])
  b"\x78\x9c" +
  body +
  Bytes::makei(4, i => (checksum >> (8 * (3 - i))).to_byte())
}

///|
fn pbf_diagnostic_relation_file() -> Bytes {
  let strings = pbf_bench_message(1, b"") +
    pbf_bench_message(1, b"outer") +
    pbf_bench_message(1, b"editor") +
    pbf_bench_message(1, b"type") +
    pbf_bench_message(1, b"route")
  let info = pbf_bench_field(1, 7UL) +
    pbf_bench_field(2, 3UL) +
    pbf_bench_field(3, 9UL) +
    pbf_bench_field(4, 2UL) +
    pbf_bench_field(5, 2UL) +
    pbf_bench_field(6, 0UL)
  let relation = pbf_bench_field(1, 200UL) +
    pbf_bench_message(2, pbf_bench_varint(3UL)) +
    pbf_bench_message(3, pbf_bench_varint(4UL)) +
    pbf_bench_message(4, info) +
    pbf_bench_message(8, pbf_bench_varint(1UL)) +
    pbf_bench_message(9, pbf_bench_varint(4UL)) +
    pbf_bench_message(10, pbf_bench_varint(1UL))
  let block = pbf_bench_message(1, strings) +
    pbf_bench_message(2, pbf_bench_message(4, relation))
  pbf_diagnostic_file(block)
}

///|
fn pbf_diagnostic_interleaved_error_file() -> Bytes {
  let strings = pbf_bench_message(1, b"")
  let invalid_relation = pbf_bench_field(1, 400UL) +
    pbf_bench_message(8, pbf_bench_varint(0UL)) +
    pbf_bench_message(9, pbf_bench_varint(2UL)) +
    pbf_bench_message(10, pbf_bench_varint(7UL))
  let valid_way = pbf_bench_field(1, 300UL) +
    pbf_bench_message(8, pbf_bench_varint(2UL))
  let group = pbf_bench_message(4, invalid_relation) +
    pbf_bench_message(3, valid_way)
  let block = pbf_bench_message(1, strings) + pbf_bench_message(2, group)
  pbf_bench_frame(b"OSMHeader", pbf_bench_message(1, b"")) +
  pbf_bench_frame(b"OSMData", pbf_bench_message(1, pbf_bench_mixed_block(1, 0))) +
  pbf_bench_frame(b"OSMData", pbf_bench_message(1, block))
}

///|
fn pbf_diagnostic_node_file() -> Bytes {
  let node = pbf_bench_field(1, 2UL) +
    pbf_bench_field(8, 0UL) +
    pbf_bench_field(9, 0UL)
  let block = pbf_bench_message(1, pbf_bench_message(1, b"")) +
    pbf_bench_message(2, pbf_bench_message(1, node))
  pbf_diagnostic_file(block)
}

///|
fn pbf_diagnostic_way_file() -> Bytes {
  let strings = pbf_bench_message(1, b"") +
    pbf_bench_message(1, b"highway") +
    pbf_bench_message(1, b"residential")
  let way = pbf_bench_field(1, 300UL) +
    pbf_bench_message(2, pbf_bench_varint(1UL)) +
    pbf_bench_message(3, pbf_bench_varint(2UL)) +
    pbf_bench_message(8, pbf_bench_varint(2UL))
  let block = pbf_bench_message(1, strings) +
    pbf_bench_message(2, pbf_bench_message(3, way))
  pbf_diagnostic_file(block)
}

///|
fn pbf_bad_block_error(bytes : Bytes, timed : Bool) -> (Int32, String) raise {
  let stats = PbfPhaseStats::new()
  let source : PbfDiagnosticBytesSource = {
    bytes,
    max_chunk: 9,
    timed,
    offset: 0,
    stats,
  }
  let reader = Reader::new(source, format=Format::Pbf)
  pbf_diagnostic_attach(reader, stats)
  let prefix = if timed {
    pbf_diagnostic_reader_timed(reader)
  } else {
    reader.read()
  }
  let prefix_count = prefix.unwrap().len()
  let message = try {
    if timed {
      ignore(pbf_diagnostic_reader_timed(reader))
    } else {
      ignore(reader.read())
    }
    ""
  } catch {
    OsmError(message) => message
    _ => "unexpected error"
  }
  (prefix_count, message)
}

///|
test "timed and untimed preserve raw_size errors at the first bad block" {
  let raw = pbf_bench_mixed_block(1, 0)
  let compressed = pbf_bench_zlib_store(raw)
  // The DEFLATE stream is valid, but the declared output length is wrong.
  let bad_blob = pbf_bench_field(2, (raw.length() + 1).to_uint64()) +
    pbf_bench_message(3, compressed)
  let data = pbf_bench_frame(b"OSMHeader", pbf_bench_message(1, b"")) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, raw)) +
    pbf_bench_frame(b"OSMData", bad_blob) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, raw))
  let (untimed_count, untimed_error) = pbf_bad_block_error(data, false)
  let (timed_count, timed_error) = pbf_bad_block_error(data, true)
  assert_true(untimed_count > 0)
  assert_eq(untimed_count, timed_count)
  assert_true(untimed_error.has_prefix("PBF block 3:"))
  assert_true(timed_error.has_prefix("PBF block 3:"))
  assert_true(
    untimed_error.contains("Blob raw_size mismatch"),
    msg=untimed_error,
  )
  assert_true(timed_error.contains("Blob raw_size mismatch"), msg=timed_error)
  assert_eq(untimed_error, timed_error)
}

///|
test "local PBF diagnostic streams timed modes with bounded buffers" {
  let bytes = pbf_diagnostic_file(pbf_bench_mixed_block(16, 0))
  let untimed = pbf_diagnostic_run_bytes(bytes, false, false, false, 17)
  let timed = pbf_diagnostic_run_bytes(bytes, true, false, false, 17)
  assert_eq(untimed.digest, timed.digest)
  assert_eq(untimed.count, timed.count)
  assert_eq(untimed.input_bytes, timed.input_bytes)
  assert_eq(untimed.compressed_bytes, timed.compressed_bytes)
  assert_eq(untimed.decompressed_bytes, timed.decompressed_bytes)
  assert_true(untimed.dense_count > 0L)
  assert_eq(untimed.node_count, 0L)
}

///|
test "relation-only diagnostic preserves ordered relation content" {
  let bytes = pbf_diagnostic_relation_file()
  let untimed = pbf_diagnostic_run_bytes(bytes, false, true, false, 13)
  let timed = pbf_diagnostic_run_bytes(bytes, true, true, false, 13)
  assert_eq(untimed.digest, timed.digest)
  assert_eq(untimed.count, timed.count)
  assert_true(untimed.relation_count > 0L)
  assert_eq(untimed.node_count, 0L)
  assert_eq(untimed.way_count, 0L)
}

///|
test "metadata remains identical between timed and untimed diagnostics" {
  let bytes = pbf_diagnostic_relation_file()
  let untimed = pbf_diagnostic_run_bytes(bytes, false, false, true, 19)
  let timed = pbf_diagnostic_run_bytes(bytes, true, false, true, 19)
  assert_eq(untimed.digest, timed.digest)
  assert_eq(untimed.count, timed.count)
  assert_eq(untimed.input_bytes, timed.input_bytes)
  let reader = Reader::new(
    BytesSource::new(bytes),
    format=Format::Pbf,
    read_meta=true,
  )
  let relation = reader.read().unwrap().relations()[0]
  assert_eq(relation.version, 7U)
  assert_false(relation.visible)
  assert_eq(relation.timestamp, 3L)
  assert_eq(relation.uid, 2)
  assert_eq(relation.changeset, 9L)
  assert_eq(relation.user, "editor")
  assert_eq(relation.tags.iter().to_array()[0].key, "type")
  assert_eq(relation.tags.iter().to_array()[0].value, "route")
  assert_eq(relation.members[0].ref, 2L)
  assert_true(relation.members[0].member_type is Way)
  assert_eq(relation.members[0].role, "outer")
}

///|
test "timed scan reports the first invalid interleaved relation before a way" {
  let data = pbf_diagnostic_interleaved_error_file()
  let (untimed_count, untimed_error) = pbf_bad_block_error(data, false)
  let (timed_count, timed_error) = pbf_bad_block_error(data, true)
  assert_eq(untimed_count, timed_count)
  assert_true(untimed_error.has_prefix("PBF block 3:"), msg=untimed_error)
  assert_eq(untimed_error, timed_error)
  assert_true(untimed_error.contains("invalid relation member type"))
}

///|
test "ordinary nodes and ways stay separate from dense stages" {
  let nodes = pbf_diagnostic_run_bytes(
    pbf_diagnostic_node_file(),
    true,
    false,
    false,
    11,
  )
  assert_true(nodes.node_count > 0L)
  assert_eq(nodes.dense_count, 0L)
  let ways = pbf_diagnostic_run_bytes(
    pbf_diagnostic_way_file(),
    true,
    false,
    false,
    11,
  )
  assert_true(ways.way_count > 0L)
  assert_eq(ways.node_count, 0L)
  assert_eq(ways.dense_count, 0L)
}

///|
test "local diagnostic argument parser opens an external-style PBF path" {
  if @sys.fileio_platform() != @sys.OtherPlatform {
    let path = "lib/osmium/testdata/dense.osm.pbf"
    pbf_run_local_diagnostic_args([path, "untimed", "all", "no-metadata"])
    pbf_run_local_diagnostic_args([path, "timed", "all", "metadata"])
    pbf_run_local_diagnostic_args([
      path, "untimed", "relation-only", "no-metadata",
    ])
    pbf_run_local_diagnostic_args([path, "timed", "relation-only", "metadata"])
  }
}
