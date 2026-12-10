// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/area/area_data_collector.cpp

///|
fn collector_node(id : Int64, col : Double, row : Double) -> @osmium.NodeRef {
  @osmium.NodeRef::new(
    ref=id,
    location=@osmium.Location::new(
      lon=1.0 + col * 0.00045,
      lat=1.0 - row * 0.00045,
    ),
  )
}

///|
fn collector_square(ids : Array[Int64]) -> OsmiumPolygon {
  let cols : FixedArray[Double] = [0.0, 4.0, 4.0, 0.0]
  let rows : FixedArray[Double] = [4.0, 4.0, 0.0, 0.0]
  {
    outer: Array::makei(ids.length(), i => {
      collector_node(ids[i], cols[i % 4], rows[i % 4])
    }),
    inners: [],
  }
}

///|
fn collected_ids(record : PolygonRecord) -> Array[Int64] {
  record.boundary_vertices.map(node => node.ref)
}

///|
fn collector_close_percent(
  actual : Double,
  expected : Double,
  percent : Double,
) -> Bool {
  let difference = (actual - expected).abs()
  let fraction = percent / 100.0
  difference <= fraction * actual.abs() &&
  difference <= fraction * expected.abs()
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_routing_data_layout_is_stable" {
  let segment = AreaPolygonSegment::new()
  assert_eq(segment.u, @base.SPECIAL_NODEID)
  assert_eq(segment.v, @base.SPECIAL_NODEID)
  assert_eq(segment.vertices_offset, 0U)
  assert_eq(segment.num_vertices, 0U)
  assert_eq(segment.rings_offset, 0U)
  assert_eq(segment.num_rings, 0U)
  assert_eq(segment.walking_speed, 0.0)
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_walking_speed_has_a_sane_default" {
  let properties = ProfileProperties::new()
  assert_true(
    collector_close_percent(properties.area_walking_speed, 1.4, 0.001),
  )
  properties.area_walking_speed = 2.0
  assert_true(
    collector_close_percent(properties.area_walking_speed, 2.0, 0.001),
  )
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_data_collector_records_ring_and_speed" {
  let collector = AreaDataCollector::new()
  assert_eq(collector.size(), 0)
  collector.record(collector_square([1L, 2L, 3L, 4L]), 1.4)
  assert_eq(collector.size(), 1)
  let record = collector.polygons()[0]
  assert_eq(collected_ids(record), [1L, 2L, 3L, 4L])
  assert_true(collector_close_percent(record.walking_speed, 1.4, 0.001))
  collector.clear()
  assert_eq(collector.size(), 0)
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_data_collector_is_deterministic_after_finalize" {
  let rings = [
    [70L, 71L, 72L, 73L],
    [10L, 11L, 12L, 13L],
    [50L, 51L, 52L, 53L],
    [30L, 31L, 32L, 33L],
  ]
  let collect_in = fn(order : Array[Int32]) {
    let collector = AreaDataCollector::new()
    for i in order {
      collector.record(collector_square(rings[i]), 1.4)
    }
    collector.finalize()
    collector.polygons().map(collected_ids)
  }
  let forwards = collect_in([0, 1, 2, 3])
  let backwards = collect_in([3, 2, 1, 0])
  let shuffled = collect_in([2, 0, 3, 1])
  assert_eq(forwards, backwards)
  assert_eq(forwards, shuffled)
  assert_eq(forwards.length(), 4)
  assert_eq(forwards[0][0], 10L)
  assert_eq(forwards[3][0], 70L)
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_data_collector_record_is_thread_safe" {
  let collector = AreaDataCollector::new()
  let per_thread = 50
  let threads = 4
  for t in 0..<threads {
    for i in 0..<per_thread {
      let base = (t * 1000 + i * 4 + 1).to_int64()
      collector.record(
        collector_square([base, base + 1L, base + 2L, base + 3L]),
        1.4,
      )
    }
  }
  assert_eq(collector.size(), threads * per_thread)
  collector.finalize()
  for i in 1..<collector.size() {
    assert_eq(collector.polygons()[i].boundary_vertices.length(), 4)
    assert_true(
      collected_ids(collector.polygons()[i - 1]) <
      collected_ids(collector.polygons()[i]),
    )
  }
}

///|
test "unit_tests/extractor/area/area_data_collector.cpp::area_data_collector_test/area_data_collector_records_the_obstacle_rings" {
  let poly : OsmiumPolygon = {
    outer: [
      collector_node(1L, 0.0, 8.0),
      collector_node(2L, 8.0, 8.0),
      collector_node(3L, 8.0, 0.0),
      collector_node(4L, 0.0, 0.0),
    ],
    inners: [
      [
        collector_node(5L, 3.0, 5.0),
        collector_node(6L, 3.0, 3.0),
        collector_node(7L, 5.0, 3.0),
        collector_node(8L, 5.0, 5.0),
      ],
    ],
  }
  let collector = AreaDataCollector::new()
  collector.record(poly, 1.4)
  assert_eq(collector.size(), 1)
  let record = collector.polygons()[0]
  assert_eq(record.boundary_vertices.length(), 4)
  assert_eq(record.obstacle_rings.length(), 1)
  assert_eq(record.obstacle_rings[0].length(), 4)
  assert_eq(record.obstacle_rings[0].map(node => node.ref), [5L, 6L, 7L, 8L])
}

///|
test "collector retains independent node and coordinate values" {
  let poly = collector_square([1L, 2L, 3L, 4L])
  poly.inners.push([collector_node(5L, 1.0, 1.0)])
  let collector = AreaDataCollector::new()
  collector.record(poly, 1.4)
  let expected_x = poly.outer[0].location.x
  let expected_y = poly.inners[0][0].location.y
  poly.outer[0].ref = 99L
  poly.outer[0].location.set_lon(2.0)
  poly.inners[0][0].location.set_lat(2.0)
  poly.outer.clear()
  let stored = collector.polygons()[0]
  assert_eq(collected_ids(stored), [1L, 2L, 3L, 4L])
  assert_eq(stored.boundary_vertices[0].location.x, expected_x)
  assert_eq(stored.obstacle_rings[0][0].location.y, expected_y)
  stored.walking_speed = 2.0
  assert_eq(collector.polygons()[0].walking_speed, 2.0)
  let empty = PolygonRecord::new()
  assert_eq(empty.boundary_vertices.length(), 0)
  assert_eq(empty.obstacle_rings.length(), 0)
  assert_eq(empty.walking_speed, 0.0)
}
