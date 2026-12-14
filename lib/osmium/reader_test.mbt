// MoonRoute infrastructure, no OSRM source.

///|
struct ByteAtATime {
  data : Bytes
  mut offset : Int32
}

///|
impl @osmium.ByteSource for ByteAtATime with fn read(self, _max) {
  if self.offset == self.data.length() {
    return None
  }
  let start = self.offset
  self.offset += 1
  Some(self.data[start:self.offset].to_owned())
}

///|
test "short byte source chunks and repeated reads preserve object order" {
  for data in [sample_map, pbf_multiple] {
    let read_ids = (source : &@osmium.ByteSource) => {
      let reader = @osmium.Reader::new(source)
      let ids = []
      while reader.read() is Some(buffer) {
        for item in buffer.iter() {
          ids.push(item.id())
        }
      }
      ids
    }
    let expected = read_ids(@osmium.BytesSource::new(data))
    assert_eq(read_ids(ByteAtATime::{ data, offset: 0, }), expected)
    assert_eq(read_ids(@osmium.BytesSource::new(data)), expected)
  }
}

///|
suberror SourceFailure {
  SourceFailure
}

///|
struct FailingSource {}

///|
impl @osmium.ByteSource for FailingSource with fn read(_self, _max) {
  raise SourceFailure
}

///|
test "byte source errors retain their original type" {
  try @osmium.Reader::new(FailingSource::{ }) catch {
    SourceFailure => ()
    error => raise error
  } noraise {
    _ => fail("expected byte source error")
  }
}

///|
test "format detection uses file suffix then file bytes" {
  assert_eq(@osmium.detect_format("x.osm", b""[:]), @osmium.Xml)
  assert_eq(@osmium.detect_format("x.xml", b""[:]), @osmium.Xml)
  assert_eq(@osmium.detect_format("x.osm.pbf", b""[:]), @osmium.Pbf)
  assert_eq(@osmium.detect_format("x.pbf", b""[:]), @osmium.Pbf)
  assert_eq(@osmium.detect_format("x", b"\xef\xbb\xbf \n<osm"[:]), @osmium.Xml)
  assert_eq(@osmium.detect_format("", pbf_header[:4]), @osmium.Pbf)
  for bytes in [b"\x1f\x8b", b"BZh", b"abc", b""] {
    try @osmium.detect_format("", bytes[:]) catch {
      @osmium.OsmError(message) => assert_true(message.length() > 0)
    } noraise {
      _ => fail("expected format error")
    }
  }
}

///|
test "header-only reads do not decode data" {
  let reader = @osmium.Reader::new(@osmium.BytesSource::new(pbf_header))
  assert_eq(
    reader.header().get("osmosis_replication_timestamp"),
    "2020-02-29T00:00:01Z",
  )
  assert_eq(
    reader.header().get("osmosis_replication_base_url"),
    "example.invalid/replication",
  )
  assert_eq(reader.header().get("absent", default="unknown"), "unknown")
  assert_true(reader.read() is None)
  let xml = @osmium.Reader::new(
    @osmium.BytesSource::new(b"<osm generator=\"sample\"><node id=\"bad\"/>"),
    entities=@osmium.EntityBits::nothing(),
  )
  assert_eq(xml.header().get("generator"), "sample")
  assert_true(xml.read() is None)
}

///|
test "xml yields full nonempty buffers in source order" {
  let xml = StringBuilder()
  xml.write_string("<osm>")
  for id in 0..<2051 {
    xml.write_string("<node id=\"\{id}\"/>")
  }
  xml.write_string("</osm>")
  let reader = @osmium.Reader::new(
    @osmium.BytesSource::new(@utf8.encode(xml.to_string())),
  )
  let first = reader.read().unwrap()
  let second = reader.read().unwrap()
  assert_eq(first.len(), 2048)
  assert_eq(second.len(), 3)
  assert_true(reader.read() is None)
  for i in 0..<first.len() {
    assert_eq(first.get(i).id(), i.to_int64())
  }
  for i in 0..<second.len() {
    assert_eq(second.get(i).id(), (2048 + i).to_int64())
  }
}

///|
test "xml reports malformed markup and invalid decimal attributes with positions" {
  for
    bytes in [
      b"<osm><node id=\"1\"></osm>", b"<osm>\n<node id=\"1\" lat=\"1e2\" lon=\"5\"/></osm>",
    ] {
    let run = () => {
      let reader = @osmium.Reader::new(@osmium.BytesSource::new(bytes))
      ignore(reader.read())
    }
    try run() catch {
      @osmium.OsmError(message) => {
        assert_true(message.contains("line"))
        assert_true(message.contains("column"))
      }
      error => raise error
    } noraise {
      _ => fail("expected malformed XML error")
    }
  }
}

///|
test "protobuf metadata and entity filtering retain visibility and skip empty outputs" {
  let reader = @osmium.Reader::new(
    @osmium.BytesSource::new(pbf_multiple),
    entities=@osmium.EntityBits::node().union(@osmium.EntityBits::relation()),
    read_meta=false,
  )
  let node = reader.read().unwrap().nodes()[0]
  assert_eq(node.version, 0U)
  assert_eq(node.timestamp, 0L)
  assert_eq(node.uid, 0)
  assert_eq(node.changeset, 0L)
  assert_eq(node.user, "")
  assert_false(node.visible)
  assert_false(reader.read().unwrap().nodes()[1].visible)
  assert_eq(reader.read().unwrap().relations()[0].id, 9L)
  assert_true(reader.read() is None)
}

