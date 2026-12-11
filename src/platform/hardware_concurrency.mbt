// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
/// Returns the number of online processors, corresponding to std::thread::hardware_concurrency().
pub fn hardware_concurrency() -> UInt32 {
  @sys.hardware_concurrency()
}

///|
test "hardware concurrency reports an available native processor" {
  assert_true(hardware_concurrency() >= 1U)
}
