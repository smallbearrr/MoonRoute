// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/files.hpp, unit_tests/extractor/area/open_areas_files.cpp

///|
test "unit_tests/extractor/area/open_areas_files.cpp::open_areas_files_test/open_areas_round_trip" {
  let path = "open-areas-files-test.tar"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let areas : Array[AreaPolygonSegment] = [
    {
      u: 0U,
      v: 1U,
      vertices_offset: 0U,
      num_vertices: 8U,
      rings_offset: 0U,
      num_rings: 2U,
      walking_speed: 1.4,
    },
    {
      u: 2U,
      v: 3U,
      vertices_offset: 8U,
      num_vertices: 3U,
      rings_offset: 2U,
      num_rings: 1U,
      walking_speed: 1.25,
    },
  ]
  let bbox_corners : Array[@geo.Coordinate] = []
  for index in 0..<4 {
    bbox_corners.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(1.0 + index.to_double()),
        @geo.FloatLatitude(2.0 + index.to_double()),
      ),
    )
  }
  let vertices : Array[@geo.Coordinate] = []
  for index in 0..<11 {
    vertices.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(1.0 + index.to_double() * 0.001),
        @geo.FloatLatitude(2.0 - index.to_double() * 0.001),
      ),
    )
  }
  let ring_lengths : Array[UInt32] = [4U, 4U, 3U]

  write_open_areas(path, areas, bbox_corners, vertices, ring_lengths)
  let (read_areas, read_bbox_corners, read_vertices, read_ring_lengths) = read_open_areas(
    path,
  )

  assert_eq(read_areas.length(), areas.length())
  for index in 0..<areas.length() {
    let actual = read_areas[index]
    let expected = areas[index]
    assert_eq(actual.u, expected.u)
    assert_eq(actual.v, expected.v)
    assert_eq(actual.vertices_offset, expected.vertices_offset)
    assert_eq(actual.num_vertices, expected.num_vertices)
    assert_eq(actual.rings_offset, expected.rings_offset)
    assert_eq(actual.num_rings, expected.num_rings)
    let delta = actual.walking_speed - expected.walking_speed
    let absolute_delta = if delta < 0.0 { -delta } else { delta }
    assert_true(absolute_delta * 100.0 / actual.walking_speed <= 0.0001)
    assert_true(absolute_delta * 100.0 / expected.walking_speed <= 0.0001)
  }
  assert_eq(read_bbox_corners, bbox_corners)
  assert_eq(read_vertices, vertices)
  assert_eq(read_ring_lengths, ring_lengths)
  for area in read_areas {
    let mut total = 0U
    for ring in 0U..<area.num_rings {
      total += read_ring_lengths[(area.rings_offset + ring).reinterpret_as_int()]
    }
    assert_eq(total, area.num_vertices)
  }
}
