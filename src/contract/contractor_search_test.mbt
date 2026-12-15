// MoonRoute infrastructure, no OSRM source.

///|
test "witness search decreases the key of a node inserted after settlement" {
  let edges : Array[@contract.ContractorEdge] = []
  for
    (source, target, weight) in [
      (0U, 1U, 1),
      (0U, 2U, 2),
      (1U, 3U, 10),
      (2U, 3U, 2),
      (3U, 4U, 1),
    ] {
    let data = @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight),
      @base.to_alias(1.0F),
      1U,
      0U,
      false,
      true,
      false,
    )
    edges.push({ source, target, data, })
  }
  let graph = @contract.ContractorGraph::from_edges(5U, edges[:])
  let heap : @contract.ContractorHeap = @ds.QueryHeap::new(5)
  heap.insert(4U, @base.invalid_edge_weight, true)
  @contract.search(
    heap,
    graph,
    0U,
    Array::make(5, true),
    1U,
    5,
    @base.to_alias(5),
    @base.SPECIAL_NODEID,
  )
  assert_eq(heap.get_key(3U).value(), 4)
  assert_eq(heap.get_key(4U).value(), 5)
  assert_true(heap.was_removed(4U))
}
