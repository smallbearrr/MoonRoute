// MoonRoute infrastructure, no OSRM source.

///|
test "location coordinates use fixed point rounding" {
  assert_eq(Location::new(lon=1.23456785, lat=-1.23456785).x, 12345679)
  assert_eq(Location::new(lon=1.23456785, lat=-1.23456785).y, -12345679)
  assert_true(Location::new(lon=180.0, lat=-90.0).valid())
  assert_false(Location::new(lon=180.0000001, lat=0.0).valid())
  assert_false(Location::undefined().is_defined())
  assert_false(Location::undefined().valid())
}

///|
test "box extends only defined locations" {
  let bounds = Box::new()
  bounds.extend_location(Location::undefined())
  assert_false(bounds.valid())
  bounds.extend_location(Location::new(lon=2.0, lat=3.0))
  bounds.extend_location(Location::new(lon=-1.0, lat=4.0))
  assert_true(bounds.contains(Location::new(lon=2.0, lat=3.0)))
  assert_eq(bounds.bottom_left.x, -10000000)
  assert_eq(bounds.top_right.y, 40000000)
}

///|
test "tag filtering follows first matching rule" {
  let tags = TagList::new(values=[
    Tag::{ key: "type", value: "restriction", },
    Tag::{ key: "restriction", value: "no_left_turn", },
  ])
  let key_filter = KeyFilter::new(false)
  key_filter.add(true, "restriction")
  assert_true(match_any_of(tags, key_filter))
  assert_true(match_none_of(tags, KeyValueFilter::new(false)))
  let filter = TagsFilter::new(false)
  filter.add_rule(false, TagMatcher::key("type"))
  filter.add_rule(true, TagMatcher::key_value("type", "restriction"))
  assert_false(match_any_of(tags, filter))
  assert_eq(key_filter.filter_tags(tags).length(), 1)
}

///|
test "node locations populate way references" {
  let source = Buffer::new()
  let _ = source.add_node(id=-7L, location=Location::new(lon=12.0, lat=13.0))
  let _ = source.add_way(id=5L, nodes=[
    NodeRef::{ ref: -7L, location: Location::undefined(), },
  ])
  let index = LocationIndex::new()
  let handler = NodeLocationsForWays::new(index)
  apply(source, handler)
  let target = Buffer::new()
  let _ = target.add_way(id=6L, nodes=[
    NodeRef::{ ref: -7L, location: Location::undefined(), },
  ])
  apply(target, handler)
  assert_true(target.ways()[0].nodes[0].location.valid())
}

///|
test "location index resolves signed unsorted IDs and keeps the latest position" {
  let index = LocationIndex::new()
  let older = Location::new(lon=12.0, lat=13.0)
  let latest = Location::new(lon=-12.0, lat=-13.0)
  index.set(10L, older)
  index.set(-9223372036854775808L, latest)
  index.set(9223372036854775807L, older)
  index.set(10L, latest)
  assert_true(index.get(10L) == latest)
  assert_true(index.get(-9223372036854775808L) == latest)
  assert_true(index.get(9223372036854775807L) == older)
  assert_false(index.get_noexcept(-10L).is_defined())
  index.set(10L, older)
  assert_true(index.get(10L) == older)
}

///|
test "way closure and area identifiers use references" {
  let way = Way::{
    id: 10L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    nodes: [
      NodeRef::{ ref: 2L, location: Location::new(lon=1.0, lat=1.0), },
      NodeRef::{ ref: 2L, location: Location::new(lon=1.0, lat=1.0), },
    ],
  }
  assert_true(way.ends_have_same_id())
  assert_true(way.is_closed())
  let area = Area::{
    id: 20L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    rings: [],
  }
  assert_true(area.from_way())
  assert_eq(area.orig_id(), 10L)
}

