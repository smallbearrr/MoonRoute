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
