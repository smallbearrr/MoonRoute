// MoonRoute infrastructure, no OSRM source.

///|
test "geometric growth copies a bounded amount at three scales" {
  for size in [1024, 10000, 100000] {
    let builder = Builder::new(initial_size=8)
    let vector = builder.create_vector_u8(Array::make(size, b'\x2a'))
    builder.start_table()
    builder.add_offset(0, vector)
    let root = builder.end_table()
    builder.finish(root)
    let message_size = builder.finished_size()
    assert_eq(builder.data.length(), message_size)
    assert_true(builder.expansion_count > 0)
    assert_true(builder.moved_bytes < builder.storage.length())
    assert_true(builder.storage.length() < message_size * 2)
    assert_eq(root_table(builder.finished_bytes()[:]).vector_len(0), size)
  }
}
