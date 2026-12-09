// MoonRoute infrastructure, no OSRM source.

///|
const XML_BUFFER_SIZE : Int32 = 2048

///|
priv struct XmlEntity {
  kind : ItemType
  attributes : Array[@xml.Attribute]
  tags : Array[Tag]
  nodes : Array[NodeRef]
  members : Array[RelationMember]
}

///|
priv struct XmlState {
  header : Header
  entities : EntityBits
  read_meta : Bool
  mut depth : Int32
  mut header_ready : Bool
  mut active : XmlEntity?
  mut output : Buffer
}

///|
priv struct XmlStream {
  input : Input
  parser : @xml.Parser
  state : XmlState
  mut chunk : BytesView
  mut finished : Bool
}

///|
fn XmlStream::open(
  input : Input,
  entities : EntityBits,
  read_meta : Bool,
) -> XmlStream raise {
  let state : XmlState = {
    header: { values: {}, bounds: Box::new(), },
    entities,
    read_meta,
    depth: 0,
    header_ready: false,
    active: None,
    output: Buffer::new(),
  }
  let parser = @xml.Parser::new({
    start_element: (name, attrs) => state.start_element(name, attrs),
    end_element: name => state.end_element(name),
    character_data: _ => (),
  })
  let stream : XmlStream = {
    input,
    parser,
    state,
    chunk: b""[:],
    finished: false,
  }
  while !state.header_ready && !stream.finished {
    stream.advance()
  }
  stream
}

///|
fn XmlStream::header(self : XmlStream) -> Header {
  self.state.header
}

///|
fn XmlStream::advance(self : XmlStream) -> Unit raise {
  if self.chunk.is_empty() {
    match self.input.take(8192) {
      Some(chunk) => self.chunk = chunk
      None => {
        self.parser.finish() catch {
          error => raise OsmError(error.to_string())
        }
        self.finished = true
        return
      }
    }
  }
  // Feed at most one possible markup terminator at a time so that a single
  // callback can complete the header or fill the last slot in the buffer.
  let mut end = 0
  while end < self.chunk.length() {
    end += 1
    if self.chunk[end - 1] == b'>' {
      break
    }
  }
  let portion = self.chunk[:end]
  self.chunk = self.chunk[end:]
  self.parser.feed(portion) catch {
    @xml.XmlError(_, ..) as error => raise OsmError(error.to_string())
    OsmError(message) => {
      let line = self.parser.line()
      let column = self.parser.column()
      raise OsmError("\{message} at line \{line} column \{column}")
    }
    error => raise error
  }
}

///|
fn XmlStream::read(self : XmlStream) -> Buffer? raise {
  while !self.finished && self.state.output.len() < XML_BUFFER_SIZE {
    self.advance()
  }
  let output = self.state.output
  if output.len() == 0 {
    return None
  }
  self.state.output = Buffer::new()
  Some(output)
}

///|
fn XmlState::start_element(
  self : XmlState,
  name : String,
  attrs : Array[@xml.Attribute],
) -> Unit raise OsmError {
  self.depth += 1
  match self.depth {
    1 => {
      if name != "osm" {
        raise OsmError("expected osm root element")
      }
      for key in ["generator", "version"] {
        if xml_attr(attrs, key) is Some(value) {
          self.header.values[key] = value
        }
      }
    }
    2 => {
      let kind = match name {
        "node" => ItemType::Node
        "way" => ItemType::Way
        "relation" => ItemType::Relation
        _ => ItemType::Undefined
      }
      if kind is Undefined {
        if name == "bounds" || name == "bound" {
          self.header.bounds.extend_box(xml_bounds(name, attrs))
        }
      } else {
        self.header_ready = true
        if self.entities.contains(kind) {
          self.active = Some({
            kind,
            attributes: attrs,
            tags: [],
            nodes: [],
            members: [],
          })
        }
      }
    }
    3 =>
      if self.active is Some(entity) {
        match name {
          "tag" => {
            let key = xml_limited(xml_required(attrs, "k"), "tag key")
            let value = xml_limited(xml_required(attrs, "v"), "tag value")
            entity.tags.push({ key, value, })
          }
          "nd" if entity.kind is Way =>
            entity.nodes.push(
              NodeRef::new(
                ref=xml_ref(attrs, "ref"),
                location=xml_location(attrs),
              ),
            )
          "member" if entity.kind is Relation => {
            let member_type = match xml_required(attrs, "type") {
              "node" => ItemType::Node
              "way" => ItemType::Way
              "relation" => ItemType::Relation
              _ => raise OsmError("invalid relation member type")
            }
            let role = xml_limited(
              xml_attr(attrs, "role").unwrap_or(""),
              "role",
            )
            entity.members.push({
              ref: xml_ref(attrs, "ref"),
              member_type,
              role,
            })
          }
          _ => ()
        }
      }
    _ => ()
  }
}

