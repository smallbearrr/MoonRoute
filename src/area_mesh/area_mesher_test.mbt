// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/area_mesher.cpp

///|
fn grid_node(id : Int64, col : Double, row : Double) -> @osmium.NodeRef {
  @osmium.NodeRef::new(
    ref=id,
    location=@osmium.Location::new(
      lon=1.0 + col * 0.000449225603374,
      lat=1.0 - row * 0.000452183355507,
    ),
  )
}

///|
fn grid_ring(points : Array[(Int64, Double, Double)]) -> Array[@osmium.NodeRef] {
  points.map(point => grid_node(point.0, point.1, point.2))
}

///|
fn square_with_hole() -> @area_core.OsmiumPolygon {
  {
    outer: grid_ring([
      (1L, 0.0, 8.0),
      (2L, 8.0, 8.0),
      (3L, 8.0, 0.0),
      (4L, 0.0, 0.0),
    ]),
    inners: [
      grid_ring([(5L, 3.0, 5.0), (6L, 3.0, 3.0), (7L, 5.0, 3.0), (8L, 5.0, 5.0)]),
    ],
  }
}

///|
fn build_area(
  buffer : @osmium.Buffer,
  tags~ : Array[(String, String)] = [],
) -> Unit {
  let polygon = square_with_hole()
  let outer = polygon.outer
  outer.push(grid_node(1L, 0.0, 8.0))
  polygon.inners[0].push(grid_node(5L, 3.0, 5.0))
  ignore(
    buffer.add_area(id=42L, rings=[{ outer, inners: polygon.inners, }], tags~),
  )
}

///|
fn ids(nodes : ArrayView[@osmium.NodeRef]) -> String {
  let result = StringBuilder()
  for i, node in nodes {
    if i != 0 {
      result.write_char(' ')
    }
    result.write_string(node.ref.to_string())
  }
  result.to_string()
}

///|
fn attach_ways(
  manager : @area_core.AreaManager,
  containers : @ebg.ExtractionContainers,
  nodes : Array[Int64],
) -> Unit {
  for i, node in nodes {
    containers.used_node_id_list.push(
      @base.to_alias(node.reinterpret_as_uint64()),
    )
    containers.ways_list.push(@base.to_alias((100 + i).to_uint64()))
    containers.way_node_id_offsets.push(containers.used_node_id_list.length())
    manager.node_ids.push(node)
  }
}

///|
fn mesher_with_ways(
  relations : @osm_ext.ExtractionRelationContainer,
  nodes : Array[Int64],
) -> @area_mesh.AreaMesher {
  let manager = @area_core.AreaManager::new(relations)
  let containers = @ebg.ExtractionContainers::new()
  attach_ways(manager, containers, nodes)
  let mesher = @area_mesh.AreaMesher::new()
  mesher.init(manager, containers)
  mesher
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_obstacle_vertices_are_the_hole_corners" {
  let mesher = @area_mesh.AreaMesher::new()
  let obstacles = mesher.get_obstacle_vertices(square_with_hole())
  assert_eq(ids(obstacles.to_array()[:]), "5 6 7 8")
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_collinear_outer_point_is_not_an_obstacle" {
  let poly : @area_core.OsmiumPolygon = {
    outer: grid_ring([
      (1L, 0.0, 8.0),
      (2L, 8.0, 8.0),
      (9L, 8.0, 4.0),
      (3L, 8.0, 0.0),
      (4L, 0.0, 0.0),
    ]),
    inners: [],
  }
  let mesher = @area_mesh.AreaMesher::new()
  assert_true(mesher.get_obstacle_vertices(poly).is_empty())
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_reflex_outer_vertex_is_an_obstacle" {
  let poly : @area_core.OsmiumPolygon = {
    outer: grid_ring([
      (1L, 0.0, 8.0),
      (2L, 8.0, 8.0),
      (3L, 8.0, 4.0),
      (5L, 4.0, 4.0),
      (4L, 4.0, 0.0),
      (6L, 0.0, 0.0),
    ]),
    inners: [],
  }
  let mesher = @area_mesh.AreaMesher::new()
  let obstacles = mesher.get_obstacle_vertices(poly)
  assert_eq(ids(obstacles.to_array()[:]), "5")
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_area_builder_opens_the_rings" {
  let buffer = @osmium.Buffer::new()
  build_area(buffer)
  let mesher = @area_mesh.AreaMesher::new()
  let polygons = mesher.area_builder(buffer.areas()[0])
  assert_eq(polygons.length(), 1)
  let polygon = polygons[0]
  assert_eq(polygon.outer.length(), 4)
  assert_eq(polygon.inners.length(), 1)
  assert_eq(polygon.inners[0].length(), 4)
  assert_true(
    polygon.outer[0].ref != polygon.outer[polygon.outer.length() - 1].ref,
  )
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_no_entry_points_without_incident_ways" {
  let mesher = @area_mesh.AreaMesher::new()
  assert_true(mesher.get_entry_points(square_with_hole()).is_empty())
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_entry_points_are_the_nodes_carrying_other_ways" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  let entries = mesher.get_entry_points(square_with_hole())
  assert_eq(ids(entries.to_array()[:]), "1 2 3")
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_meshes_an_area_into_ways" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  mesher.mesh_area(in_buffer.areas()[0], out_buffer, relations)
  assert_true(mesher.added_ways > 0)

  let area_nodes = @sorted_set.SortedSet([1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L])
  let mut ways = 0
  for way in out_buffer.ways() {
    ways += 1
    assert_eq(way.nodes.length(), 2)
    assert_true(area_nodes.contains(way.nodes[0].ref))
    assert_true(area_nodes.contains(way.nodes[1].ref))
    assert_true(way.nodes[0].ref != way.nodes[1].ref)
    assert_eq(way.tags.get_value_or("osrm:virtual", ""), "yes")
  }
  assert_eq(ways, mesher.added_ways)
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_refuses_to_mesh_too_many_vertices" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  mesher.max_vertices = 1
  mesher.mesh_area(in_buffer.areas()[0], out_buffer, relations)
  assert_eq(mesher.added_ways, 0)
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_mesh_buffer_walks_every_area" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let manager = @area_core.AreaManager::new(relations)
  let containers = @ebg.ExtractionContainers::new()
  attach_ways(manager, containers, [1L, 2L, 3L])
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let single = @area_mesh.AreaMesher::new()
  single.init(manager, containers)
  single.mesh_area(in_buffer.areas()[0], out_buffer, relations)
  let one = single.added_ways

  let both_out = @osmium.Buffer::new()
  let mesher = @area_mesh.AreaMesher::new()
  mesher.init(manager, containers)
  mesher.mesh_buffer(in_buffer, both_out, relations)
  assert_eq(mesher.added_ways, 2 * one)
}