///|
test "xml streams preserve metadata and tags" {
  let source = BytesSource::new(
    b"<osm generator=\"sample\" version=\"0.6\"><node id=\"7\" lat=\"-1.25000005\" lon=\"2.5\" version=\"3\"><tag k=\"name\" v=\"A\"/></node><way id=\"8\"><nd ref=\"7\" lon=\"2\" lat=\"3\"/></way><relation id=\"9\"><member type=\"way\" ref=\"8\"/></relation></osm>",
  )
  let reader = Reader::new(source, format=Xml)
  assert_eq(reader.header().get("generator"), "sample")
  let buffer = reader.read().unwrap()
  assert_eq(buffer.len(), 3)
  assert_eq(buffer.nodes()[0].location.y, -12500001)
  assert_eq(buffer.nodes()[0].tags.get_value_by_key("name"), Some("A"))
  assert_eq(buffer.ways()[0].nodes[0].ref, 7L)
  assert_eq(buffer.ways()[0].nodes[0].location.x, 20000000)
  assert_eq(buffer.relations()[0].members[0].ref, 8L)
  assert_true(reader.read() is None)
}

///|
test "xml entity masks filter objects at read time" {
  let source = BytesSource::new(
    b"<osm><node id=\"1\" lat=\"1\" lon=\"1\"/><way id=\"2\"/></osm>",
  )
  let reader = Reader::new(source, format=Xml, entities=EntityBits::way())
  let buffer = reader.read().unwrap()
  assert_eq(buffer.len(), 1)
  assert_eq(buffer.ways()[0].id, 2L)
}

///|
test "xml metadata can be disabled" {
  let source = BytesSource::new(
    b"<osm><node id=\"1\" lat=\"1\" lon=\"1\" version=\"5\" uid=\"9\" changeset=\"11\" user=\"name\" timestamp=\"2020-01-02T03:04:05Z\"/></osm>",
  )
  let reader = Reader::new(source, format=Xml, read_meta=false)
  let node = reader.read().unwrap().nodes()[0]
  assert_eq(node.version, 0U)
  assert_eq(node.uid, 0)
  assert_eq(node.changeset, 0L)
  assert_eq(node.user, "")
  assert_eq(node.timestamp, 0L)
}

///|
test "protobuf node and header decode" {
  let source = BytesSource::new(pbf_node)
  let reader = Reader::new(source)
  assert_eq(reader.header().get("generator"), "fixture generator")
  assert_eq(reader.header().get("osmosis_replication_sequence_number"), "149")
  let bounds = reader.header().box()
  assert_true(bounds.valid())
  let node = reader.read().unwrap().nodes()[0]
  assert_eq(node.id, -1L)
  assert_eq(node.version, 7U)
  assert_false(node.visible)
  assert_eq(node.location.x, 88)
  assert_eq(node.location.y, -99)
  assert_eq(node.tags.get_value_by_key("name"), Some("Cafe"))
  assert_true(reader.read() is None)
}

///|
test "protobuf dense node arrays decode with compression" {
  let reader = Reader::new(BytesSource::new(pbf_dense))
  let nodes = reader.read().unwrap().nodes()
  assert_eq(nodes.length(), 2)
  assert_eq(nodes[0].id, 5L)
  assert_eq(nodes[0].version, 3U)
  assert_eq(nodes[0].timestamp, 1000L)
  assert_eq(nodes[0].changeset, 50L)
  assert_eq(nodes[0].uid, 8)
  assert_eq(nodes[0].user, "Ada")
  assert_true(nodes[0].visible)
  assert_eq(nodes[0].tags.get_value_by_key("name"), Some("Cafe"))
  assert_eq(nodes[1].tags.size(), 0)
  assert_eq(nodes[1].id, 2L)
  assert_false(nodes[1].visible)
}

///|
test "protobuf ways and relations decode" {
  let way_reader = Reader::new(BytesSource::new(pbf_way))
  let way = way_reader.read().unwrap().ways()[0]
  assert_eq(way.id, 8L)
  assert_eq(way.nodes.map(node => node.ref), [-1L, 5L, 2L])
  let relation_reader = Reader::new(BytesSource::new(pbf_relation))
  let relation = relation_reader.read().unwrap().relations()[0]
  assert_eq(relation.members.length(), 3)
  assert_eq(relation.members[0].ref, 8L)
  assert_true(relation.members[0].member_type is Way)
  assert_eq(relation.members[1].role, "via")
  assert_eq(relation.members[2].ref, 10L)
}

///|
test "protobuf offsets and multiple blocks are handled" {
  let offset_reader = Reader::new(BytesSource::new(pbf_offset))
  let shifted = offset_reader.read().unwrap().nodes()[0]
  assert_eq(shifted.location.x, 66)
  assert_eq(shifted.location.y, -74)
  let reader = Reader::new(BytesSource::new(pbf_multiple))
  assert_eq(reader.read().unwrap().nodes().length(), 1)
  assert_eq(reader.read().unwrap().nodes().length(), 2)
  assert_eq(reader.read().unwrap().ways().length(), 1)
  assert_eq(reader.read().unwrap().relations().length(), 1)
  assert_true(reader.read() is None)
}

