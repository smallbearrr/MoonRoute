// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/extractor.hpp, src/osrm/extractor.cpp, unit_tests/library/extract.cpp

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
