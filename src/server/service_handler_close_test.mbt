// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
async test "closing a service handler twice releases its engine safely" {
  server_test_io_lock.acquire()
  defer server_test_io_lock.release()
  let directory = "src/server/.test-service-close-\{@sys.shm_process_id()}"
  @fs.mkdir(directory)
  defer @fs.remove(directory, recursive=true)
  let extraction = @extractor_main.ExtractorConfig::new()
  extraction.input_path = "src/osrm_extract/testdata/monaco.osm.pbf"
  extraction.profile_path = "profiles/car.lua"
  let input = directory + "/map.osm.pbf"
  extraction.use_default_output_names(input)
  @osrm_extract.extract(extraction)
  let contraction = @contract.ContractorConfig::new()
  contraction.use_default_output_names(input)
  contraction.requested_num_threads = 1U
  @osrm_contract.contract(contraction)
  let config = @osrm_api.EngineConfig::new()
  config.use_shared_memory = false
  config.storage_config = @osrm_api.StorageConfig::from_path(
    directory + "/map.osrm",
  )
  let service = @server.ServiceHandler::new(config)
  service.close()
  service.close()
}
