///|
test "large byte counts are bounded by element count" {
  assert_eq(mapping_element_count(2147483648L, 16), 134217728)
  assert_eq(mapping_element_count(2147483649L, 16), 134217728)
}