///|
test "relation pre-read preserves interleaved relation blocks and reports errors in order" {
  // Start each group at its first OSMData frame, leaving one file header.
  let start = pbf_header.length()
  let nodes = pbf_node[start:].to_owned()
  let relation = pbf_relation[start:].to_owned()
  let tail = pbf_multiple[start:].to_owned()
  let valid = pbf_header + relation + nodes + tail + relation
  let broken = valid + b"\x00\x00"
  for workers in [1U, 2U, 4U] {
    let ids = []
    let error = try {
      @osmium.for_each_relation_buffer(
        ByteAtATime::{ data: broken, offset: 0, },
        workers~,
        read_meta=false,
        buffer => {
          for item in buffer.iter() {
            ids.push(item.id())
          }
        },
      )
      None
    } catch {
      @osmium.OsmError(message) => Some(message)
      error => raise error
    }
    let expected = []
    let reader = @osmium.Reader::new(
      @osmium.BytesSource::new(valid),
      entities=@osmium.EntityBits::relation(),
      read_meta=false,
    )
    while reader.read() is Some(buffer) {
      for item in buffer.iter() {
        expected.push(item.id())
      }
    }
    assert_eq(expected.length(), 3)
    assert_eq(ids, expected)
    guard error is Some(message) else {
      fail("expected a truncated PBF header")
    }
    assert_true(message.has_suffix("truncated input"), msg=message)
  }
}

///|
fn encode_varint(value : UInt64) -> Bytes {
  let out = @buffer.Buffer()
  let mut value = value
  while value >= 128UL {
    out.write_byte(((value & 127UL) | 128UL).to_byte())
    value = value >> 7
  }
  out.write_byte(value.to_byte())
  out.to_bytes()
}

///|
fn encode_field(field : Int32, value : UInt64) -> Bytes {
  encode_varint((field * 8).to_uint64()) + encode_varint(value)
}

///|
fn encode_message(field : Int32, payload : Bytes) -> Bytes {
  encode_varint((field * 8 + 2).to_uint64()) +
  encode_varint(payload.length().to_uint64()) +
  payload
}

///|
fn encode_frame(kind : Bytes, blob : Bytes, size? : UInt64) -> Bytes {
  let size = size.unwrap_or(blob.length().to_uint64())
  let header = encode_message(1, kind) + encode_field(3, size)
  Bytes::makei(4, i => (header.length() >> (8 * (3 - i))).to_byte()) +
  header +
  blob
}

///|
test "protobuf rejects corrupt header and data blocks" {
  let unknown_feature = encode_frame(
    b"OSMHeader",
    encode_message(1, encode_message(4, b"UnknownFeature")),
  )
  let table = encode_message(1, encode_message(1, b""))
  let node = encode_field(1, 2UL) +
    encode_field(2, 9UL) +
    encode_field(3, 0UL) +
    encode_field(8, 0UL) +
    encode_field(9, 0UL)
  let bad_index = pbf_header +
    encode_frame(
      b"OSMData",
      encode_message(1, table + encode_message(2, encode_message(1, node))),
    )
  let bad_dense = pbf_header +
    encode_frame(
      b"OSMData",
      encode_message(
        1,
        table + encode_message(2, encode_message(2, encode_field(1, 2UL))),
      ),
    )
  let wrong_size = encode_frame(
    b"OSMHeader",
    encode_field(2, 1UL) +
    encode_message(3, b"\x78\x9c\x03\x00\x00\x00\x00\x01"),
  )
  let oversized = encode_frame(b"OSMHeader", b"", size=33554433UL)
  let truncated = pbf_node[:pbf_node.length() - 1].to_owned()
  for
    (bytes, detail) in [
      (unknown_feature, "unknown required feature"),
      (bad_index, "string table index"),
      (bad_dense, "DenseNodes coordinate arrays"),
      (wrong_size, "raw_size mismatch"),
      (oversized, "Blob size"),
      (truncated, "truncated input"),
    ] {
    let run = () => {
      let reader = @osmium.Reader::new(@osmium.BytesSource::new(bytes))
      ignore(reader.read())
    }
    try run() catch {
      @osmium.OsmError(message) => {
        assert_true(message.contains("PBF block"))
        assert_true(message.contains(detail), msg=message)
      }
      error => raise error
    } noraise {
      _ => fail("expected malformed protobuf error")
    }
  }
}

///|
test "xml detection recognizes a byte order mark before whitespace" {
  let source = ByteAtATime::{ data: b"\xef\xbb\xbf \n<osm/>", offset: 0, }
  let reader = @osmium.Reader::new(source)
  assert_true(reader.read() is None)
}

///|
test "xml bounds after objects are recorded while streaming" {
  let source = @osmium.BytesSource::new(
    b"<osm><node id=\"1\" lat=\"1\" lon=\"1\"/><bounds minlat=\"-2\" minlon=\"-3\" maxlat=\"3\" maxlon=\"4\"/></osm>",
  )
  let reader = @osmium.Reader::new(source, format=@osmium.Xml)
  let header = reader.header()
  let buffer = reader.read().unwrap()
  assert_eq(buffer.nodes().length(), 1)
  assert_true(reader.read() is None)
  assert_eq(header.box().bottom_left.x, -30000000)
  assert_eq(header.box().top_right.y, 30000000)
}
