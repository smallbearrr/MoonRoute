// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/area_manager.hpp, src/extractor/area/area_manager.cpp, unit_tests/extractor/area/area_manager.cpp

///|
fn test_area_manager_way(id : Int64, closed : Bool) -> @osmium.Way {
  let nodes = if closed {
    [
      @osmium.NodeRef::new(
        ref=1L,
        location=@osmium.Location::new(lon=1.0, lat=1.0),
      ),
      @osmium.NodeRef::new(
        ref=2L,
        location=@osmium.Location::new(lon=1.0018, lat=1.0),
      ),
      @osmium.NodeRef::new(
        ref=3L,
        location=@osmium.Location::new(lon=1.0018, lat=0.9982),
      ),
      @osmium.NodeRef::new(
        ref=4L,
        location=@osmium.Location::new(lon=1.0, lat=0.9982),
      ),
      @osmium.NodeRef::new(
        ref=1L,
        location=@osmium.Location::new(lon=1.0, lat=1.0),
      ),
    ]
  } else {
    [
      @osmium.NodeRef::new(
        ref=1L,
        location=@osmium.Location::new(lon=1.0, lat=1.0),
      ),
      @osmium.NodeRef::new(
        ref=2L,
        location=@osmium.Location::new(lon=1.0018, lat=1.0),
      ),
      @osmium.NodeRef::new(
        ref=3L,
        location=@osmium.Location::new(lon=1.0018, lat=0.9982),
      ),
    ]
  }
  @osmium.Way::{
    id,
    version: 0,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: @osmium.TagList::new(values=[]),
    nodes,
  }
}

///|
fn test_area_manager_relation(
  id : Int64,
  relation_type : String,
) -> @osmium.Relation {
  @osmium.Relation::{
    id,
    version: 0,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: @osmium.TagList::new(values=[{ key: "type", value: relation_type, }]),
    members: [
      @osmium.RelationMember::new(ref=21L, member_type=Way, role="outer"),
      @osmium.RelationMember::new(ref=7L, member_type=Node),
      @osmium.RelationMember::new(ref=9L, member_type=Relation),
    ],
  }
}

///|
test "unit_tests/extractor/area/area_manager.cpp::area_manager_test/area_manager_is_disabled_until_initialized" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  assert_false(manager.is_enabled())
  manager.init("visgraph+dijkstra")
  assert_true(manager.is_enabled())
  manager.init("something else")
  assert_true(manager.is_enabled())
}

///|
test "unit_tests/extractor/area/area_manager.cpp::area_manager_test/area_manager_registers_only_closed_ways" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  manager.way(test_area_manager_way(100L, false))
  assert_eq(manager.number_of_ways, 0)
  manager.way(test_area_manager_way(101L, true))
  assert_eq(manager.number_of_ways, 1)
  manager.prepare_for_lookup()
  assert_eq(manager.registered_closed_ways.length(), 1)
  assert_eq(manager.registered_closed_ways[0], 101L)
}

///|
test "unit_tests/extractor/area/area_manager.cpp::area_manager_test/area_manager_registers_only_multipolygon_relations" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  manager.relation(test_area_manager_relation(200L, "route"))
  assert_eq(manager.number_of_relations, 0)
  manager.relation(test_area_manager_relation(201L, "multipolygon"))
  assert_eq(manager.number_of_relations, 1)
}

///|
test "unit_tests/extractor/area/area_manager.cpp::area_manager_test/area_manager_finds_the_relation_of_a_member" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  manager.relation(test_area_manager_relation(201L, "multipolygon"))
  let member_way = test_area_manager_way(21L, true)
  let found_way = manager.get_relations_for_way(member_way)
  assert_eq(found_way.length(), 1)
  assert_eq(found_way[0], 201L)
  let member_node : @osmium.Node = {
    id: 7L,
    version: 0,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: @osmium.TagList::new(values=[]),
    location: @osmium.Location::new(lon=1.0, lat=1.0),
  }
  let found_node = manager.get_relations_for_node(member_node)
  assert_eq(found_node.length(), 1)
  assert_eq(found_node[0], 201L)
  assert_true(
    manager.get_relations_for_way(test_area_manager_way(999L, true)).is_empty(),
  )
}

///|
test "unit_tests/extractor/area/area_manager.cpp::area_manager_test/area_manager_tracks_way_and_node_members_only" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  manager.relation(test_area_manager_relation(201L, "multipolygon"))
  assert_eq(manager.m_way_relation.length(), 1)
  assert_eq(manager.m_node_relation.length(), 1)
}

///|
test "AreaManager exposes its assembled buffer by reference" {
  let manager = AreaManager::new(@osm_ext.ExtractionRelationContainer::new())
  let buffer = manager.buffer()
  assert_true(physical_equal(buffer, manager.buffer()))
}
