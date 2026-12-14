// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/base_api.hpp

///|
fn hint_test_nearest(
  service : @server.ServiceHandler,
  hint : String,
) -> @json.Object raise {
  let parsed = @server.parseURL(
    "/nearest/v1/driving/7.437069,43.749249?hints=" + hint,
  ).unwrap()
  let result = Ref(@engine_api.ResultT::JsonObject({ values: Map([]), }))
  assert_true(service.run_query(parsed, result) is @base.Ok)
  match result.val {
    JsonObject(object) => object
    _ => fail("expected JSON response")
  }
}

///|
fn hint_test_waypoint(response : @json.Object) -> @json.Object raise {
  match response.values.get("waypoints").unwrap() {
    Array(array) =>
      match array.values[0] {
        Object(waypoint) => waypoint
        _ => fail("expected waypoint object")
      }
    _ => fail("expected waypoint array")
  }
}

///|
async test "nearest responses accept returned hints and ignore stale checksums" {
  let directory = "src/server/.test-nearest-hint-\{@sys.shm_process_id()}"
  @fs.mkdir(directory)
  defer @fs.remove(directory, recursive=true)
  let input = directory + "/map.osm"
  @fs.write_text(
    input,
    "<osm version=\"0.6\"><node id=\"1\" lon=\"7.436\" lat=\"43.749\"/>" +
    "<node id=\"2\" lon=\"7.438\" lat=\"43.749\"/>" +
    "<way id=\"3\"><nd ref=\"1\"/><nd ref=\"2\"/>" +
    "<tag k=\"highway\" v=\"residential\"/></way></osm>",
  )
  let extraction = @extractor_main.ExtractorConfig::new()
  extraction.input_path = input
  extraction.profile_path = "profiles/car.lua"
  extraction.use_default_output_names(input)
  @osrm_extract.extract(extraction)
  let contraction = @contract.ContractorConfig::new()
  contraction.use_default_output_names(input)
  contraction.requested_num_threads = 1U
  @osrm_contract.contract(contraction)

  let config = @osrm_api.EngineConfig::new()
  config.use_shared_memory = false
  config.storage_config = @osrm_api.StorageConfig::from_path(input)
  let service = @server.ServiceHandler::new(config)
  defer service.close()

  let without_hint = hint_test_nearest(service, "")
  let waypoint = hint_test_waypoint(without_hint)
  let returned_hint = match waypoint.values.get("hint").unwrap() {
    String(value) => value.value
    _ => fail("expected hint string")
  }
  assert_eq(returned_hint.length(), 112)
  let returned_segment = @engine_datafacade.SegmentHint::from_base64(
    returned_hint,
  )
  assert_eq(returned_segment.deprecated_data, Bytes::make(80, 0))
  let with_returned_hint = hint_test_nearest(service, returned_hint)
  assert_true(
    @json.compare(
      Object(hint_test_waypoint(with_returned_hint)),
      Object(waypoint),
      Ref(""),
    ),
  )

  let stale_segment = try! @engine_datafacade.SegmentHint::new(
    deprecated_data=returned_segment.deprecated_data,
    data_checksum=returned_segment.data_checksum ^ 1U,
  )
  let with_stale_hint = hint_test_nearest(service, stale_segment.to_base64())
  assert_true(
    @json.compare(
      Object(hint_test_waypoint(with_stale_hint)),
      Object(waypoint),
      Ref(""),
    ),
  )
}
