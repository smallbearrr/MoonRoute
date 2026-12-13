// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
test "hardware concurrency reports an available native processor" {
  assert_true(@platform.hardware_concurrency() >= 1U)
}
