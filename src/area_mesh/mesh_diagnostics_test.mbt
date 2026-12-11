// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/area/area_mesher.cpp, unit_tests/extractor/area/area_mesher.cpp

///|
fn read_debug_ways(path : String) -> Array[@osmium.Way] raise {
  let file = @io.FileReader::new(path, HasNoFingerprint)
  defer (file.close() catch { _ => () })
  let bytes = file.read_bytes(file.get_size().to_int())
  let reader = @osmium.Reader::new(@osmium.BytesSource::new(bytes), format=Xml)
  defer reader.close()
  let ways = []
  while reader.read() is Some(buffer) {
    ways.append(buffer.ways())
  }
  ways
}

///|
test "debug meshing emits nodes and graph snapshots while preserving way IDs" {
  let directory = "area-mesher-diagnostics-test"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let visibility_path = "\{directory}/osrm-area-routing-visgraph-debug-w21.osm"
  let mesh_path = "\{directory}/osrm-area-routing-dijkstra-debug-w21.osm"
  let previous = @sys.fs_getenv("TMPDIR")
  defer {
    @sys.fs_setenv("TMPDIR", previous)
    @sys.fileio_remove(visibility_path) catch {
      _ => ()
    }
    @sys.fileio_remove(mesh_path) catch {
      _ => ()
    }
    ignore(@sys.fs_rmdir(directory))
  }
  @sys.fs_setenv("TMPDIR", Some(directory))

  let relations = @osm_ext.ExtractionRelationContainer::new()
  let mesher = mesher_with_ways(relations, [1L, 2L, 3L])
  let input = @osmium.Buffer::new()
  let name = "A & B <\"C\">"
  build_area(input, tags=[("name", name), ("area", "yes")])
  let area = input.areas()[0]
  let declined = @osmium.Buffer::new()
  mesher.max_vertices = 1
  mesher.mesh_area(area, declined, relations)
  assert_eq(mesher.added_ways, 0)
  assert_eq(declined.ways().length(), 0)
  assert_eq(@sys.fs_path_status(visibility_path), -2)
  assert_eq(@sys.fs_path_status(mesh_path), -2)

  let nodes = declined.nodes()
  let first_id = (1L << 34) - 1L
  let polygon = square_with_hole()
  let expected = polygon.outer[:3].to_owned()
  expected.append(polygon.inners[0])
  assert_eq(nodes.length(), 7)
  for i, node in nodes {
    assert_eq(node.id, first_id - i.to_int64())
    assert_eq(node.version, 1U)
    assert_eq(node.location.x, expected[i].location.x)
    assert_eq(node.location.y, expected[i].location.y)
    let class = if i < 3 { "entry_points" } else { "obstacle_points" }
    assert_eq(node.tags.get_value_by_key("osrm:debug:class"), Some(class))
  }

  let output = @osmium.Buffer::new()
  mesher.max_vertices = 100
  mesher.mesh_area(area, output, relations)
  let emitted = output.ways()
  assert_true(mesher.added_ways > 0)
  assert_eq(mesher.added_ways, emitted.length())
  assert_eq(emitted[0].id, first_id)
  assert_eq(output.nodes().length(), 7)
  assert_eq(output.nodes()[0].id, first_id - 7L)
  let visibility = read_debug_ways(visibility_path)
  assert_true(!visibility.is_empty())
  assert_eq(visibility[0].id, first_id)
  let mesh = read_debug_ways(mesh_path)
  assert_eq(mesh.length(), emitted.length())
  for i, way in mesh {
    assert_eq(way.id, emitted[i].id - emitted.length().to_int64())
    assert_eq(way.version, 1U)
    assert_eq(
      way.nodes.map(node => node.ref),
      emitted[i].nodes.map(node => node.ref),
    )
    assert_eq(way.tags.get_value_by_key("name"), Some(name))
    assert_eq(way.tags.get_value_by_key("osrm:virtual"), Some("yes"))
    assert_eq(way.tags.get_value_by_key("area"), None)
  }
}
