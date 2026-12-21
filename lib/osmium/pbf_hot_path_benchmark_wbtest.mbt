// MoonRoute infrastructure, no OSRM source.

///|
struct PbfBenchmarkSource {
  bytes : Bytes
  mut offset : Int32
  mut copied_bytes : Int64
  mut read_calls : Int32
}

///|
impl ByteSource for PbfBenchmarkSource with fn read(self, max) {
  let count = min_int(max, self.bytes.length() - self.offset)
  if count <= 0 {
    return None
  }
  let end = self.offset + count
  let result = self.bytes[self.offset:end].to_owned()
  self.offset = end
  self.copied_bytes += count.to_int64()
  self.read_calls += 1
  Some(result)
}

///|
fn pbf_bench_varint(value : UInt64) -> Bytes {
  let output = @buffer.Buffer()
  let mut value = value
  while value >= 128UL {
    output.write_byte(((value & 127UL) | 128UL).to_byte())
    value = value >> 7
  }
  output.write_byte(value.to_byte())
  output.to_bytes()
}

///|
fn pbf_bench_field(field : Int32, value : UInt64) -> Bytes {
  pbf_bench_varint((field * 8).to_uint64()) + pbf_bench_varint(value)
}

///|
fn pbf_bench_message(field : Int32, payload : Bytes) -> Bytes {
  pbf_bench_varint((field * 8 + 2).to_uint64()) +
  pbf_bench_varint(payload.length().to_uint64()) +
  payload
}

///|
fn pbf_bench_frame(kind : Bytes, blob : Bytes) -> Bytes {
  let header = pbf_bench_message(1, kind) +
    pbf_bench_field(3, blob.length().to_uint64())
  Bytes::makei(4, i => (header.length() >> (8 * (3 - i))).to_byte()) +
  header +
  blob
}

///|
fn pbf_bench_zlib_store(input : Bytes) -> Bytes {
  let output = @buffer.Buffer()
  output.write_bytesview(b"\x78\x01")
  let mut offset = 0
  while offset < input.length() {
    let size = min_int(65535, input.length() - offset)
    let end = offset + size
    output.write_byte(
      if end == input.length() {
        (1).to_byte()
      } else {
        (0).to_byte()
      },
    )
    output.write_byte((size & 255).to_byte())
    output.write_byte(((size >> 8) & 255).to_byte())
    let inverse = 65535 - size
    output.write_byte((inverse & 255).to_byte())
    output.write_byte(((inverse >> 8) & 255).to_byte())
    output.write_bytesview(input[offset:end])
    offset = end
  }
  let checksum = @inflate.adler32(1U, input[:])
  output.write_byte((checksum >> 24).to_byte())
  output.write_byte((checksum >> 16).to_byte())
  output.write_byte((checksum >> 8).to_byte())
  output.write_byte(checksum.to_byte())
  output.to_bytes()
}

///|
fn pbf_bench_mixed_block(node_count : Int32, way_count : Int32) -> Bytes {
  let strings = pbf_bench_message(1, b"") +
    pbf_bench_message(1, b"highway") +
    pbf_bench_message(1, b"residential")
  let ids = @buffer.Buffer()
  let lats = @buffer.Buffer()
  let lons = @buffer.Buffer()
  let empty_tags = @buffer.Buffer()
  for index in 0..<node_count {
    ids.write_bytesview(pbf_bench_varint(((index + 1) * 2).to_uint64()))
    lats.write_bytesview(pbf_bench_varint((index % 3).to_uint64()))
    lons.write_bytesview(pbf_bench_varint((index % 5).to_uint64()))
    empty_tags.write_byte((0).to_byte())
  }
  let dense = pbf_bench_message(1, ids.to_bytes()) +
    pbf_bench_message(8, lats.to_bytes()) +
    pbf_bench_message(9, lons.to_bytes()) +
    pbf_bench_message(10, empty_tags.to_bytes())
  let ways = @buffer.Buffer()
  for index in 0..<way_count {
    let way = pbf_bench_field(1, (100000 + index).to_uint64()) +
      pbf_bench_message(2, pbf_bench_varint(1UL)) +
      pbf_bench_message(3, pbf_bench_varint(2UL)) +
      pbf_bench_message(8, pbf_bench_varint(2UL) + pbf_bench_varint(2UL))
    ways.write_bytesview(pbf_bench_message(3, way))
  }
  pbf_bench_message(1, strings) +
  pbf_bench_message(2, pbf_bench_message(2, dense) + ways.to_bytes())
}

