// MoonRoute infrastructure, no OSRM source.

///|
fn test_way(
  id : Int64,
  coords : Array[(Int32, Int32)],
  first_ref~ : Int64 = 1L,
) -> Way {
  let nodes : Array[NodeRef] = []
  for index, coordinate in coords {
    let mut node_id = first_ref + index.to_int64()
    for previous in 0..<index {
      if coords[previous] == coordinate {
        node_id = first_ref + previous.to_int64()
        break
      }
    }
    nodes.push(
      NodeRef::new(ref=node_id, location=Location::{
        x: coordinate.0,
        y: coordinate.1,
      }),
    )
  }
  Way::{
    id,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    nodes,
  }
}

///|
fn test_signed_area(nodes : Array[NodeRef]) -> Int64 {
  let mut area = 0L
  for index in 0..<(nodes.length() - 1) {
    area += nodes[index].location.x.to_int64() *
      nodes[index + 1].location.y.to_int64() -
      nodes[index + 1].location.x.to_int64() *
      nodes[index].location.y.to_int64()
  }
  area
}

///|
fn assert_ring_refs(
  ring : Array[NodeRef],
  expected : Array[Int64],
  counterclockwise : Bool,
) -> Unit raise {
  let count = expected.length()
  assert_eq(ring.length(), count + 1)
  assert_eq(ring[count].ref, ring[0].ref)
  assert_true(ring[count].location == ring[0].location)
  let mut start = 0
  for i in 0..<count {
    if ring[i].ref == expected[0] {
      start = i
      break
    }
  }
  let refs = Array::makei(count, i => ring[(start + i) % count].ref)
  assert_eq(refs, expected)
  if counterclockwise {
    assert_true(test_signed_area(ring) > 0L)
  } else {
    assert_true(test_signed_area(ring) < 0L)
  }
}

///|
fn assert_area_rings(
  area : Area,
  expected : Array[(Array[Int64], Array[Array[Int64]])],
) -> Unit raise {
  let outers = area.outer_rings()
  assert_eq(outers.length(), expected.length())
  let mut inner_count = 0
  for index, (outer_refs, inner_refs) in expected {
    assert_ring_refs(outers[index], outer_refs, true)
    let inners = area.inner_rings(index)
    assert_eq(inners.length(), inner_refs.length())
    for inner_index, refs in inner_refs {
      assert_ring_refs(inners[inner_index], refs, false)
    }
    inner_count += inner_refs.length()
  }
  assert_eq(area.num_rings(), (expected.length(), inner_count))
}

///|
test "closed path becomes counterclockwise area" {
  let path = test_way(12L, [(0, 0), (0, 10), (10, 10), (10, 0), (0, 0)])
  let output = Buffer::new()
  let assembled = Assembler::new(AssemblerConfig::new()).assemble_way(
    path, output,
  )
  assert_true(assembled)
  let areas = output.areas()
  assert_eq(areas.length(), 1)
  assert_eq(areas[0].id, 24L)
  assert_area_rings(areas[0], [([1L, 4L, 3L, 2L], [])])
  assert_true(test_signed_area(areas[0].rings[0].outer) > 0L)
  let first = areas[0].rings[0].outer[0].location
  let last = areas[0].rings[0].outer[areas[0].rings[0].outer.length() - 1].location
  assert_eq(first.x, last.x)
  assert_eq(first.y, last.y)
}

///|
test "open path produces no area" {
  let path = test_way(5L, [(0, 0), (0, 10), (10, 10)])
  let output = Buffer::new()
  let assembled = Assembler::new(AssemblerConfig::new()).assemble_way(
    path, output,
  )
  assert_false(assembled)
  assert_eq(output.areas().length(), 0)
}

///|
test "path assembly removes duplicate neighbors and rejects short rings" {
  let duplicate = test_way(6L, [
    (0, 0),
    (0, 0),
    (10, 0),
    (10, 10),
    (0, 10),
    (0, 0),
  ])
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_way(duplicate, output),
  )
  assert_eq(output.areas()[0].rings[0].outer.length(), 5)
  assert_area_rings(output.areas()[0], [([1L, 3L, 4L, 5L], [])])
  let short = test_way(7L, [(0, 0), (10, 0), (0, 0)])
  let short_output = Buffer::new()
  assert_false(
    Assembler::new(AssemblerConfig::new()).assemble_way(short, short_output),
  )
  assert_eq(short_output.areas().length(), 0)
}

