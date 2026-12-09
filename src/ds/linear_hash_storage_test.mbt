///|
test "linear hash storage probes, updates, and clears entries" {
  let storage : LinearHashStorage[UInt32, UInt32] = LinearHashStorage::new(
    4, 0xffffffff,
  )
  assert_false(storage.contains(1))
  assert_eq(storage.peek_index(1), 0xffffffff)
  storage.set(1, 11)
  storage.set(5, 55)
  storage.set(9, 99)
  assert_true(storage.contains(1))
  assert_true(storage.contains(5))
  assert_true(storage.contains(9))
  assert_eq(storage.peek_index(1), 11)
  assert_eq(storage.peek_index(5), 55)
  assert_eq(storage.peek_index(9), 99)
  storage.set(5, 56)
  assert_eq(storage.peek_index(5), 56)
  storage.clear()
  assert_false(storage.contains(1))
  assert_false(storage.contains(5))
  assert_false(storage.contains(9))
  assert_eq(storage.peek_index(5), 0xffffffff)
  storage.set(9, 90)
  assert_eq(storage.peek_index(9), 90)
}
