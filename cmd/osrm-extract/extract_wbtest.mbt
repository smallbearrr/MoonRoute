// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/extract.cpp

///|
test "extract assigns options and preserves the location data order" {
  let config = @osrm_extract.ExtractorConfig::new()
  let result = parse_arguments(
    [
      "osrm-extract", "-i", "input roads.osm.pbf", "-p", "profiles/truck roads.lua",
      "-o", "output roads.osrm", "-d", "osmosis", "-l", "WARNING", "-t4", "--small-component-size=42",
      "--with-osm-metadata", "--parse-conditional-restrictions", "--location-dependent-data",
      "first file.geojson", "--disable-location-cache", "--location-dependent-data=second file.geojson",
      "--driving-side-index=auto", "--dump-nbg-graph", "--generate-edge-lookup",
    ],
    config,
  )
  assert_true(result is (Ok, Some("WARNING")))
  assert_eq(config.input_path, "input roads.osm.pbf")
  assert_eq(config.profile_path, "profiles/truck roads.lua")
  assert_eq(config.output_path, "output roads.osrm")
  assert_eq(config.data_version, "osmosis")
  assert_eq(config.requested_num_threads, 4U)
  assert_eq(config.small_component_size, 42U)
  assert_true(config.use_metadata)
  assert_true(config.parse_conditionals)
  assert_eq(config.location_dependent_data_paths, [
    "first file.geojson", "second file.geojson",
  ])
  assert_false(config.use_locations_cache)
  assert_eq(config.driving_side_index, "auto")
  assert_true(config.dump_nbg_graph)
}

///|
test "extract keeps unsigned option boundaries and the positional separator" {
  let config = @osrm_extract.ExtractorConfig::new()
  let result = parse_arguments(
    [
      "osrm-extract", "-t", "-1", "--small-component-size=+4294967295", "--", "-roads.osm",
    ],
    config,
  )
  assert_true(result is (Ok, Some("INFO")))
  assert_eq(config.input_path, "-roads.osm")
  assert_eq(config.profile_path, "profiles/car.lua")
  assert_eq(config.requested_num_threads, 4294967295U)
  assert_eq(config.small_component_size, 4294967295U)
  assert_true(config.use_locations_cache)
  assert_eq(config.driving_side_index, "on")
  for invalid in ["-t=-1", "--threads=1_000", "--threads=4294967296"] {
    assert_true(
      parse_arguments(["osrm-extract", "--version", invalid], config)
      is (Fail, None),
    )
  }
}

///|
test "extract preserves a leading equals sign in attached short option values" {
  let config = @osrm_extract.ExtractorConfig::new()
  let result = parse_arguments(
    ["osrm-extract", "-d=2026-12", "roads.osm.pbf"],
    config,
  )
  assert_true(result is (Ok, Some("INFO")))
  assert_eq(config.data_version, "=2026-12")
}

///|
test "extract returns native file operation error codes" {
  assert_eq(system_error_code("open failed with errno 13"), Some(13))
  assert_eq(system_error_code("read failed with errno 5"), Some(5))
  assert_eq(
    system_error_code("profile raised a custom error with errno 13"),
    None,
  )
}

///|
test "extract only validates the driving side mode with an input" {
  let config = @osrm_extract.ExtractorConfig::new()
  let invalid = "--driving-side-index=invalid"
  assert_true(
    parse_arguments(["osrm-extract", invalid], config) is (Exit, Some("INFO")),
  )
  assert_true(
    parse_arguments(["osrm-extract", "roads.osm", invalid], config)
    is (Fail, Some("INFO")),
  )
  assert_true(
    parse_arguments(["osrm-extract", "roads.osm", invalid, "--version"], config)
    is (Exit, None),
  )
}
