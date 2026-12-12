// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/plugins/match.cpp

///|
test "match keeps the nearest candidate for each segment pair and splits directions" {
  let phantom_node = {
    ..@engine_types.PhantomNode::new(),
    forward_segment_id: @base.SegmentID::new(3U, true),
    reverse_segment_id: @base.SegmentID::new(9U, true),
  }
  let candidates : CandidateLists = [
    [{ phantom_node, distance: 20.0, }, { phantom_node, distance: 2.0, }],
  ]
  let coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  filter_candidates([coordinate], candidates)
  let filtered = candidates[0]
  assert_eq(filtered.map(candidate => candidate.distance), [2.0, 2.0])
  assert_true(filtered[0].phantom_node.forward_segment_id.enabled)
  assert_false(filtered[0].phantom_node.reverse_segment_id.enabled)
  assert_false(filtered[1].phantom_node.forward_segment_id.enabled)
  assert_true(filtered[1].phantom_node.reverse_segment_id.enabled)
  assert_true(phantom_node.forward_segment_id.enabled)
  assert_true(phantom_node.reverse_segment_id.enabled)
}
