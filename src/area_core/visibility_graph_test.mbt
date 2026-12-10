// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/visibility_graph.cpp

///|
fn visibility_node(id : Int64, col : Double, row : Double) -> @osmium.NodeRef {
  @osmium.NodeRef::new(
    ref=id,
    location=@osmium.Location::new(
      lon=1.0 + col * 0.000449225603374,
      lat=1.0 - row * 0.000452183355507,
    ),
  )
}

///|
fn visibility_ring(
  points : Array[(Int64, Double, Double)],
) -> Array[@osmium.NodeRef] {
  points.map(point => visibility_node(point.0, point.1, point.2))
}

///|
fn visibility_square() -> OsmiumPolygon {
  {
    outer: visibility_ring([
      (1L, 0.0, 8.0),
      (2L, 8.0, 8.0),
      (3L, 8.0, 0.0),
      (4L, 0.0, 0.0),
    ]),
    inners: [],
  }
}

///|
fn visibility_all_vertices(poly : OsmiumPolygon) -> NodeRefSet {
  let work : NodeRefSet = @sorted_set.SortedSet([])
  for_each_ring(poly, ring => {
    for node in ring {
      work.insert(node)
    }
  })
  work
}

///|
fn visibility_render(segments : @sorted_set.SortedSet[OsmiumSegment]) -> String {
  let result : Array[String] = []
  for segment in segments {
    result.push("\{segment.first.ref}-\{segment.second.ref}")
  }
  result.join(" ")
}

///|
fn visibility_has(
  segments : @sorted_set.SortedSet[OsmiumSegment],
  first : Int64,
  second : Int64,
) -> Bool {
  segments.contains(
    OsmiumSegment::new(
      @osmium.NodeRef::new(ref=first),
      @osmium.NodeRef::new(ref=second),
    ),
  )
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_convex_ring_yields_the_diagonals" {
  let poly = visibility_square()
  let work = visibility_all_vertices(poly)
  let segments = VisibilityGraph::new().run(poly, work)
  assert_eq(visibility_render(segments), "1-3 2-4")
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_collinear_ring_point_sees_its_neighbours" {
  let poly : OsmiumPolygon = {
    outer: visibility_ring([
      (1L, 0.0, 8.0),
      (2L, 8.0, 8.0),
      (5L, 8.0, 4.0),
      (3L, 8.0, 0.0),
      (4L, 0.0, 0.0),
    ]),
    inners: [],
  }
  let segments = VisibilityGraph::new().run(poly, visibility_all_vertices(poly))
  assert_true(visibility_has(segments, 2L, 5L))
  assert_true(visibility_has(segments, 5L, 3L))
  assert_false(visibility_has(segments, 2L, 3L))
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_hole_blocks_the_diagonals" {
  let poly = visibility_square()
  poly.inners.push(
    visibility_ring([
      (5L, 3.0, 5.0),
      (6L, 3.0, 3.0),
      (7L, 5.0, 3.0),
      (8L, 5.0, 5.0),
    ]),
  )
  let segments = VisibilityGraph::new().run(poly, visibility_all_vertices(poly))
  assert_false(visibility_has(segments, 1L, 3L))
  assert_false(visibility_has(segments, 2L, 4L))
  assert_false(visibility_has(segments, 5L, 7L))
  assert_false(visibility_has(segments, 6L, 8L))
  assert_true(visibility_has(segments, 4L, 6L))
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_reports_only_the_work_set" {
  let poly = visibility_square()
  let work : NodeRefSet = @sorted_set.SortedSet([
    visibility_node(1L, 0.0, 8.0),
    visibility_node(3L, 8.0, 0.0),
  ])
  let segments = VisibilityGraph::new().run(poly, work)
  assert_eq(visibility_render(segments), "1-3")
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_skips_an_observer_outside_the_polygon" {
  let poly = visibility_square()
  let work = visibility_all_vertices(poly)
  work.insert(visibility_node(99L, 4.0, 4.0))
  let segments = VisibilityGraph::new().run(poly, work)
  for segment in segments {
    assert_true(segment.first.ref != 99L)
    assert_true(segment.second.ref != 99L)
  }
  assert_eq(visibility_render(segments), "1-3 2-4")
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_does_not_see_through_two_holes" {
  let a = 2L
  let b = 3L
  let z = 5L
  let y = 6L
  let f = 8L
  let v = 9L
  let u = 10L
  let w = 11L
  let x = 12L
  let c = 13L
  let s = 15L
  let t = 16L
  let e = 18L
  let d = 19L
  let poly : OsmiumPolygon = {
    outer: visibility_ring([
      (e, 2.0, 8.0),
      (d, 18.0, 8.0),
      (c, 18.0, 5.0),
      (b, 18.0, 0.0),
      (a, 2.0, 0.0),
      (f, 2.0, 3.0),
    ]),
    inners: [
      visibility_ring([
        (w, 4.0, 4.0),
        (z, 4.0, 1.0),
        (y, 6.0, 1.0),
        (x, 6.0, 4.0),
      ]),
      visibility_ring([
        (s, 13.0, 7.0),
        (v, 13.0, 3.0),
        (u, 16.0, 3.0),
        (t, 16.0, 7.0),
      ]),
    ],
  }
  let segments = VisibilityGraph::new().run(poly, visibility_all_vertices(poly))
  assert_false(visibility_has(segments, z, c))
  assert_false(visibility_has(segments, z, d))
  assert_false(visibility_has(segments, z, u))
  assert_false(visibility_has(segments, z, v))
  assert_false(visibility_has(segments, z, s))
  assert_true(visibility_has(segments, a, u))
  assert_true(visibility_has(segments, u, c))
  assert_true(visibility_has(segments, a, y))
  assert_true(visibility_has(segments, y, s))
  assert_true(visibility_has(segments, s, d))
  assert_eq(segments.length(), 42)
}

