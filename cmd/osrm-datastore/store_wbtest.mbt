// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/store.cpp
// Original copyright notice retained below.

///|
test "datastore accepts a detached negative wait time and multiple datasets" {
  let options = generate_data_store_options([
    "osrm-datastore", "-b", "network.osrm", "--max-wait", "-2", "--dataset-name",
    "traffic", "--only-metric", "--list=false", "--disable-feature-dataset", "route_steps",
    "ROUTE_GEOMETRY",
  ]).unwrap()
  assert_eq(options.base_path, "network.osrm")
  assert_eq(options.max_wait, -2)
  assert_eq(options.dataset_name, "traffic")
  assert_true(options.only_metric)
  assert_false(options.list_datasets)
  assert_false(options.list_blocks)
  assert_true(
    options.disabled_feature_datasets
    is [@base.ROUTE_STEPS, @base.ROUTE_GEOMETRY],
  )
}

///|
test "datastore preserves an unrecognized feature's runtime error code" {
  try {
    ignore(
      generate_data_store_options([
        "osrm-datastore", "--list", "--disable-feature-dataset", "unknown",
      ]),
    )
    fail("expected a feature dataset error")
  } catch {
    @base.RuntimeError::RuntimeError(@base.UnknownFeatureDataset, message) =>
      assert_true(message.contains("unknown"))
    error => raise error
  }
}
