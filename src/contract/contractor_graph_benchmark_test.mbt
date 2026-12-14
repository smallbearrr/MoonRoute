// MoonRoute infrastructure, no OSRM source.

///|
test "contractor fixed seed graph contraction benchmark" {
  let node_count = 96U
  let edges : Array[@contract.ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for node in 0U..<node_count {
    let target = (node + 1U) % node_count
    let weight = 80 + node.reinterpret_as_int() % 40
    let data = @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight + 3),
      @base.to_alias(1.25F),
      1,
      10000U + node,
      false,
      true,
      true,
    )
    edges.push({ source: node, target, data, })
  }
  for index in 0..<520 {
    seed = seed * 1664525U + 1013904223U
    let source = seed % node_count
    seed = seed * 1664525U + 1013904223U
    let target = seed % node_count
    let weight = ((seed >> 8) % 500U).reinterpret_as_int() + 1
    let data = @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight + 3),
      @base.to_alias(1.25F),
      1,
      index.reinterpret_as_uint(),
      false,
      true,
      true,
    )
    edges.push({ source, target, data, })
  }
  let graph = @contract.to_contractor_graph(node_count, edges[:])
  let policy = @base.get_instance()
  let was_muted = policy.is_mute()
  let old_level = policy.get_level()
  defer {
    policy.set_level(old_level)
    if was_muted {
      policy.mute()
    }
  }
  policy.unmute()
  policy.set_level(LogInfo)
  let start = @bench.monotonic_clock_start()
  ignore(@contract.contract_graph(graph))
  let elapsed_us = @bench.monotonic_clock_end(start)
  let result : Array[@ch_data.QueryEdge] = @contract.to_edges(graph)
  let mut fingerprint = 14695981039346656037UL
  for edge in result {
    let data = edge.data
    for
      word in [
        edge.source,
        edge.target,
        data.turn_id,
        @base.from_alias(data.weight).reinterpret_as_uint(),
        data.duration.reinterpret_as_uint(),
        @base.from_alias(data.distance).reinterpret_as_uint(),
        data.forward,
        data.backward,
        if data.shortcut {
          1U
        } else {
          0U
        },
      ] {
      fingerprint = (fingerprint ^ word.to_uint64()) * 1099511628211UL
    }
  }
  assert_eq(fingerprint, 4362016357341265432UL)
  @base.Log::new(LogInfo)
  .write(
    "fixed-seed contraction: \{node_count} nodes, \{edges.length()} input edges, \{elapsed_us} us, \{result.length()} output edges, fingerprint \{fingerprint}",
  )
  .flush()
}
