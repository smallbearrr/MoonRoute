// MoonRoute infrastructure, no OSRM source.

///|
fn fixed_seed_contract_graph() -> @contract.ContractorGraph {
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
  @contract.to_contractor_graph(node_count, edges[:])
}

///|
fn read_hsgr_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.read_bytes(reader.get_size().to_int())
}

///|
test "fixed seed contraction writes the expected hierarchy bytes" {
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
  let expected = read_hsgr_bytes(
    "src/contract/testdata/medium-random.osrm.hsgr",
  )
  let path = "contractor_graph_fixed_seed.osrm.hsgr"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for workers in [1, 2, 4, 8] {
    let graph = fixed_seed_contract_graph()
    let (query_graph, filters) = @contract.contract_full_graph(graph, workers~)
    let edge_filter : @base.Vector[@base.Vector[Bool]] = @base.Vector::new()
    for filter in filters {
      edge_filter.push(@base.Vector::new(data=filter))
    }
    let metrics : Map[String, @ch_data.ContractedMetric] = Map([
      ("duration", { graph: query_graph, edge_filter, }),
    ])
    @ch_data.write_graph(path, metrics, 0x5eed1234U)
    let actual = read_hsgr_bytes(path)
    assert_eq(actual.to_array(), expected.to_array())
    let mut fingerprint = 14695981039346656037UL
    for byte in actual {
      fingerprint = (fingerprint ^ byte.to_uint64()) * 1099511628211UL
    }
    assert_eq(fingerprint, 14366104054858244019UL)
  }
}
