// MoonRoute infrastructure, no OSRM source.

///|
test "graph edge records remain addressable across byte blocks" {
  let edge_count = QUERY_EDGE_BLOCK_RECORDS + 1
  let nodes = "/graph/node_array"
  let edges = "/graph/edge_array"
  let layout = @io.ContiguousDataLayout::new()
  layout.set_block(nodes, @io.Block::with_byte_size(2UL, 8UL))
  layout.set_block(
    edges,
    @io.Block::with_byte_size(
      edge_count.to_uint64(),
      edge_count.to_uint64() * 8UL,
    ),
  )
  let address = @sys.mem_alloc_zeroed(
    layout.get_size_of_layout().reinterpret_as_int64(),
  )
  defer @sys.mem_free(address)
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  let node_address = index.get_block_ptr(nodes).reinterpret_as_int64()
  let edge_address = index.get_block_ptr(edges).reinterpret_as_int64()
  let sentinel = @io.Bytewise::to_bytes(edge_count)
  @sys.shm_write(node_address, 4, sentinel, 4)
  let records = @io.Bytewise::to_bytes([11U, 12U, 13U, 14U])
  @sys.shm_write(edge_address, (edge_count - 2) * 8, records, 16)

  let graph = QueryGraphBlocks::load(index, "/graph", 8)
  assert_eq(graph.node_count(), 1U)
  assert_eq(graph.first_edge(1U), edge_count)
  assert_eq(graph.target((edge_count - 2).reinterpret_as_uint()), 11U)
  let last = (edge_count - 1).reinterpret_as_uint()
  assert_eq(graph.target(last), 13U)
  let bytes = graph.edge_block(last)
  let offset = graph.edge_offset(last)
  assert_eq(bytes.unsafe_read_uint32_le(offset + 4), 14U)
}

///|
test "CH edge block iteration end does not overflow at the Int32 limit" {
  let edge_count_limit = 2147483647
  let final_block_start = 2047 * QUERY_EDGE_BLOCK_RECORDS
  assert_eq(
    query_edge_block_run_end(final_block_start, edge_count_limit),
    edge_count_limit,
  )
  assert_eq(
    query_edge_block_run_end(
      QUERY_EDGE_BLOCK_RECORDS - 1,
      QUERY_EDGE_BLOCK_RECORDS + 1,
    ),
    QUERY_EDGE_BLOCK_RECORDS,
  )
  assert_eq(
    query_edge_block_run_end(
      QUERY_EDGE_BLOCK_RECORDS,
      QUERY_EDGE_BLOCK_RECORDS + 1,
    ),
    QUERY_EDGE_BLOCK_RECORDS + 1,
  )
}

///|
test "CH routing edge range is bounded by logical and stored edge counts" {
  assert_true(query_edge_range_is_valid(0, 0, 0U, 0U))
  assert_true(
    query_edge_range_is_valid(
      QUERY_EDGE_BLOCK_RECORDS - 1,
      QUERY_EDGE_BLOCK_RECORDS + 1,
      (QUERY_EDGE_BLOCK_RECORDS + 1).reinterpret_as_uint(),
      (QUERY_EDGE_BLOCK_RECORDS + 2).reinterpret_as_uint(),
    ),
  )
  assert_false(query_edge_range_is_valid(0, 2, 1U, 3U))
  assert_false(query_edge_range_is_valid(0, 2, 3U, 1U))
  assert_false(query_edge_range_is_valid(2, 1, 3U, 3U))
  assert_false(query_edge_range_is_valid(-1, 0, 1U, 1U))
}

///|
test "CH routing edge visitor preserves records across a block boundary" {
  let first_edge = QUERY_EDGE_BLOCK_RECORDS - 1
  let edge_count = QUERY_EDGE_BLOCK_RECORDS + 1
  let stored_edge_count = edge_count + 1
  let filter_words = (edge_count + 63) / 64
  let nodes = "/ch/metrics/metric/contracted_graph/node_array"
  let edges = "/ch/metrics/metric/contracted_graph/edge_array"
  let filter = "/ch/metrics/metric/exclude/0/edge_filter"
  let layout = @io.ContiguousDataLayout::new()
  layout.set_block(nodes, @io.Block::with_byte_size(3UL, 12UL))
  layout.set_block(
    edges,
    @io.Block::with_byte_size(
      stored_edge_count.to_uint64(),
      stored_edge_count.to_uint64() * 20UL,
    ),
  )
  layout.set_block(
    filter,
    @io.Block::with_byte_size(
      edge_count.to_uint64(),
      filter_words.to_uint64() * 8UL,
    ),
  )
  let address = @sys.mem_alloc_zeroed(
    layout.get_size_of_layout().reinterpret_as_int64(),
  )
  defer @sys.mem_free(address)
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  let node_address = index.get_block_ptr(nodes).reinterpret_as_int64()
  let edge_address = index.get_block_ptr(edges).reinterpret_as_int64()
  let filter_address = index.get_block_ptr(filter).reinterpret_as_int64()
  @sys.shm_write(node_address, 0, @io.Bytewise::to_bytes(first_edge), 4)
  @sys.shm_write(node_address, 4, @io.Bytewise::to_bytes(edge_count), 4)
  @sys.shm_write(node_address, 8, @io.Bytewise::to_bytes(edge_count), 4)
  let records = @io.Bytewise::to_bytes([
    17U, 0U, 6U, 0x40000000U, 0U, 18U, 0U, 8U, 0x80000000U, 0U,
  ])
  @sys.shm_write(edge_address, first_edge * 20, records, 40)
  @sys.shm_write(
    filter_address,
    (first_edge + 1) / 64 * 8,
    @io.Bytewise::to_bytes(1UL),
    8,
  )

  let graph = QueryCHGraph::load(index, "metric", 0)
  let values : Array[CHRoutingEdgeValue] = []
  graph.visit_routing_edges(0U, value => {
    values.push(value)
    true
  })
  assert_eq(values.length(), 1)
  assert_eq(values[0].edge, first_edge.reinterpret_as_uint() + 1U)
  assert_eq(values[0].target, 18U)
  assert_eq(values[0].weight, 8)
  assert_eq(values[0].forward, 0U)
  assert_eq(values[0].backward, 1U)
}
