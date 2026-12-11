// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
pub fn hardware_concurrency() -> UInt32 {
  hardware_concurrency_impl()
}
