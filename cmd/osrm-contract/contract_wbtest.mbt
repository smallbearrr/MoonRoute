// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/contract.cpp

///|
test "contract options populate the contractor and updater configurations" {
  let config = @osrm_contract.ContractorConfig::new()
  let result = parse_arguments(
    [
      "osrm-contract", "-i", "input map.osrm", "-o", "output map.osrm", "-t+4", "-l",
      "DEBUG", "--segment-speed-file", "first speeds.csv", "--segment-speed-file=second speeds.csv",
      "--turn-penalty-file=first turns.csv", "--turn-penalty-file", "second turns.csv",
      "--edge-weight-updates-over-factor", "2.5", "--parse-conditionals-from-now",
      "4294967296", "--time-zone-file", "time zones.geojson",
    ],
    config,
  )
  assert_true(result is (Ok, Some("DEBUG")))
  assert_eq(config.base_path, "input map.osrm")
  assert_eq(config.output_path, "output map.osrm")
  assert_eq(config.requested_num_threads, 4U)
  let updater = config.updater_config
  assert_eq(updater.segment_speed_lookup_paths, [
    "first speeds.csv", "second speeds.csv",
  ])
  assert_eq(updater.turn_penalty_lookup_paths, [
    "first turns.csv", "second turns.csv",
  ])
  assert_eq(updater.log_edge_updates_factor, 2.5)
  assert_eq(updater.valid_now, 4294967296L)
  assert_eq(updater.tz_file_path, "time zones.geojson")
}

///|
test "defaults and separate signed numeric operands preserve value semantics" {
  let config = @osrm_contract.ContractorConfig::new()
  let result = parse_arguments(
    [
      "osrm-contract", "--edge-weight-updates-over-factor", "-0.5", "--parse-conditionals-from",
      "-1", "--", "-input.osrm",
    ],
    config,
  )
  assert_true(result is (Ok, Some("INFO")))
  assert_eq(config.base_path, "-input.osrm")
  assert_eq(config.requested_num_threads, @platform.hardware_concurrency())
  assert_eq(config.updater_config.log_edge_updates_factor, -0.5)
  assert_eq(config.updater_config.valid_now, -1L)
  assert_true(
    parse_arguments(["osrm-contract", "--help", "--threads=0xff"], config)
    is (Fail, None),
  )
}

///|
test "input listing preserves order and suppresses duplicates across configurations" {
  assert_eq(
    list_input_files(),
    [
      ".osrm.ebg", ".osrm.ebg_nodes", ".osrm.properties", ".osrm.turn_weight_penalties",
      ".osrm.turn_duration_penalties", ".osrm.turn_penalties_index", ".osrm.nbg_nodes",
      ".osrm.geometry", ".osrm.fileIndex", ".osrm.restrictions", ".osrm.enw",
    ]
    .map(extension => "required " + extension + "\n")
    .join(""),
  )
}

///|
test "output base path removes the first match of the highest priority extension" {
  assert_eq(
    output_base_path("district.osrm/roads.osm.pbf"),
    "district.osrm/roads",
  )
  assert_eq(output_base_path("roads.osrm.copy.osrm"), "roads.copy.osrm")
  assert_eq(output_base_path("roads"), "roads")
}

///|
test "an empty output path selects the input base" {
  let config = @osrm_contract.ContractorConfig::new()
  let result = parse_arguments(
    ["osrm-contract", "--output", "", "roads.osrm"],
    config,
  )
  assert_true(result is (Ok, Some("INFO")))
  assert_eq(config.output_path, "")
  config.use_default_output_names(config.base_path)
  assert_eq(config.get_output_path(".osrm.hsgr"), "roads.osrm.hsgr")
}

///|
test "a corrupt contraction input returns its runtime error code" {
  let base_path = "contract_corrupt_input_\{@env.now()}"
  let extensions = [
    ".osrm.ebg", ".osrm.ebg_nodes", ".osrm.properties", ".osrm.turn_weight_penalties",
    ".osrm.turn_duration_penalties", ".osrm.turn_penalties_index", ".osrm.nbg_nodes",
    ".osrm.geometry", ".osrm.fileIndex", ".osrm.restrictions", ".osrm.enw",
  ]
  let created = []
  defer (for path in created {
    @sys.fileio_remove(path) catch {
      _ => ()
    }
  })
  for extension in extensions {
    let path = base_path + extension
    let descriptor = @sys.fileio_open(path, true, true, false, true, false)
    created.push(path)
    @sys.fileio_close(descriptor)
  }
  let policy = @base.get_instance()
  let muted = policy.is_mute()
  let previous_level = policy.get_level()
  defer {
    policy.set_level(previous_level)
    if muted {
      policy.mute()
    }
  }
  assert_eq(
    run(["osrm-contract", base_path + ".osrm", "-l", "NONE"]),
    @base.FileIOError.value(),
  )
}
