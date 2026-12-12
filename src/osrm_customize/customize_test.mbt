// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/customize.cpp

///|
test "unit_tests/library/customize.cpp::library_customize/test_customize_with_invalid_config" {
  let config = @osrm_customize.CustomizationConfig::new()
  config.requested_num_threads = @platform.hardware_concurrency()
  let result = Ok(@osrm_customize.customize(config)) catch {
    error => Err(error)
  }
  assert_true(result is Err(_))
}
