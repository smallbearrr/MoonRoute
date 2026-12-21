// MoonRoute infrastructure, no OSRM source.

///|
test "twelve worker contraction writes the same hierarchy bytes as serial" {
  let node_count = 32_768U
  let serial_graph = parallel_test_graph(node_count)
  let (serial_query_graph, serial_filters) = @contract.contract_full_graph(
    serial_graph,
    workers=1,
  )
  let serial_bytes = filtered_hierarchy_bytes(
    serial_query_graph, serial_filters,
  )

  let parallel_graph = parallel_test_graph(node_count)
  let (parallel_query_graph, parallel_filters) = @contract.contract_full_graph(
    parallel_graph,
    workers=12,
  )
  let parallel_bytes = filtered_hierarchy_bytes(
    parallel_query_graph, parallel_filters,
  )

  assert_eq(parallel_bytes.length(), serial_bytes.length())
  assert_true(parallel_bytes == serial_bytes)
}