///|
test "unit_tests/extractor/area/visibility_graph.cpp::area_visibility_graph_test/visibility_graph_edge_touching_the_target_does_not_hide_it" {
  let poly : OsmiumPolygon = {
    outer: visibility_ring([
      (1L, 0.0, 12.0),
      (2L, 8.0, 14.0),
      (3L, 16.0, 13.0),
      (4L, 14.0, 2.0),
    ]),
    inners: [
      visibility_ring([
        (5L, 5.0, 9.0),
        (6L, 5.0, 5.0),
        (7L, 9.0, 5.0),
        (8L, 9.0, 9.0),
      ]),
    ],
  }
  let segments = VisibilityGraph::new().run(poly, visibility_all_vertices(poly))
  assert_true(visibility_has(segments, 4L, 7L))
  assert_true(visibility_has(segments, 4L, 8L))
  assert_false(visibility_has(segments, 4L, 5L))
}

///|
test "vertex geometry, ordering, links and direct visibility methods" {
  let empty = Vertex::default()
  assert_eq(empty.ref(), 0L)
  assert_eq(empty.point, [0L, 0L])
  assert_true(empty.prev is None)
  assert_true(empty.next is None)
  assert_eq(empty.angle, 0.0)
  assert_eq(empty.distance, 0.0)
  assert_false(empty.visible)
  let first = Vertex::new(visibility_node(1L, 0.0, 0.0))
  let second = Vertex::new(visibility_node(2L, 1.0, 1.0))
  first.set(0, -1.239)
  first.set(1, 2.349)
  assert_eq(first.point, [-123L, 234L])
  assert_eq(first.get(0), -1.23)
  assert_eq(first.get(1), 2.34)
  assert_true(first < second)
  second.distance = 1.0
  assert_true(first < second)
  second.angle = 1.0
  assert_true(second < first)
  let edge = Segment::new(first, second)
  assert_true(edge == Segment::new(first, second))
  assert_false(edge == Segment::new(Vertex::new(first.toNodeRef()), second))
  let poly = visibility_square()
  let vertices : VertexPoly = {
    outer: poly.outer.map(Vertex::new),
    inners: [],
  }
  for_each_pair_in_ring(vertices.outer, (vertex, next) => {
    vertex.next = Some(next)
    next.prev = Some(vertex)
  })
  let graph = VisibilityGraph::new()
  let observer = vertices.outer[0]
  let clockwise = graph.visible_vertices(vertices, observer)
  assert_eq(clockwise.length(), 3)
  assert_true(clockwise.any(vertex => vertex.ref() == 3L && vertex.visible))
  assert_true(graph.visible(observer, None, vertices.outer[2], []))
  assert_true(
    graph
    .visible_vertices({ outer: [observer], inners: [], }, observer)
    .is_empty(),
  )
}

///|
test "visibility results retain independent endpoint values" {
  let poly = visibility_square()
  let work = visibility_all_vertices(poly)
  let segments = VisibilityGraph::new().run(poly, work)
  let expected_x = poly.outer[0].location.x
  poly.outer[0].ref = 99L
  poly.outer[0].location.set_lon(2.0)
  assert_eq(visibility_render(segments), "1-3 2-4")
  assert_eq(segments.to_array()[0].first.location.x, expected_x)
}
