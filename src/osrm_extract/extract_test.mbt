// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/extractor.hpp, src/osrm/extractor.cpp, unit_tests/library/extract.cpp

///|
fn extraction_config(
  profile : String,
  output : String,
) -> @extractor_main.ExtractorConfig {
  let config = @extractor_main.ExtractorConfig::new()
  config.input_path = "src/osrm_extract/testdata/monaco.osm.pbf"
  config.use_default_output_names(output)
  config.profile_path = profile
  config.small_component_size = 1000U
  config
}

///|
fn remove_extraction_files(output : String) -> Unit {
  for
    extension in [
      ".osrm.nbg", ".osrm.restrictions", ".osrm.names", ".osrm.tls", ".osrm.tld",
      ".osrm.geometry", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.timestamp",
      ".osrm.edges", ".osrm.ebg", ".osrm.ramIndex", ".osrm.fileIndex", ".osrm.turn_duration_penalties",
      ".osrm.turn_weight_penalties", ".osrm.turn_penalties_index", ".osrm.enw", ".osrm.properties",
      ".osrm.icd", ".osrm.cnbg", ".osrm.cnbg_to_ebg", ".osrm.maneuver_overrides",
      ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
    ] {
    @sys.fileio_remove(output + extension) catch {
      _ => ()
    }
  }
}

///|
fn assert_file_exists(path : String) -> Unit raise {
  ignore(@sys.fs_realpath(path))
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_extract_with_custom_output_path" {
  let output = "src/osrm_extract/testdata/monaco-custom-output"
  defer remove_extraction_files(output)
  @osrm_extract.extract(extraction_config("profiles/car.lua", output))
  assert_file_exists(output + ".osrm.names")
  assert_file_exists(output + ".osrm.ebg")
  assert_file_exists(output + ".osrm.properties")
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_extract_with_invalid_config" {
  let failed = try {
    @osrm_extract.extract(@extractor_main.ExtractorConfig::new())
    false
  } catch {
    _ => true
  }
  assert_true(failed)
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_extract_with_valid_config" {
  let output = "src/osrm_extract/testdata/monaco-valid-output"
  defer remove_extraction_files(output)
  @osrm_extract.extract(extraction_config("profiles/car.lua", output))
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_extract_with_valid_config_and_areas" {
  let output = "src/osrm_extract/testdata/monaco-area-output"
  defer remove_extraction_files(output)
  @osrm_extract.extract(extraction_config("profiles/foot_area.lua", output))
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_node_runtime_error" {
  let output = "src/osrm_extract/testdata/monaco-node-error"
  defer remove_extraction_files(output)
  let failed = try {
    @osrm_extract.extract(
      extraction_config(
        "src/osrm_extract/testdata/profiles/bad_node.lua", output,
      ),
    )
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(failed)
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_segment_runtime_error" {
  let output = "src/osrm_extract/testdata/monaco-segment-error"
  defer remove_extraction_files(output)
  let failed = try {
    @osrm_extract.extract(
      extraction_config(
        "src/osrm_extract/testdata/profiles/bad_segment.lua", output,
      ),
    )
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(failed)
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_setup_runtime_error" {
  let output = "src/osrm_extract/testdata/monaco-setup-error"
  defer remove_extraction_files(output)
  let failed = try {
    @osrm_extract.extract(
      extraction_config(
        "src/osrm_extract/testdata/profiles/bad_setup.lua", output,
      ),
    )
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(failed)
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_turn_runtime_error" {
  let output = "src/osrm_extract/testdata/monaco-turn-error"
  defer remove_extraction_files(output)
  let failed = try {
    @osrm_extract.extract(
      extraction_config(
        "src/osrm_extract/testdata/profiles/bad_turn.lua", output,
      ),
    )
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(failed)
}

///|
test "unit_tests/library/extract.cpp::library_extract/test_way_runtime_error" {
  let output = "src/osrm_extract/testdata/monaco-way-error"
  defer remove_extraction_files(output)
  let failed = try {
    @osrm_extract.extract(
      extraction_config(
        "src/osrm_extract/testdata/profiles/bad_way.lua", output,
      ),
    )
    false
  } catch {
    @base.Exception::Exception(_) => true
    _ => false
  }
  assert_true(failed)
}
