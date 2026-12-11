// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/compressed_edge_container.cpp

///|
test "unit_tests/extractor/compressed_edge_container.cpp::compressed_edge_container/long_road_test" {
  let container = @model.CompressedEdgeContainer::new()
  let weight = @base.to_alias(1)
  let duration = @base.to_alias(11)

  container.compress_edge(0U, 1U, 1U, 2U, weight, weight, duration, duration)
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_false(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_eq(container.get_first_edge_target_id(0U), 1U)
  assert_eq(container.get_last_edge_source_id(0U), 1U)

  container.compress_edge(2U, 3U, 3U, 4U, weight, weight, duration, duration)
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_true(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_eq(container.get_first_edge_target_id(2U), 3U)
  assert_eq(container.get_last_edge_source_id(2U), 3U)

  let weight2 = @base.to_alias(2)
  let duration2 = @base.to_alias(22)
  container.compress_edge(
    0U, 2U, 2U, 4U, weight2, weight2, duration2, duration2,
  )
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_false(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_eq(container.get_first_edge_target_id(0U), 1U)
  assert_eq(container.get_last_edge_source_id(0U), 3U)
}

///|
test "unit_tests/extractor/compressed_edge_container.cpp::compressed_edge_container/t_crossing" {
  let container = @model.CompressedEdgeContainer::new()
  let weight = @base.to_alias(1)
  let duration = @base.to_alias(11)

  container.compress_edge(0U, 1U, 1U, 2U, weight, weight, duration, duration)
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_false(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_false(container.has_entry_for_id(4U))
  assert_false(container.has_entry_for_id(5U))
  assert_eq(container.get_first_edge_target_id(0U), 1U)
  assert_eq(container.get_last_edge_source_id(0U), 1U)

  container.compress_edge(4U, 5U, 5U, 6U, weight, weight, duration, duration)
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_false(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_true(container.has_entry_for_id(4U))
  assert_false(container.has_entry_for_id(5U))
  assert_eq(container.get_first_edge_target_id(4U), 5U)
  assert_eq(container.get_last_edge_source_id(4U), 5U)

  container.compress_edge(2U, 3U, 3U, 4U, weight, weight, duration, duration)
  assert_true(container.has_entry_for_id(0U))
  assert_false(container.has_entry_for_id(1U))
  assert_true(container.has_entry_for_id(2U))
  assert_false(container.has_entry_for_id(3U))
  assert_true(container.has_entry_for_id(4U))
  assert_false(container.has_entry_for_id(5U))
  assert_eq(container.get_first_edge_target_id(2U), 3U)
  assert_eq(container.get_last_edge_source_id(2U), 3U)
}

///|
test "zip geometry preserves positions and directional metrics" {
  let container = @model.CompressedEdgeContainer::new()
  container.compress_edge(
    1U,
    2U,
    20U,
    30U,
    @base.to_alias(5),
    @base.to_alias(8),
    @base.to_alias(50),
    @base.to_alias(80),
  )
  container.compress_edge(
    3U,
    4U,
    20U,
    10U,
    @base.to_alias(7),
    @base.to_alias(11),
    @base.to_alias(70),
    @base.to_alias(110),
  )
  assert_eq(container.get_position_for_id(1U), 99U)
  assert_eq(container.get_position_for_id(3U), 98U)
  assert_eq(container.zip_edges(1U, 3U), 0U)
  assert_true(container.has_zipped_entry_for_forward_id(1U))
  assert_true(container.has_zipped_entry_for_reverse_id(3U))
  assert_eq(container.get_zipped_position_for_forward_id(1U), 0U)
  assert_eq(container.get_zipped_position_for_reverse_id(3U), 0U)

  let data = container.to_segment_data()
  assert_eq(data.get_number_of_geometries(), 1)
  assert_eq(data.get_forward_geometry(0U).iter().to_array(), [10U, 20U, 30U])
  assert_eq(data.get_reverse_geometry(0U).iter().to_array(), [30U, 20U, 10U])
  assert_eq(
    data.get_forward_weights(0U).iter().map(value => value.value()).to_array(),
    [5U, 8U],
  )
  assert_eq(
    data.get_reverse_weights(0U).iter().map(value => value.value()).to_array(),
    [7U, 11U],
  )
  assert_eq(
    data.get_forward_durations(0U).iter().map(value => value.value()).to_array(),
    [50U, 80U],
  )
  assert_eq(
    data.get_reverse_durations(0U).iter().map(value => value.value()).to_array(),
    [70U, 110U],
  )
  assert_eq(data.get_forward_datasources(0U).iter().to_array(), [0, 0])
  assert_eq(data.get_reverse_datasources(0U).iter().to_array(), [0, 0])
}

///|
test "bucket lookup exposes its bucket and missing edges raise a recoverable error" {
  let container = @model.CompressedEdgeContainer::new()
  let caught = try {
    let _ = container.get_bucket_reference(42U)
    false
  } catch {
    @base.Exception(_) => true
  }
  assert_true(caught)
  container.add_uncompressed_edge(7U, 11U, @base.to_alias(3), @base.to_alias(5))
  let bucket = container.get_bucket_reference(7U)
  assert_eq(bucket.length(), 1)
  assert_eq(bucket[0].node_id, 11U)
  assert_true(container.has_entry_for_id(7U))
  assert_eq(container.get_first_edge_target_id(7U), 11U)
}

///|
test "a saved bucket reference sees a merged bucket" {
  let container = @model.CompressedEdgeContainer::new()
  let weight = @base.to_alias(3)
  let duration = @base.to_alias(5)
  container.add_uncompressed_edge(0U, 1U, weight, duration)
  container.add_uncompressed_edge(1U, 2U, weight, duration)
  let bucket : @model.OnewayEdgeBucket = container.get_bucket_reference(0U)
  assert_eq(bucket.length(), 1)
  container.compress_edge(0U, 1U, 1U, 2U, weight, weight, duration, duration)
  assert_eq(bucket.length(), 2)
  assert_eq(bucket.iter().map(edge => edge.node_id).to_array(), [1U, 2U])
}

///|
test "a saved bucket reference sees a newly appended segment" {
  let container = @model.CompressedEdgeContainer::new()
  let weight = @base.to_alias(3)
  let duration = @base.to_alias(5)
  container.add_uncompressed_edge(7U, 11U, weight, duration)
  let bucket : @model.OnewayEdgeBucket = container.get_bucket_reference(7U)
  assert_eq(bucket.length(), 1)
  container.compress_edge(7U, 8U, 11U, 12U, weight, weight, duration, duration)
  assert_eq(bucket.length(), 2)
  assert_eq(bucket[1].node_id, 12U)
}
