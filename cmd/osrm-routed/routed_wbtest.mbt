// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
test "routed configures routing limits and derives HTTP request limits" {
  let (status, options) = generate_server_program_options([
    "osrm-routed", "--trial", "--mmap", "map.osrm", "--algorithm", "mLd", "--max-viaroute-size",
    "1000", "--max-table-size", "-1", "--max-matching-radius", "unlimited", "--default-radius",
    "25m", "--disable-feature-dataset", "route_steps", "ROUTE_GEOMETRY",
  ])
  assert_eq(status, INIT_OK_START_ENGINE)
  guard options is Some(options) else { fail("expected routing options") }
  assert_true(options.trial)
  assert_true(options.config.use_mmap)
  assert_false(options.config.use_shared_memory)
  assert_eq(options.base_path, "map.osrm")
  assert_true(options.config.algorithm is @osrm_api.Algorithm::MLD)
  assert_eq(options.config.max_locations_distance_table, -1)
  assert_eq(options.config.max_radius_map_matching, -1.0)
  assert_eq(options.config.default_radius, 25.0)
  assert_true(
    options.config.disable_feature_dataset[:]
    is [@base.ROUTE_STEPS, @base.ROUTE_GEOMETRY],
  )
  assert_eq(options.max_header_size, 49024U)
  assert_eq(options.max_body_size, 1048576UL)
}

///|
test "routed accepts explicit Boolean values and header and body limits" {
  let (status, options) = generate_server_program_options([
    "osrm-routed", "-s", "--trial=false", "--keepalive-timeout", "-2", "--max-header-size",
    "5000", "--max-request-body-size", "4294967296",
  ])
  assert_eq(status, INIT_OK_START_ENGINE)
  guard options is Some(options) else { fail("expected routing options") }
  assert_false(options.trial)
  assert_true(options.config.use_shared_memory)
  assert_eq(options.keepalive_timeout, -2)
  assert_eq(options.max_header_size, 5000U)
  assert_eq(options.max_body_size, 4294967296UL)
}

///|
test "radius conversion follows decimal and hexadecimal prefixes" {
  assert_eq(validate_double("  +.25e2meters"), 25.0)
  assert_eq(validate_double("0x1.9p4m"), 25.0)
  assert_eq(validate_double("0x19m"), 25.0)
  try {
    ignore(validate_double("UNLIMITED"))
    fail("expected invalid radius")
  } catch {
    @cli.InvalidArgument => ()
    error => raise error
  }
}

///|
test "routed handles early exits and returns the algorithm error code" {
  assert_eq(run_routed(["osrm-routed", "-h"]), 0)
  assert_eq(run_routed(["osrm-routed", "--list-inputs"]), 0)
  assert_eq(run_routed(["osrm-routed", "--bogus"]), 1)
  assert_eq(run_routed(["osrm-routed", "--shared-memory", "map.osrm"]), 0)
  try {
    ignore(run_routed(["osrm-routed", "--algorithm", "invalid"]))
    fail("expected an unknown algorithm error")
  } catch {
    @base.RuntimeError::RuntimeError(@base.UnknownAlgorithm, _) => ()
    error => raise error
  }
}

///|
test "routed initializes a trial and shuts down after a termination event" {
  let directory = "cmd/osrm-routed/.test-lifecycle-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let base = directory + "/map.osrm"
  defer {
    remove_snapping_test_files(base)
    ignore(@sys.fs_rmdir(directory))
  }
  prepare_routing_test_dataset(directory)
  assert_eq(
    run_routed([
      "osrm-routed", base, "--trial", "--ip", "127.0.0.1", "--port", "0",
    ]),
    0,
  )
  let (status, options) = generate_server_program_options([
    "osrm-routed", base, "--ip", "127.0.0.1", "--port", "0",
  ])
  assert_eq(status, INIT_OK_START_ENGINE)
  guard options is Some(options) else { fail("expected routing options") }
  options.config.storage_config = @osrm_api.StorageConfig::from_path(base)
  assert_eq(run_routed_io(() => run_server(options, () => 15)), 0)
}