///|
test "invalid path locations can be rejected or ignored" {
  let path = test_way(8L, [(0, 0), (0, 10), (10, 10), (10, 0), (0, 0)])
  path.nodes[2].location = Location::undefined()
  let default_output = Buffer::new()
  let default_result = try {
    ignore(
      Assembler::new(AssemblerConfig::new()).assemble_way(path, default_output),
    )
    false
  } catch {
    InvalidLocation(_) => true
  }
  assert_true(default_result)
  assert_eq(default_output.areas().length(), 0)
  let config = AssemblerConfig::new()
  config.ignore_invalid_locations = true
  let ignored_output = Buffer::new()
  let ignored_result = Assembler::new(config).assemble_way(path, ignored_output)
  assert_true(ignored_result)
  assert_eq(ignored_output.areas().length(), 1)
  assert_area_rings(ignored_output.areas()[0], [([1L, 4L, 2L], [])])
}

///|
test "relation ring assembles with odd area identifier" {
  let path = test_way(7L, [(0, 0), (10, 0), (10, 10), (0, 10), (0, 0)])
  let relation = Relation::{
    id: 9L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=7L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  let assembled = Assembler::new(AssemblerConfig::new()).assemble_relation(
    relation,
    [path],
    output,
  )
  assert_true(assembled)
  let areas = output.areas()
  assert_eq(areas.length(), 1)
  assert_eq(areas[0].id, 19L)
  assert_eq(areas[0].num_rings(), (1, 0))
  assert_area_rings(areas[0], [([1L, 2L, 3L, 4L], [])])
  assert_true(test_signed_area(areas[0].rings[0].outer) > 0L)
}

///|
test "relation assigns a contained inner ring" {
  let outer = test_way(31L, [(0, 0), (100, 0), (100, 100), (0, 100), (0, 0)])
  let inner = test_way(
    32L,
    [(20, 20), (20, 40), (40, 40), (40, 20), (20, 20)],
    first_ref=11L,
  )
  let relation = Relation::{
    id: 10L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=31L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=32L, member_type=ItemType::Way, role="inner"),
    ],
  }
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [outer, inner],
      output,
    ),
  )
  let areas = output.areas()
  assert_eq(areas[0].num_rings(), (1, 1))
  assert_area_rings(areas[0], [([1L, 2L, 3L, 4L], [[11L, 12L, 13L, 14L]])])
  assert_true(test_signed_area(areas[0].rings[0].outer) > 0L)
  assert_true(test_signed_area(areas[0].rings[0].inners[0]) < 0L)
}

///|
test "relation joins reversed member paths and ignores unrelated roles" {
  let first = test_way(41L, [(0, 0), (10, 0)], first_ref=101L)
  let second = test_way(42L, [(10, 10), (10, 0)], first_ref=103L)
  second.nodes[1].ref = 102L
  let third = test_way(43L, [(10, 10), (0, 10), (0, 0)], first_ref=103L)
  third.nodes[2].ref = 101L
  let extra = test_way(44L, [(50, 50), (60, 60)])
  let relation = Relation::{
    id: 11L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=41L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=42L, member_type=ItemType::Way, role=""),
      RelationMember::new(ref=43L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=44L, member_type=ItemType::Way, role="label"),
    ],
  }
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [first, second, third, extra],
      output,
    ),
  )
  assert_eq(output.areas()[0].num_rings(), (1, 0))
  assert_eq(output.areas()[0].rings[0].outer.length(), 5)
  assert_area_rings(output.areas()[0], [([103L, 104L, 101L, 102L], [])])
}

