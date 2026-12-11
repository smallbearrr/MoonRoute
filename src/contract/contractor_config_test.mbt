// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_config.hpp

///|
test "ContractorConfig preserves normalized base paths and IOConfig methods" {
  let config = ContractorConfig::new()
  config.use_default_output_names("foo.osrm.pbf")

  assert_eq(config.base_path, "foo.osrm")
  assert_eq(config.get_path(".osrm.ebg"), "foo.osrm.osrm.ebg")
  config.base_path = "new.osrm"
  assert_eq(config.get_path(".osrm.ebg"), "new.osrm.osrm.ebg")
  let direct = ContractorConfig::new()
  direct.base_path = "berlin"
  assert_eq(direct.get_path(".osrm.ebg"), "berlin.osrm.ebg")
  assert_true(config.is_required_configured_input(".osrm.ebg"))
  assert_false(config.is_required_configured_input(".osrm.hsgr"))
  assert_eq(
    config.list_input_files(),
    "required .osrm.ebg\nrequired .osrm.ebg_nodes\nrequired .osrm.properties\n",
  )
  assert_eq(
    config.list_input_files_with_seen(Map([])),
    config.list_input_files(),
  )
}
