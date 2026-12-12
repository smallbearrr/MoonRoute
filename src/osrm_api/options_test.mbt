// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/options.cpp

///|
test "unit_tests/library/options.cpp::options/test_ch" {
  let engine = @osrm_api.OSRM::new(
    fixture_config(@osrm_api.Algorithm::CH, "ch"),
  )
  engine.close()
}

///|
test "unit_tests/library/options.cpp::options/test_mld" {
  let engine = @osrm_api.OSRM::new(
    fixture_config(@osrm_api.Algorithm::MLD, "mld"),
  )
  engine.close()
}