///|
test "xml uses embedded fixture and supports legacy bounds" {
  let reader = Reader::new(BytesSource::new(sample_map), format=Xml)
  let header = reader.header()
  assert_eq(header.get("version"), "0.6")
  assert_true(header.box().valid())
  let buffer = reader.read().unwrap()
  assert_eq(buffer.len(), 3)
  assert_eq(buffer.nodes()[0].visible, false)
  assert_eq(buffer.nodes()[0].timestamp, 1577934245L)
  assert_eq(buffer.nodes()[0].tags.get_value_by_key("name"), Some("A & B"))
  let legacy = BytesSource::new(b"<osm><bound box=\"-2,-3,3,4\"/></osm>")
  let legacy_header = Reader::new(legacy, format=Xml).header()
  assert_eq(legacy_header.box().bottom_left.x, -30000000)
}

///|
test "location errors carry the required message" {
  for
    location in [
      Location::undefined(),
      Location::new(lon=180.0000001, lat=0.0),
      Location::new(lon=0.0, lat=-90.0000001),
    ] {
    try location.lon() catch {
      InvalidLocation(message) => assert_eq(message, "invalid location")
    } noraise {
      _ => fail("expected invalid location")
    }
    try location.lat() catch {
      InvalidLocation(message) => assert_eq(message, "invalid location")
    } noraise {
      _ => fail("expected invalid location")
    }
  }
}

///|
test "node location lookup reports missing ids and supports ignoring them" {
  let source = Buffer::new()
  let _ = source.add_way(id=4L, nodes=[NodeRef::new(ref=-10L)])
  let handler = NodeLocationsForWays::new(LocationIndex::new())
  try apply(source, handler) catch {
    NotFound::NotFound(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected missing location")
  }
  handler.ignore_errors()
  apply(source, handler)
  assert_false(source.ways()[0].nodes[0].location.is_defined())
}

///|
test "node references compare by their ids" {
  let left = NodeRef::new(ref=-2L, location=Location::undefined())
  let right = NodeRef::new(ref=-2L, location=Location::new(lon=1.0, lat=2.0))
  assert_true(left == right)
  assert_true(NodeRef::new(ref=-3L) < NodeRef::new(ref=-2L))
}

///|
test "key and value rules distinguish maneuver spellings in tag order" {
  let key_values = KeyValueFilter::new(false)
  key_values.add(true, "type", "maneuver")
  key_values.add(false, "type", "maneuver")
  key_values.add(true, "type", "manoeuvre")
  let key_filter = KeyFilter::new(true)
  key_filter.add(false, "note")
  key_filter.add(true, "note")
  for spelling in ["maneuver", "manoeuvre"] {
    let tag : Tag = { key: "type", value: spelling, }
    let tags = TagList::new(values=[{ key: "note", value: "", }, tag])
    assert_true(match_any_of(tags, key_values))
    assert_eq(key_filter.filter_tags(tags)[0].value, spelling)
    assert_eq(tags.size(), 2)
    assert_true(tags.has_key("note"))
    assert_eq(tags.get_value_or("absent", "default"), "default")
  }
  let areas = Buffer::new()
  let outer = [NodeRef::new(ref=1L), NodeRef::new(ref=1L)]
  let inner = [NodeRef::new(ref=2L), NodeRef::new(ref=2L)]
  ignore(areas.add_area(id=21L, rings=[{ outer, inners: [inner], }]))
  let area = areas.areas()[0]
  assert_false(area.from_way())
  assert_eq(area.orig_id(), 10L)
  assert_eq(area.num_rings(), (1, 1))
  assert_eq(area.outer_rings()[0][0].ref, 1L)
  assert_eq(area.inner_rings(0)[0][0].ref, 2L)
}

///|
test "relation members expose reference and member kind" {
  let member = RelationMember::new(ref=18L, member_type=Way, role="via")
  assert_eq(member.ref, 18L)
  assert_true(member.member_type is Way)
  assert_eq(member.role, "via")
  member.set_ref(19L)
  assert_eq(member.ref, 19L)
}
