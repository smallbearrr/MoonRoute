// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/algorithm.cpp

///|
fn assert_incompatible(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
) -> Unit raise {
  let config = fixture_config(algorithm, dataset)
  let result = Ok(@osrm_api.OSRM::new(config)) catch { error => Err(error) }
  match result {
    Err(@base.Exception(_)) => ()
    Err(error) => raise error
    Ok(engine) => {
      engine.close()
      fail("expected an incompatible algorithm exception")
    }
  }
}

///|
test "unit_tests/library/algorithm.cpp::table/test_incompatible_with_ch" {
  assert_incompatible(CH, "mld")
}

///|
test "unit_tests/library/algorithm.cpp::table/test_incompatible_with_mld" {
  assert_incompatible(MLD, "ch")
}
