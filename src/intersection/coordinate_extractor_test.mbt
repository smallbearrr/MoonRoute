// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/intersection/coordinate_extractor.cpp

///|
fn coordinate(lon : Int32, lat : Int32) -> @geo.Coordinate {
  @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(lat))
}

///|
test "coordinate extractor reads coordinates appended after construction" {
  let graph = @model.with_nodes(2U)
  ignore(@model.insert_edge(graph, 0U, 1U, @model.NodeBasedEdgeData::new()))
  let edge = @model.find_edge(graph, 0U, 1U)
  let start = coordinate(0, 0)
  let end = coordinate(100, 50)
  let coordinates = [start]
  let extractor = @intersection.CoordinateExtractor::new(
    graph,
    @model.CompressedEdgeContainer::new(),
    coordinates,
  )
  coordinates.push(end)
  assert_eq(extractor.get_forward_coordinates_along_road(0U, edge), [start, end])
}

///|
test "cached road trimming keeps the final segment selected by the cache" {
  let extractor = @intersection.CoordinateExtractor::new(
    @model.new(),
    @model.CompressedEdgeContainer::new(),
    [],
  )
  let road = [
    coordinate(0, 0),
    coordinate(100, 0),
    coordinate(200, 0),
    coordinate(1000, 0),
  ]
  let cache = extractor.prepare_length_cache(road[:], 15.0)
  assert_eq(cache.length(), 3)
  assert_eq(cache[0], 0.0)
  assert_eq(cache[1], @geo.great_circle_distance(road[0], road[1]))
  assert_eq(cache[2], @geo.great_circle_distance(road[1], road[2]))
  let cached = extractor.trim_coordinates_to_length(
    road[:],
    15.0,
    length_cache=cache,
  )
  let uncached = extractor.trim_coordinates_to_length(road[:], 15.0)
  assert_eq(cached, [coordinate(0, 0), coordinate(100, 0), coordinate(200, 0)])
  assert_eq(uncached, [coordinate(0, 0), coordinate(100, 0), coordinate(134, 0)])
  assert_eq(
    extractor.extract_coordinate_at_length_with_cache(15.0, cached[:], cache),
    coordinate(134, 0),
  )
  assert_eq(
    extractor.extract_coordinate_at_length(15.0, road[:]),
    coordinate(134, 0),
  )
  assert_eq(road, [
    coordinate(0, 0),
    coordinate(100, 0),
    coordinate(200, 0),
    coordinate(1000, 0),
  ])
}

///|
test "compressed road traversal skips repeated turn coordinates in both directions" {
  let graph = @model.with_nodes(4U)
  let data = @model.NodeBasedEdgeData::new()
  data.flags = { ..data.flags, roundabout: true, }
  ignore(@model.insert_edge(graph, 0U, 3U, data))
  let edge = @model.find_edge(graph, 0U, 3U)
  let geometry = @model.CompressedEdgeContainer::new()
  let weight = @base.to_alias(1)
  let duration = @base.to_alias(1)
  geometry.compress_edge(edge, 100U, 1U, 2U, weight, weight, duration, duration)
  geometry.compress_edge(edge, 101U, 2U, 3U, weight, weight, duration, duration)
  let start = coordinate(0, 0)
  let via = coordinate(100, 0)
  let end = coordinate(200, 100)
  let extractor = @intersection.CoordinateExtractor::new(graph, geometry, [
    start, start, via, end,
  ])
  assert_eq(extractor.get_forward_coordinates_along_road(0U, edge), [
    start, via, end,
  ])
  assert_eq(extractor.get_coordinates_along_road(0U, edge, true, 3U), [
    end, via, start,
  ])
  assert_eq(extractor.get_coordinate_close_to_turn(0U, edge, false, 3U), via)
  assert_eq(extractor.get_coordinate_close_to_turn(0U, edge, true, 3U), via)
  assert_eq(
    extractor.get_coordinate_along_road(0U, edge, false, 3U, 0),
    coordinate(17, 0),
  )
}

///|
test "representative coordinate distinguishes a lane offset from a curve" {
  let graph = @model.with_nodes(2U)
  ignore(@model.insert_edge(graph, 0U, 1U, @model.NodeBasedEdgeData::new()))
  let edge = @model.find_edge(graph, 0U, 1U)
  let geometry = @model.CompressedEdgeContainer::new()
  let start = coordinate(0, 0)
  let offset = [
    start,
    coordinate(0, 30),
    coordinate(220, 30),
    coordinate(420, 30),
  ]
  let offset_extractor = @intersection.CoordinateExtractor::new(
    graph,
    geometry,
    [start, offset[3]],
  )
  assert_eq(
    offset_extractor.extract_representative_coordinate(
      0U,
      edge,
      false,
      1U,
      2,
      offset[:],
    ),
    coordinate(220, 3),
  )

  let curve = [
    start,
    coordinate(90, 0),
    coordinate(150, 40),
    coordinate(200, 100),
    coordinate(200, 200),
  ]
  let curve_extractor = @intersection.CoordinateExtractor::new(
    graph,
    geometry,
    [start, curve[4]],
  )
  assert_eq(
    curve_extractor.extract_representative_coordinate(
      0U,
      edge,
      false,
      1U,
      1,
      curve[:],
    ),
    coordinate(22, 0),
  )
}