///|
test "relation keeps disjoint outer rings in coordinate order" {
  let right = test_way(
    51L,
    [(20, 0), (30, 0), (30, 10), (20, 10), (20, 0)],
    first_ref=11L,
  )
  let left = test_way(52L, [(-20, 0), (-10, 0), (-10, 10), (-20, 10), (-20, 0)])
  let relation = Relation::{
    id: 12L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=51L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=52L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [right, left],
      output,
    ),
  )
  let areas = output.areas()
  assert_eq(areas[0].num_rings(), (2, 0))
  assert_area_rings(areas[0], [
    ([1L, 2L, 3L, 4L], []),
    ([11L, 12L, 13L, 14L], []),
  ])
  let mut minimum_x = areas[0].rings[0].outer[0].location.x
  for node in areas[0].rings[0].outer {
    if node.location.x < minimum_x {
      minimum_x = node.location.x
    }
  }
  assert_eq(minimum_x, -20)
}

///|
test "legacy relation uses its sole outer path tags" {
  let path = test_way(61L, [(0, 0), (10, 0), (10, 10), (0, 10), (0, 0)])
  let tagged_path = Way::{
    ..path,
    tags: TagList::new(values=[Tag::{ key: "area", value: "yes", }]),
  }
  let relation = Relation::{
    id: 13L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(values=[Tag::{ key: "type", value: "multipolygon", }]),
    members: [
      RelationMember::new(ref=61L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [tagged_path],
      output,
    ),
  )
  assert_eq(output.areas()[0].tags.get_value_by_key("area"), Some("yes"))
  assert_area_rings(output.areas()[0], [([1L, 2L, 3L, 4L], [])])
}

///|
test "relation assigns an island inside an inner ring" {
  let outer = test_way(71L, [(0, 0), (100, 0), (100, 100), (0, 100), (0, 0)])
  let inner = test_way(
    72L,
    [(20, 20), (20, 80), (80, 80), (80, 20), (20, 20)],
    first_ref=11L,
  )
  let island = test_way(
    73L,
    [(40, 40), (60, 40), (60, 60), (40, 60), (40, 40)],
    first_ref=21L,
  )
  let relation = Relation::{
    id: 14L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=71L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=72L, member_type=ItemType::Way, role="inner"),
      RelationMember::new(ref=73L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_true(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [outer, inner, island],
      output,
    ),
  )
  let areas = output.areas()
  assert_eq(areas[0].num_rings(), (2, 1))
  assert_eq(areas[0].inner_rings(0).length(), 1)
  assert_eq(areas[0].inner_rings(1).length(), 0)
  assert_area_rings(areas[0], [
    ([1L, 2L, 3L, 4L], [[11L, 12L, 13L, 14L]]),
    ([21L, 22L, 23L, 24L], []),
  ])
}

///|
test "opposite relation segments cancel into an empty area" {
  let forward = test_way(81L, [(0, 0), (10, 0), (10, 10), (0, 10), (0, 0)])
  let reverse = test_way(82L, [(0, 0), (0, 10), (10, 10), (10, 0), (0, 0)])
  let relation = Relation::{
    id: 15L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=81L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=82L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_false(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [forward, reverse],
      output,
    ),
  )
  assert_eq(output.areas().length(), 1)
  assert_eq(output.areas()[0].num_rings(), (0, 0))
  assert_area_rings(output.areas()[0], [])
}

///|
test "crossing relation rings fail assembly" {
  let first = test_way(91L, [(0, 0), (20, 0), (20, 20), (0, 20), (0, 0)])
  let second = test_way(92L, [(10, -5), (25, -5), (25, 10), (10, 10), (10, -5)])
  let relation = Relation::{
    id: 16L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=91L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=92L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_false(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [first, second],
      output,
    ),
  )
  assert_eq(output.areas()[0].num_rings(), (0, 0))
  assert_area_rings(output.areas()[0], [])
}

///|
test "relation rings sharing a boundary segment fail assembly" {
  let outer = test_way(111L, [(10, 10), (0, 10), (0, 0), (10, 0), (10, 10)])
  let shared_edge = test_way(112L, [(5, 5), (0, 0), (10, 0), (5, 5)])
  let partial_edge = test_way(112L, [(5, 5), (0, 0), (5, 0), (5, 5)])
  let input = Buffer::new()
  ignore(
    input.add_relation(id=19L, members=[
      RelationMember::new(ref=111L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=112L, member_type=ItemType::Way, role="inner"),
    ]),
  )
  let relation = input.relations()[0]
  let assembler = Assembler::new(AssemblerConfig::new())
  for inner in [shared_edge, partial_edge] {
    let output = Buffer::new()
    assert_false(assembler.assemble_relation(relation, [outer, inner], output))
    assert_eq(output.areas().length(), 1)
    assert_area_rings(output.areas()[0], [])
  }
}

///|
test "relation outer rings can meet at a single vertex" {
  let first = test_way(121L, [(0, 0), (10, 0), (10, 10), (0, 10), (0, 0)])
  let second = test_way(
    122L,
    [(10, 10), (20, 10), (20, 20), (10, 20), (10, 10)],
    first_ref=11L,
  )
  let input = Buffer::new()
  ignore(
    input.add_relation(id=20L, members=[
      RelationMember::new(ref=121L, member_type=ItemType::Way, role="outer"),
      RelationMember::new(ref=122L, member_type=ItemType::Way, role="outer"),
    ]),
  )
  let output = Buffer::new()
  let assembler = Assembler::new(AssemblerConfig::new())
  assert_true(
    assembler.assemble_relation(input.relations()[0], [first, second], output),
  )
  assert_area_rings(output.areas()[0], [
    ([1L, 2L, 3L, 4L], []),
    ([11L, 12L, 13L, 14L], []),
  ])
}

///|
test "unclosed relation members produce an empty area" {
  let path = test_way(101L, [(0, 0), (10, 0), (10, 10)])
  let relation = Relation::{
    id: 17L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [
      RelationMember::new(ref=101L, member_type=ItemType::Way, role="outer"),
    ],
  }
  let output = Buffer::new()
  assert_false(
    Assembler::new(AssemblerConfig::new()).assemble_relation(
      relation,
      [path],
      output,
    ),
  )
  assert_eq(output.areas()[0].num_rings(), (0, 0))
  assert_area_rings(output.areas()[0], [])
}

///|
struct CountingHooks {
  completed : Ref[Int32]
  after : Ref[Int32]
}

///|
pub impl RelationsManagerHooks for CountingHooks with fn complete_relation(
  self,
  _relation,
) {
  self.completed.val += 1
}

///|
pub impl RelationsManagerHooks for CountingHooks with fn after_way(self, _way) {
  self.after.val += 1
}

///|
test "manager waits for every tracked path" {
  let hooks = CountingHooks::{ completed: Ref::new(0), after: Ref::new(0), }
  let manager = RelationsManager::new(hooks)
  let relation = Relation::{
    id: 3L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: TagList::new(),
    members: [],
  }
  let handle = manager.add_relation(relation)
  manager.track_member(handle, ItemType::Node, 20L, 0)
  manager.track_member(handle, ItemType::Way, 21L, 0)
  manager.track_member(handle, ItemType::Way, 22L, 1)
  manager.prepare_for_lookup()
  let handler = manager.handler()
  let first_buffer = Buffer::new()
  ignore(first_buffer.add_way(id=21L, nodes=[NodeRef::new(ref=1L)]))
  apply(first_buffer, handler)
  assert_eq(hooks.completed.val, 0)
  let second_buffer = Buffer::new()
  ignore(second_buffer.add_way(id=22L, nodes=[NodeRef::new(ref=2L)]))
  apply(second_buffer, handler)
  assert_eq(hooks.completed.val, 1)
  let repeated_buffer = Buffer::new()
  ignore(repeated_buffer.add_way(id=22L, nodes=[NodeRef::new(ref=2L)]))
  ignore(repeated_buffer.add_way(id=99L, nodes=[NodeRef::new(ref=3L)]))
  apply(repeated_buffer, handler)
  assert_eq(hooks.completed.val, 1)
  assert_eq(hooks.after.val, 4)
  assert_true(manager.get_member_way(21L) is Some(_))
  assert_true(manager.get_member_way(99L) is None)
}
