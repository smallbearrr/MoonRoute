// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/offline_facade.cpp

///|
test "unit_tests/engine/offline_facade.cpp::offline_facade/facade_uncompressed_methods" {
  let weights : @model.SegmentWeightVector = @ds.PackedVector::new(
    width=@base.SEGMENT_WEIGHT_BITS,
  )
  let durations : @model.SegmentDurationVector = @ds.PackedVector::new(
    width=@base.SEGMENT_DURATION_BITS,
  )
  let segments = @model.SegmentDataContainerImpl::new(
    [0U, 1U],
    [0U],
    weights,
    weights,
    durations,
    durations,
    [],
    [],
  )
  assert_eq(segments.get_forward_geometry(0).length(), 1)
  assert_eq(segments.get_reverse_geometry(0).length(), 1)
  assert_eq(segments.get_forward_weights(0).length(), 0)
  assert_eq(segments.get_reverse_weights(0).length(), 0)
  assert_eq(segments.get_forward_durations(0).length(), 0)
  assert_eq(segments.get_reverse_durations(0).length(), 0)
  assert_eq(segments.get_forward_datasources(0).length(), 0)
  assert_eq(segments.get_reverse_datasources(0).length(), 0)
}

///|
test "unit_tests/engine/offline_facade.cpp::offline_facade/insert_or_update_skips_removed_nodes" {
  let heap : @engine_types.MLDQueryHeap = @ds.QueryHeap::new(4)
  let initial_data = @engine_types.MultiLayerDijkstraHeapData::new(
    @base.SPECIAL_NODEID,
    false,
  )
  let updated_data = @engine_types.MultiLayerDijkstraHeapData::new(1, true)
  heap.insert(1, @base.to_alias(10), initial_data)
  assert_eq(heap.delete_min(), 1U)
  assert_true(heap.was_removed(1))
  @routing.insert_or_update(heap, 1, @base.to_alias(5), updated_data)
  assert_true(heap.was_removed(1))
  assert_eq(@base.from_alias(heap.get_key(1)), 10)
  let entry = heap.get_heap_node_if_was_inserted(1).unwrap()
  assert_eq(entry.data.parent, @base.SPECIAL_NODEID)
  assert_false(entry.data.from_clique_arc)
}
