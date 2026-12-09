// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/std_hash.hpp

///|
test "tuple_hash_updates_the_seed_for_each_element" {
  let first = 1UL
  let second = 2UL
  assert_eq(
    apply_tuple((first, second)),
    hash_val(second, hash_val(first, 0UL)),
  )
}
