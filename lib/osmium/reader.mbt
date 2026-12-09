// MoonRoute infrastructure, no OSRM source.

///|
pub(open) trait ByteSource {
  fn read(Self, Int32) -> Bytes? raise
}

///|
pub struct BytesSource {
  priv bytes : Bytes
  priv mut offset : Int32
}

///|
pub fn BytesSource::new(bytes : Bytes) -> BytesSource {
  { bytes, offset: 0, }
}

///|
pub impl ByteSource for BytesSource with fn read(self, max) {
  let count = min_int(max, self.bytes.length() - self.offset)
  if count <= 0 {
    return None
  }
  let end = self.offset + count
  let result = self.bytes[self.offset:end].to_owned()
  self.offset = end
  Some(result)
}

///|
#derive(Eq, Debug)
pub(all) enum Format {
  Xml
  Pbf
}

///|
pub fn detect_format(name : String, head : BytesView) -> Format raise OsmError {
  if name.has_suffix(".osm") || name.has_suffix(".xml") {
    return Xml
  }
  if name.has_suffix(".pbf") {
    return Pbf
  }
  if head.has_prefix(b"\x1f\x8b"[:]) || head.has_prefix(b"BZh"[:]) {
    raise OsmError("unsupported file format")
  }
  let start = if head.has_prefix(b"\xef\xbb\xbf"[:]) { 3 } else { 0 }
  for i in start..<head.length() {
    match head[i] {
      b' ' | b'\t' | b'\r' | b'\n' => ()
      b'<' => return Xml
      _ => break
    }
  }
  if head.length() >= 4 &&
    head[0] == b'\x00' &&
    head[1] == b'\x00' &&
    (head[2] != b'\x00' || head[3] != b'\x00') {
    return Pbf
  }
  if head.length() >= 4 && head[:4] == b"\x00\x01\x00\x00"[:] {
    return Pbf
  }
  raise OsmError("unable to detect file format at byte 1")
}

///|
pub(all) struct EntityBits {
  bits : Int32
}

///|
pub fn EntityBits::nothing() -> EntityBits {
  { bits: 0, }
}

///|
pub fn EntityBits::node() -> EntityBits {
  { bits: 1, }
}

///|
pub fn EntityBits::way() -> EntityBits {
  { bits: 2, }
}

///|
pub fn EntityBits::relation() -> EntityBits {
  { bits: 4, }
}

///|
pub fn EntityBits::area() -> EntityBits {
  { bits: 8, }
}

///|
pub fn EntityBits::all() -> EntityBits {
  { bits: 15, }
}

///|
pub fn EntityBits::union(self : EntityBits, other : EntityBits) -> EntityBits {
  { bits: self.bits | other.bits, }
}

///|
pub fn EntityBits::contains(self : EntityBits, item_type : ItemType) -> Bool {
  let bit = match item_type {
    Node => 1
    Way => 2
    Relation => 4
    Area => 8
    _ => 0
  }
  (self.bits & bit) != 0
}

///|
pub struct Header {
  priv values : Map[String, String]
  priv bounds : Box
}

///|
pub fn Header::get(
  self : Header,
  key : String,
  default~ : String = "",
) -> String {
  self.values.get(key).unwrap_or(default)
}

///|
pub fn Header::box(self : Header) -> Box {
  self.bounds
}

///|
priv struct Input {
  source : &ByteSource
  mut pending : BytesView
}

///|
fn Input::take(self : Input, max : Int32) -> BytesView? raise {
  if self.pending.is_empty() {
    match self.source.read(max) {
      None => return None
      Some(bytes) => {
        if bytes.is_empty() || bytes.length() > max {
          raise OsmError("byte source returned a chunk outside 1..\{max}")
        }
        return Some(bytes[:])
      }
    }
  }
  let count = min_int(max, self.pending.length())
  let chunk = self.pending[:count]
  self.pending = self.pending[count:]
  Some(chunk)
}

///|
fn Input::sniff(self : Input) -> Format raise {
  let probe = @buffer.Buffer(capacity=4)
  // A PBF length starts with binary bytes. Leading XML whitespace can be
  // classified immediately without retaining an unbounded prefix.
  while probe.length() < 4 {
    match self.take(1) {
      None => break
      Some(chunk) => probe.write_bytesview(chunk)
    }
    if probe.length() == 1 {
      match probe.view()[0] {
        b'<' | b' ' | b'\t' | b'\n' | b'\r' => {
          self.pending = probe.to_bytes()[:]
          return Xml
        }
        _ => ()
      }
    }
  }
  let head = probe.to_bytes()
  self.pending = head[:]
  if head.has_prefix(b"\xef\xbb\xbf"[:]) {
    Xml
  } else {
    detect_format("", head[:])
  }
}

///|
priv enum Decoder {
  XmlDecoder(XmlStream)
  PbfDecoder(PbfStream)
}

///|
pub struct Reader {
  priv header : Header
  priv mut decoder : Decoder?
}

///|
pub fn Reader::new(
  source : &ByteSource,
  format? : Format,
  entities~ : EntityBits = EntityBits::all(),
  read_meta~ : Bool = true,
) -> Reader raise {
  let input = { source, pending: b""[:], }
  let detected = match format {
    Some(format) => format
    None => input.sniff()
  }
  let (header, decoder) = match detected {
    Xml => {
      let stream = XmlStream::open(input, entities, read_meta)
      (stream.header(), XmlDecoder(stream))
    }
    Pbf => {
      let (header, stream) = PbfStream::open(input, entities, read_meta)
      (header, PbfDecoder(stream))
    }
  }
  { header, decoder: if entities.bits == 0 { None } else { Some(decoder) }, }
}

///|
pub fn Reader::header(self : Reader) -> Header {
  self.header
}

///|
pub fn Reader::read(self : Reader) -> Buffer? raise {
  let result = match self.decoder {
    Some(XmlDecoder(stream)) => stream.read()
    Some(PbfDecoder(stream)) => stream.read()
    None => return None
  }
  if result is None {
    self.close()
  }
  result
}

///|
pub fn Reader::close(self : Reader) -> Unit {
  self.decoder = None
}
