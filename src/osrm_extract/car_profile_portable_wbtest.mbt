// MoonRoute infrastructure, no OSRM source.

///|
test "portable car selection falls back when the standard profile is unavailable" {
  let config = ExtractorConfig::new()
  config.profile_path = "profiles/car.lua"
  config.driving_side_index = "off"
  assert_eq(@sys.shm_process_id(), 0)
  assert_false(use_native_car(true, config, @extractor_main.Off))
}
