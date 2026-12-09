// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/browse_resistant_cache.cpp

///|
fn unit_cost(_value : Int32) -> Int32 {
  1
}

///|
fn int_cache(l1~ : Int32, l2~ : Int32) -> BrowseResistantCache[Int32, Int32] {
  BrowseResistantCache::new(l1, l2, unit_cost)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/lookup_miss" {
  let cache = int_cache(l1=10, l2=40)
  assert_eq(cache.get(42), None)
  assert_eq(cache.size(), 0)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/insert_and_first_lookup_in_l1" {
  let cache = int_cache(l1=10, l2=40)
  cache.insert(1, 100)
  assert_eq(cache.l1_size(), 1)
  assert_eq(cache.l2_size(), 0)
  assert_eq(cache.get(1), Some(100))
  assert_eq(cache.l1_size(), 0)
  assert_eq(cache.l2_size(), 1)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/l2_lru_refresh" {
  let cache = int_cache(l1=10, l2=40)
  cache.insert(1, 100)
  ignore(cache.get(1))
  cache.insert(2, 200)
  ignore(cache.get(2))
  assert_eq(cache.get(1), Some(100))
  assert_eq(cache.l2_size(), 2)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/l1_eviction_removes" {
  let cache = int_cache(l1=2, l2=10)
  cache.insert(1, 100)
  cache.insert(2, 200)
  assert_eq(cache.l1_size(), 2)
  cache.insert(3, 300)
  assert_eq(cache.l1_size(), 2)
  assert_eq(cache.get(1), None)
  assert_eq(cache.get(2), Some(200))
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/l2_eviction_demotes_to_l1" {
  let cache = int_cache(l1=5, l2=2)
  cache.insert(1, 100)
  ignore(cache.get(1))
  cache.insert(2, 200)
  ignore(cache.get(2))
  assert_eq(cache.l2_size(), 2)
  assert_eq(cache.l1_size(), 0)
  cache.insert(3, 300)
  ignore(cache.get(3))
  assert_eq(cache.l2_size(), 2)
  assert_eq(cache.l1_size(), 1)
  assert_eq(cache.get(1), Some(100))
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/memory_budget_enforcement" {
  let string_cost = fn(value : String) -> Int32 { value.length() }
  let cache : BrowseResistantCache[Int32, String] = BrowseResistantCache::new(
    10, 20, string_cost,
  )
  cache.insert(1, "hello")
  cache.insert(2, "world")
  assert_eq(cache.l1_memory_used(), 10)
  cache.insert(3, "foobar")
  assert_true(cache.l1_memory_used() <= 10)
  assert_eq(cache.get(1), None)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/clear_resets_everything" {
  let cache = int_cache(l1=10, l2=40)
  cache.insert(1, 100)
  ignore(cache.get(1))
  cache.insert(2, 200)
  assert_true(cache.size() > 0)
  cache.clear()
  assert_eq(cache.size(), 0)
  assert_eq(cache.l1_memory_used(), 0)
  assert_eq(cache.l2_memory_used(), 0)
  assert_eq(cache.get(1), None)
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/browse_resistance" {
  let cache = int_cache(l1=3, l2=10)
  for key in 0..<20 {
    cache.insert(key, key * 10)
  }
  assert_eq(cache.l2_size(), 0)
  assert_true(cache.l1_size() <= 3)
  cache.insert(100, 999)
  assert_eq(cache.get(100), Some(999))
  assert_eq(cache.l2_size(), 1)
  for key in 20..<40 {
    cache.insert(key, key * 10)
  }
  assert_eq(cache.get(100), Some(999))
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/insert_duplicate_key_updates_value" {
  let cache = int_cache(l1=10, l2=40)
  cache.insert(1, 100)
  assert_eq(cache.size(), 1)
  cache.insert(1, 200)
  assert_eq(cache.size(), 1)
  assert_eq(cache.l1_size(), 1)
  assert_eq(cache.get(1), Some(200))
}

///|
test "unit_tests/util/browse_resistant_cache.cpp::browse_resistant_cache_test/insert_duplicate_key_in_l2_updates_value" {
  let cache = int_cache(l1=10, l2=40)
  cache.insert(1, 100)
  ignore(cache.get(1))
  assert_eq(cache.l2_size(), 1)
  cache.insert(1, 200)
  assert_eq(cache.l2_size(), 0)
  assert_eq(cache.l1_size(), 1)
  assert_eq(cache.get(1), Some(200))
}
