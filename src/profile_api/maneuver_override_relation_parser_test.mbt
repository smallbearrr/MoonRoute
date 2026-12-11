// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/maneuver_override_relation_parser.hpp, src/extractor/maneuver_override_relation_parser.cpp

///|
fn maneuver_relation(
  tags : Array[@osmium.Tag],
  members : Array[@osmium.RelationMember],
) -> @osmium.Relation {
  {
    id: 1L,
    version: 1U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: @osmium.TagList::new(values=tags),
    members,
  }
}

///|
test "maneuver relations preserve via way order and prefer the British tag" {
  let relation = maneuver_relation(
    [
      { key: "type", value: "route", },
      { key: "type", value: "manoeuvre", },
      { key: "maneuver", value: "turn", },
      { key: "manoeuvre", value: "", },
      { key: "direction", value: "slight_right", },
    ],
    [
      @osmium.RelationMember::new(ref=50L, member_type=Node, role="from"),
      @osmium.RelationMember::new(ref=10L, member_type=Way, role="from"),
      @osmium.RelationMember::new(ref=40L, member_type=Way, role="via"),
      @osmium.RelationMember::new(ref=20L, member_type=Node, role="via"),
      @osmium.RelationMember::new(ref=30L, member_type=Way, role="via"),
      @osmium.RelationMember::new(ref=60L, member_type=Way, role="to"),
    ],
  )
  let parser = @profile_api.ManeuverOverrideRelationParser::new()
  guard parser.try_parse(relation) is Some(result) else {
    fail("expected a maneuver override")
  }
  guard result.turn_path is @model.AsWayPath(path) else {
    fail("expected a via-way path")
  }
  assert_eq(result.maneuver, "")
  assert_eq(result.direction, "slight_right")
  assert_eq(result.via_node.value(), 20UL)
  assert_eq(path.from.value(), 10UL)
  assert_eq(path.via.map(id => id.value()), [40UL, 30UL])
  assert_eq(path.to.value(), 60UL)
}

///|
test "maneuver relations require unique from, to, and via node members" {
  let tags : Array[@osmium.Tag] = [{ key: "type", value: "maneuver", }]
  let from = @osmium.RelationMember::new(ref=10L, member_type=Way, role="from")
  let via = @osmium.RelationMember::new(ref=-2L, member_type=Node, role="via")
  let to = @osmium.RelationMember::new(ref=30L, member_type=Way, role="to")
  let via_way = @osmium.RelationMember::new(
    ref=40L,
    member_type=Way,
    role="via",
  )
  let parser = @profile_api.ManeuverOverrideRelationParser::new()
  guard parser.try_parse(maneuver_relation(tags, [from, via, to]))
    is Some(result) else {
    fail("expected a maneuver override")
  }
  guard result.turn_path is @model.AsNodePath(path) else {
    fail("expected a via-node path")
  }
  assert_eq(path.via.value(), (-2L).reinterpret_as_uint64())
  assert_eq(result.direction, "")
  assert_eq(result.maneuver, "")
  for
    members in [
      [via, to],
      [from, via],
      [from, via_way, to],
      [from, via, to, from],
      [from, via, to, to],
      [from, via, to, via],
    ] {
    assert_true(parser.try_parse(maneuver_relation(tags, members)) is None)
  }
  assert_true(parser.try_parse(maneuver_relation([], [from, via, to])) is None)
}