///|
test "the mesher exposes read with a buffer return type" {
  let mesher = @area_mesh.AreaMesher::new()
  try {
    let _ : @osmium.Buffer = mesher.read()
  } catch {
    @base.Exception(message) =>
      assert_eq(
        message, "AreaMesher::read is unavailable. Use BufferReader to read areas.",
      )
  } noraise {
    _ => fail("expected AreaMesher::read to raise")
  }
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_buffer_reader_batches_then_reports_eof" {
  let input = @osmium.Buffer::new()
  for _ in 0..<6 {
    build_area(input)
  }
  let reader = @area_mesh.BufferReader::new(input)
  let first = reader.read()
  assert_eq(first.map(buffer => buffer.areas().length()), Some(4))
  let second = reader.read()
  assert_eq(second.map(buffer => buffer.areas().length()), Some(2))
  assert_true(reader.read() is None)
  try reader.read() catch {
    @base.Exception(_) => ()
  } noraise {
    _ => fail("expected a read after EOF to raise")
  }
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_records_the_area_for_the_engine" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  mesher.area_walking_speed = 1.25
  mesher.mesh_area(in_buffer.areas()[0], out_buffer, relations)

  assert_eq(mesher.collector().size(), 1)
  let record = mesher.collector().polygons()[0]
  assert_eq(ids(record.boundary_vertices[:]), "1 2 3 4")
  let fraction = 0.001 / 100.0
  let difference = (record.walking_speed - 1.25).abs()
  assert_true(
    difference <= fraction * record.walking_speed.abs() &&
    difference <= fraction * 1.25,
  )
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_does_not_record_an_area_without_entry_points" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let mesher = mesher_with_ways(relations, [])
  mesher.mesh_area(in_buffer.areas()[0], out_buffer, relations)
  assert_eq(mesher.collector().size(), 0)
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_records_an_area_it_declined_to_mesh" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let out_buffer = @osmium.Buffer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  mesher.max_vertices = 1
  mesher.mesh_area(in_buffer.areas()[0], out_buffer, relations)
  assert_eq(mesher.added_ways, 0)
  assert_eq(mesher.collector().size(), 1)
}

///|
test "unit_tests/extractor/area/area_mesher.cpp::area_mesher_test/area_mesher_can_emit_the_whole_visibility_graph" {
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let manager = @area_core.AreaManager::new(relations)
  let containers = @ebg.ExtractionContainers::new()
  attach_ways(manager, containers, [1L, 2L, 3L])
  let in_buffer = @osmium.Buffer::new()
  build_area(in_buffer)
  let mesh = (whole : Bool) => {
    let output = @osmium.Buffer::new()
    let mesher = @area_mesh.AreaMesher::new()
    mesher.init(manager, containers)
    mesher.emit_visibility_graph = whole
    mesher.mesh_area(in_buffer.areas()[0], output, relations)
    let edges = @sorted_set.SortedSet([])
    for way in output.ways() {
      let a = way.nodes[0].ref
      let b = way.nodes[1].ref
      edges.insert((Int64::min(a, b), Int64::max(a, b)))
    }
    edges
  }

  let entry_point_mesh = mesh(false)
  let whole_graph = mesh(true)
  assert_true(whole_graph.length() >= entry_point_mesh.length())
  for (u, v) in entry_point_mesh {
    assert_true(
      whole_graph.contains((u, v)),
      msg="edge \{u}-\{v} is in the entry-point mesh but not the whole graph",
    )
  }

  let degree = (edges : @sorted_set.SortedSet[(Int64, Int64)], node : Int64) => {
    let mut count = 0
    for (a, b) in edges {
      if a == node || b == node {
        count += 1
      }
    }
    count
  }
  for corner in [5L, 6L, 7L, 8L] {
    assert_true(
      degree(whole_graph, corner) > 0,
      msg="obstacle corner \{corner} has no onward edge",
    )
    assert_true(
      degree(entry_point_mesh, corner) > 0,
      msg="obstacle corner \{corner} has no onward edge when pruned",
    )
  }
}
