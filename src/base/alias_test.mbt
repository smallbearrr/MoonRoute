// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/alias.hpp

///|
struct DoubleTag {}

///|
test "double_alias_supports_scalar_multiplication_and_division" {
  let value : Alias[Double, DoubleTag] = to_alias(6.0)
  assert_eq(value.mul_double(3.0).value(), 18.0)
  assert_eq(value.div_double(3.0).value(), 2.0)
}

///|
test "alias_values_in_arrays_keep_comparison_and_hash_behavior" {
  let values : Array[Alias[Int32, DoubleTag]] = [
    to_alias(7),
    to_alias(9),
    to_alias(7),
  ]
  assert_eq(values[0].value(), 7)
  assert_true(values[0] < values[1])
  assert_true(values[0] == values[2])
  assert_eq(@base.hash(values[0]), @base.hash(values[2]))
  assert_eq(@base.hash(values[0]), Hash::hash(7))
}
