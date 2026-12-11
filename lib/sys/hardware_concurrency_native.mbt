// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
extern "c" fn hardware_concurrency_ffi() -> UInt32 = "moonroute_hardware_concurrency"

///|
fn hardware_concurrency_impl() -> UInt32 {
  hardware_concurrency_ffi()
}