///|
fn XmlState::end_element(
  self : XmlState,
  _name : String,
) -> Unit raise OsmError {
  if self.depth == 2 && self.active is Some(entity) {
    let attrs = entity.attributes
    let meta = xml_metadata(attrs, self.read_meta)
    let id = xml_ref(attrs, "id")
    let tags : TagList = { values: entity.tags, }
    match entity.kind {
      Node => push_node(self.output, id, meta, tags, xml_location(attrs))
      Way => push_way(self.output, id, meta, tags, entity.nodes)
      Relation => push_relation(self.output, id, meta, tags, entity.members)
      _ => ()
    }
    self.active = None
  } else if self.depth == 1 {
    self.header_ready = true
  }
  self.depth -= 1
}

///|
fn xml_attr(attrs : Array[@xml.Attribute], name : String) -> String? {
  for attribute in attrs {
    if attribute.name == name {
      return Some(attribute.value)
    }
  }
  None
}

///|
fn xml_required(
  attrs : Array[@xml.Attribute],
  name : String,
) -> String raise OsmError {
  guard xml_attr(attrs, name) is Some(value) else {
    raise OsmError("missing \{name} attribute")
  }
  value
}

///|
fn xml_limited(value : String, name : String) -> String raise OsmError {
  if value.length() > 1024 || @utf8.encode(value).length() > 1024 {
    raise OsmError("\{name} exceeds 1024 bytes")
  }
  value
}

///|
fn xml_ref(attrs : Array[@xml.Attribute], key : String) -> Int64 raise OsmError {
  let value = xml_required(attrs, key)
  xml_integer(value, key)
}

///|
fn xml_integer(value : String, name : String) -> Int64 raise OsmError {
  @string.parse_int64(value[:]) catch {
    _ => raise OsmError("invalid \{name} attribute")
  }
}

///|
fn xml_metadata(
  attrs : Array[@xml.Attribute],
  read_meta : Bool,
) -> Metadata raise OsmError {
  let meta = Metadata::new()
  for attribute in attrs {
    let value = attribute.value
    match attribute.name {
      "visible" =>
        meta.visible = match value {
          "true" | "1" => true
          "false" | "0" => false
          _ => raise OsmError("invalid visible attribute")
        }
      "version" if read_meta =>
        meta.version = @string.parse_uint(value[:]) catch {
          _ => raise OsmError("invalid version attribute")
        }
      "timestamp" if read_meta => meta.timestamp = parse_utc(value)
      "uid" if read_meta =>
        meta.uid = @string.parse_int(value[:]) catch {
          _ => raise OsmError("invalid uid attribute")
        }
      "changeset" if read_meta =>
        meta.changeset = xml_integer(value, "changeset")
      "user" if read_meta => meta.user = xml_limited(value, "user")
      _ => ()
    }
  }
  meta
}

///|
fn xml_location(attrs : Array[@xml.Attribute]) -> Location raise OsmError {
  let lon = xml_attr(attrs, "lon").map(value => parse_coordinate(value[:]))
  let lat = xml_attr(attrs, "lat").map(value => parse_coordinate(value[:]))
  match (lon, lat) {
    (Some(x), Some(y)) => { x, y, }
    _ => Location::undefined()
  }
}

///|
fn xml_bounds(
  name : String,
  attrs : Array[@xml.Attribute],
) -> Box raise OsmError {
  if name == "bound" {
    let value = xml_required(attrs, "box")
    guard value.split(",").collect() is [min_lat, min_lon, max_lat, max_lon] else {
      raise OsmError("invalid bound box")
    }
    return {
      bottom_left: {
        x: parse_coordinate(min_lon),
        y: parse_coordinate(min_lat),
      },
      top_right: { x: parse_coordinate(max_lon), y: parse_coordinate(max_lat), },
    }
  }
  let min_lon = xml_required(attrs, "minlon")
  let min_lat = xml_required(attrs, "minlat")
  let max_lon = xml_required(attrs, "maxlon")
  let max_lat = xml_required(attrs, "maxlat")
  {
    bottom_left: {
      x: parse_coordinate(min_lon[:]),
      y: parse_coordinate(min_lat[:]),
    },
    top_right: {
      x: parse_coordinate(max_lon[:]),
      y: parse_coordinate(max_lat[:]),
    },
  }
}

///|
fn parse_coordinate(text : StringView) -> Int32 raise OsmError {
  let mut value = 0L
  let mut places = 0
  let mut first = 0
  let mut negative = false
  let mut decimal = false
  let mut has_digit = false
  let mut round_up = false
  if text.length() > 0 {
    match text[0] {
      45 => {
        first = 1
        negative = true
      }
      43 => first = 1
      _ => ()
    }
  }
  for i in first..<text.length() {
    let unit = text[i]
    if unit == 46 && !decimal {
      decimal = true
      continue
    }
    if unit < 48 || unit > 57 {
      raise OsmError("invalid decimal coordinate")
    }
    has_digit = true
    let digit = (unit.to_int() - 48).to_int64()
    if !decimal {
      value = value * 10L + digit
      if value > 214L {
        raise OsmError("coordinate exceeds the fixed-point range")
      }
    } else {
      if places < 7 {
        value = value * 10L + digit
      } else if places == 7 {
        round_up = digit >= 5L
      }
      places += 1
    }
  }
  if !has_digit {
    raise OsmError("invalid decimal coordinate")
  }
  for _ in places..<7 {
    value *= 10L
  }
  if round_up {
    value += 1L
  }
  narrow_coordinate(if negative { -value } else { value })
}
