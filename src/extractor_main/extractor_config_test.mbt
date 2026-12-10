// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extractor_config.hpp

///|
test "extractor configuration defaults" {
  let config = @extractor_main.ExtractorConfig::new()
  assert_eq(config.input_path, "")
  assert_eq(config.profile_path, "")
  assert_eq(config.location_dependent_data_paths.length(), 0)
  assert_eq(config.output_path, "")
  assert_eq(config.data_version, "")
  assert_eq(config.requested_num_threads, 0U)
  assert_eq(config.small_component_size, 1000U)
  assert_false(config.use_metadata)
  assert_false(config.parse_conditionals)
  assert_true(config.use_locations_cache)
  assert_false(config.dump_nbg_graph)
  assert_eq(config.driving_side_index, "on")
  assert_eq(config.io_config.base_path, "")
  assert_true(config.is_required_configured_input(""))
  assert_false(config.is_required_configured_input(".osrm.nbg"))
  assert_eq(config.list_input_files(), "")
  let seen : Map[String, Bool] = Map([])
  assert_eq(config.list_input_files_with_seen(seen), "")
  assert_eq(seen.length(), 0)
}

///|
test "extractor output paths" {
  let config = @extractor_main.ExtractorConfig::new()
  config.use_default_output_names("maps/region.osm.pbf")
  assert_eq(config.get_path(""), "maps/region")
  for
    extension in [
      ".osrm.nbg", ".osrm.restrictions", ".osrm.names", ".osrm.tls", ".osrm.tld",
      ".osrm.geometry", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.timestamp",
      ".osrm.edges", ".osrm.ebg", ".osrm.ramIndex", ".osrm.fileIndex", ".osrm.turn_duration_penalties",
      ".osrm.turn_weight_penalties", ".osrm.turn_penalties_index", ".osrm.enw", ".osrm.properties",
      ".osrm.icd", ".osrm.cnbg", ".osrm.cnbg_to_ebg", ".osrm.maneuver_overrides",
      ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
    ] {
    assert_eq(config.get_path(extension), "maps/region" + extension)
  }
  let rejected = try {
    let _ = config.get_path(".unknown")
    false
  } catch {
    @base.Exception::Exception(message) => {
      assert_eq(
        message, "Tried to access file which is not configured: .unknown",
      )
      true
    }
    _ => false
  }
  assert_true(rejected)
  config.io_config.use_default_output_names("custom")
  assert_eq(config.get_path(".osrm.ebg"), "custom.osrm.ebg")
}

///|
test "extractor base name inference and independent configuration" {
  let config = @extractor_main.ExtractorConfig::new()
  config.input_path = "source.osm.pbf"
  config.output_path = "destination"
  for extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
    config.use_default_output_names("region" + extension)
    assert_eq(config.get_path(".osrm.names"), "region.osrm.names")
  }
  config.use_default_output_names("region.osm.pbf.backup")
  assert_eq(config.get_path(".osrm.names"), "region.backup.osrm.names")
  config.use_default_output_names("region")
  assert_eq(config.get_path(".osrm.names"), "region.osrm.names")
  assert_eq(config.input_path, "source.osm.pbf")
  assert_eq(config.output_path, "destination")
  let other = @extractor_main.ExtractorConfig::new()
  config.location_dependent_data_paths.push("locations.geojson")
  assert_eq(other.location_dependent_data_paths.length(), 0)
  assert_eq(other.io_config.base_path, "")
}
