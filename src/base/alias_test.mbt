// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/alias.hpp

///|
struct DoubleTag {}

///|
test "double_alias_supports_scalar_multiplication_and_division" {
  let value : Alias[Double, DoubleTag] = to_alias(6.0)
  assert_eq(value.mul_double(3.0).value(), 18.0)
  assert_eq(value.div_double(3.0).value(), 2.0)
}
