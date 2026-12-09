// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/std_hash.hpp

///|
pub fn hash_combine(seed : Ref[UInt64], value : UInt64) -> Unit {
  seed.val = seed.val ^ (value + 0x9e3779b9 + (seed.val << 6) + (seed.val >> 2))
}

///|
pub fn hash_range(values : ArrayView[UInt64]) -> UInt64 {
  let seed = Ref(0UL)
  for value in values {
    hash_combine(seed, value)
  }
  seed.val
}

///|
pub fn hash_val(first : UInt64, second : UInt64) -> UInt64 {
  let seed = Ref(0UL)
  hash_combine(seed, first)
  hash_combine(seed, second)
  seed.val
}

///|
pub fn apply_tuple(value : (UInt64, UInt64)) -> UInt64 {
  let seed = Ref(0UL)
  seed.val = hash_val(value.0, seed.val)
  seed.val = hash_val(value.1, seed.val)
  seed.val
}
