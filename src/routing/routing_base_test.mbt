// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base.hpp, src/engine/routing_algorithms/routing_base.cpp

///|
test "shared segment forces a step despite positive combined seed weight" {
  let source = @engine_types.PhantomNode::new()
  source.forward_segment_id = @base.SegmentID::new(1, true)
  source.reverse_segment_id = @base.SegmentID::new(2, true)
  source.is_valid_forward_source = true
  source.is_valid_reverse_source = true
  source.forward_weight = @base.to_alias(20)
  source.forward_weight_offset = @base.to_alias(10)
  source.reverse_weight = @base.to_alias(40)
  source.approach_weight = @base.to_alias(50)
  let target = @engine_types.PhantomNode::new()
  target.forward_segment_id = source.forward_segment_id
  target.reverse_segment_id = source.reverse_segment_id
  target.is_valid_forward_target = true
  target.is_valid_reverse_target = true
  target.forward_weight = @base.to_alias(10)
  target.reverse_weight = @base.to_alias(15)
  let candidates : @engine_types.PhantomEndpointCandidates = {
    source_phantoms: [target, source],
    target_phantoms: [source, target],
  }

  let force_nodes = @routing.get_force_step_nodes(candidates)
  assert_eq(force_nodes, [1U, 2U])
  let selected = @routing.endpoints_from_candidates(candidates, [1U])
  assert_eq(selected.source_phantom.forward_weight.value(), 20)
  assert_eq(selected.target_phantom.forward_weight.value(), 10)
  source.forward_weight = @base.to_alias(21)
  assert_eq(selected.source_phantom.forward_weight.value(), 20)

  let forward : @engine_types.QueryHeap = @ds.QueryHeap::new(3)
  let reverse : @engine_types.QueryHeap = @ds.QueryHeap::new(3)
  @routing.insert_candidate_nodes_in_heaps(forward, reverse, candidates)
  assert_eq(forward.size(), 2)
  assert_eq(reverse.size(), 2)
  assert_eq(forward.get_key(1).value(), 19)
  assert_eq(reverse.get_key(1).value(), 10)
  let source_seed = forward.get_heap_node(1)
  let target_seed = reverse.get_heap_node(1)
  assert_true(
    @routing.should_force_step(force_nodes[:], source_seed, target_seed),
  )
  forward.set_data(1, @engine_types.HeapData::new(0))
  assert_false(
    @routing.should_force_step(
      force_nodes[:],
      forward.get_heap_node(1),
      target_seed,
    ),
  )
}

///|
test "many-to-many heap seeds carry directional costs and the approach charge" {
  let phantom = @engine_types.PhantomNode::new()
  phantom.reverse_segment_id = @base.SegmentID::new(1, true)
  phantom.is_valid_reverse_source = true
  phantom.is_valid_reverse_target = true
  phantom.reverse_weight = @base.to_alias(7)
  phantom.reverse_weight_offset = @base.to_alias(3)
  phantom.reverse_duration = @base.to_alias(9)
  phantom.reverse_duration_offset = @base.to_alias(2)
  phantom.reverse_distance = @base.to_alias(4.0)
  phantom.reverse_distance_offset = @base.to_alias(1.0)
  phantom.approach_weight = @base.to_alias(8)
  phantom.approach_duration = @base.to_alias(6)
  phantom.approach_distance = @base.to_alias(2.0)
  let source_heap : @engine_types.ManyToManyQueryHeap = @ds.QueryHeap::new(2)
  let target_heap : @engine_types.ManyToManyMLDQueryHeap = @ds.QueryHeap::new(2)
  @routing.insert_source_in_heap(source_heap, [phantom])
  @routing.insert_target_in_heap(target_heap, [phantom])
  assert_eq(source_heap.size(), 1)
  assert_eq(target_heap.size(), 1)
  let source = source_heap.get_heap_node(1)
  assert_eq(source.weight.value(), -2)
  assert_eq(source.data.parent, 1)
  assert_eq(source.data.duration.value(), -5)
  assert_eq(source.data.distance.value(), -3.0)
  assert_eq(source.data.approach.value(), 8)
  let target = target_heap.get_heap_node(1)
  assert_eq(target.weight.value(), 18)
  assert_eq(target.data.parent, 1)
  assert_false(target.data.from_clique_arc)
  assert_eq(target.data.duration.value(), 17)
  assert_eq(target.data.distance.value(), 7.0)
  assert_eq(target.data.approach.value(), 8)
}
