// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/customize.cpp

///|
test "customize assigns options and keeps lookup files in command line order" {
  let config = @customize.CustomizationConfig::new()
  let result = parse_arguments(
    [
      "osrm-customize", "-i", "input roads.osrm", "-o", "output roads.osrm", "-l",
      "WARNING", "-t4", "--segment-speed-file=first.csv", "--turn-penalty-file",
      "first turns.csv", "--segment-speed-file", "second.csv", "--turn-penalty-file=second turns.csv",
      "--edge-weight-updates-over-factor=2.5", "--parse-conditionals-from-now=2147483648",
      "--time-zone-file", "zones.geojson",
    ],
    config,
  )
  assert_true(result is Proceed("WARNING"))
  assert_eq(config.base_path, "input roads.osrm")
  assert_eq(config.output_path, "output roads.osrm")
  assert_eq(config.requested_num_threads, 4U)
  let updater = config.updater_config
  assert_eq(updater.segment_speed_lookup_paths, ["first.csv", "second.csv"])
  assert_eq(updater.turn_penalty_lookup_paths, [
    "first turns.csv", "second turns.csv",
  ])
  assert_eq(updater.log_edge_updates_factor, 2.5)
  assert_eq(updater.valid_now, 2147483648L)
  assert_eq(updater.tz_file_path, "zones.geojson")
}

///|
test "customize strips the first occurrence of the highest priority extension" {
  assert_eq(strip_output_extension("region.osrm"), "region")
  assert_eq(
    strip_output_extension("region.osrm.osm.pbf.out.pbf"),
    "region.osrm.out.pbf",
  )
  assert_eq(strip_output_extension("region.pbf.pbf"), "region.pbf")
  assert_eq(strip_output_extension("region"), "region")
}