///|
test "generated dense and ways PBF hot path samples" {
  let node_count = 5000
  let way_count = 500
  let block = pbf_bench_mixed_block(node_count, way_count)
  let compressed_blob = pbf_bench_field(2, block.length().to_uint64()) +
    pbf_bench_message(3, pbf_bench_zlib_store(block))
  let data = pbf_bench_frame(b"OSMHeader", pbf_bench_message(1, b"")) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, block)) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, block)) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, block)) +
    pbf_bench_frame(b"OSMData", pbf_bench_message(1, block))
  let packed = @buffer.Buffer()
  for index in 0..<500000 {
    packed.write_bytesview(pbf_bench_varint((index % 31).to_uint64()))
  }
  let packed_field = pbf_bench_message(1, packed.to_bytes())
  let packed_samples : Array[Double] = []
  for _ in 0..<5 {
    let proto = Proto::new(packed_field[:])
    let (_, wire) = proto.field()
    let values : Array[UInt64] = []
    let start = @bench.monotonic_clock_start()
    proto.repeated(wire, values)
    packed_samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_eq(values.length(), 500000)
  }
  let decompression_samples : Array[Double] = []
  let string_table_samples : Array[Double] = []
  let entity_samples : Array[Double] = []
  for _ in 0..<5 {
    let start = @bench.monotonic_clock_start()
    assert_eq(parse_blob(compressed_blob[:]).length(), block.length())
    decompression_samples.push(@bench.monotonic_clock_end(start) / 1000.0)

    let start = @bench.monotonic_clock_start()
    assert_eq(
      parse_primitive_block(block[:], EntityBits::nothing(), false).len(),
      0,
    )
    string_table_samples.push(@bench.monotonic_clock_end(start) / 1000.0)

    let start = @bench.monotonic_clock_start()
    let parsed = parse_primitive_block(block[:], EntityBits::all(), false)
    entity_samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_eq(parsed.nodes().length(), node_count)
    assert_eq(parsed.ways().length(), way_count)
    assert_eq(parsed.nodes()[node_count - 1].tags.size(), 0)
  }
  let full_samples : Array[Double] = []
  let mut copied_bytes = 0L
  let mut read_calls = 0
  for _ in 0..<5 {
    let source : PbfBenchmarkSource = {
      bytes: data,
      offset: 0,
      copied_bytes: 0L,
      read_calls: 0,
    }
    let reader = Reader::new(source)
    let mut nodes = 0
    let mut ways = 0
    let start = @bench.monotonic_clock_start()
    while reader.read() is Some(buffer) {
      nodes += buffer.nodes().length()
      ways += buffer.ways().length()
    }
    full_samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    copied_bytes = source.copied_bytes
    read_calls = source.read_calls
    assert_eq(nodes, node_count * 4)
    assert_eq(ways, way_count * 4)
  }
  packed_samples.sort()
  decompression_samples.sort()
  string_table_samples.sort()
  entity_samples.sort()
  full_samples.sort()
  println(
    "packed 500000 varints ms \{Repr(packed_samples)}; zlib bytes \{compressed_blob.length()}, decompression ms \{Repr(decompression_samples)}; string table scan ms \{Repr(string_table_samples)}; one block 5000 dense nodes + 500 ways ms \{Repr(entity_samples)}; four-block stream bytes \{data.length()}, source copied bytes \{copied_bytes}, source read calls \{read_calls}, full Reader ms \{Repr(full_samples)}; empty dense nodes per block \{node_count}; process peak resident bytes \{@sys.peak_resident_memory_bytes()}",
  )
}
