///|
test "make_block scales byte size by element width" {
  let block = make_block(3UL, (None : UInt32?))
  assert_eq(block.num_entries, 3UL)
  assert_eq(block.byte_size, 12UL)
  assert_eq(block.offset, 0UL)
}
