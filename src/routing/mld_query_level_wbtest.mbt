// MoonRoute infrastructure, no OSRM source.

///|
test "MLD indexed levels match every enabled segment across partition prefixes" {
  let fine = Array::makei(1000, i => (i / 5).reinterpret_as_uint())
  let coarse = Array::makei(1000, i => (i / 25).reinterpret_as_uint())
  let packed = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [fine[:], coarse[:]],
    [200U, 40U],
  )
  let partition = @mld_data.MultiLevelPartitionView::new(
    @mld_data.PartitionStorage::level_data(packed),
    @base.VectorView::new(
      @mld_data.PartitionStorage::partition(packed).to_owned(),
    ),
    @base.VectorView::new([]),
  )
  fn endpoint(forward : UInt32, reverse : UInt32) -> @engine_types.PhantomNode {
    let phantom = @engine_types.PhantomNode::new()
    phantom.forward_segment_id = @base.SegmentID::new(
      forward,
      forward != @base.SPECIAL_SEGMENTID,
    )
    phantom.reverse_segment_id = @base.SegmentID::new(
      reverse,
      reverse != @base.SPECIAL_SEGMENTID,
    )
    phantom
  }
  let off = @base.SPECIAL_SEGMENTID
  let candidates = [
    [endpoint(500, 501), endpoint(off, off)],
    [endpoint(750, off), endpoint(off, 100)],
    [endpoint(900, 250)],
    [endpoint(999, off)],
  ]
  // Seven enabled segments fall back to scanning. Repeating a list crosses
  // the threshold, with equal partitions and unsorted IDs on both sides.
  assert_true(
    MLDQueryLevelIndex::new(partition, candidates, 0, [1, 2, 3], ()) is None,
  )
  let index = MLDQueryLevelIndex::new(partition, candidates, 0, [1, 2, 1], ()).unwrap()
  assert_eq(index.endpoint_nodes.length(), 8)
  for node in 0U..<1000U {
    let mut expected = @base.INVALID_LEVEL_ID
    for endpoint in [500U, 501U, 750U, 100U, 900U, 250U] {
      expected = expected.min(
        partition.get_highest_different_level(endpoint, node),
      )
    }
    assert_eq(index.level(node, ()), expected)
  }
}
