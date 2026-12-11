///|
test "disabled dataset error retains its dataset and message" {
  let error = @base.DisabledDatasetException::new("TurnData")
  assert_eq(error.dataset(), "TurnData")
  assert_eq(
    error.what(),
    "DisabledDatasetException: Your query tried to access the disabled dataset TurnData. Please check your configuration: https://github.com/Project-OSRM/osrm-backend/wiki/Disabled-Datasets",
  )
}
