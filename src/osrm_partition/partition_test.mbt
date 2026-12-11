// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/partition.cpp

///|
test "unit_tests/library/partition.cpp::library_partition/test_partition_with_invalid_config" {
  let config = @osrm_partition.PartitionerConfig::new()
  config.set_requested_num_threads(1U)
  let result = Ok(@osrm_partition.partition(config)) catch {
    error => Err(error)
  }
  assert_true(result is Err(_))
}
