// MoonRoute infrastructure, no OSRM source.

///|
test "edge preparation preserves parallel edge selection and order" {
  let random = @random.Rand::chacha8(seed=b"customizer-parallel-edge-order!!")
  let edges = Array::makei(4096, turn => {
    @model.EdgeBasedEdge::with_values(
      random.uint(limit=12),
      random.uint(limit=12),
      turn.reinterpret_as_uint(),
      @base.to_alias(random.int(limit=7) - 3),
      @base.to_alias(turn + 1),
      @base.to_alias(Float::from_int(turn) / 7.0F),
      random.boolean(),
      random.boolean(),
    )
  })
  let expected : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    edges[:],
  )
  let actual = prepare_customizer_edges(edges[:])
  assert_eq(actual.length(), expected.length())
  for index in 0..<expected.length() {
    let left = actual[index]
    let right = expected[index]
    assert_eq(left.source, right.source)
    assert_eq(left.target, right.target)
    assert_true(left.data.base == right.data.base)
  }
}
