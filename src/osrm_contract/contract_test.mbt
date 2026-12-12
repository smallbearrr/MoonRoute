// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/contract.cpp

///|
test "unit_tests/library/contract.cpp::library_contract/test_contract_with_invalid_config" {
  let config = @osrm_contract.ContractorConfig::new()
  config.requested_num_threads = @platform.hardware_concurrency()
  let result = Ok(@osrm_contract.contract(config)) catch { error => Err(error) }
  assert_true(result is Err(_))
}
