// MoonRoute infrastructure, no OSRM source.

///|
fn snapping_test_engine(
  base_path : String,
  algorithm : @osrm_api.Algorithm,
) -> @osrm_api.OSRM raise {
  let config = @osrm_api.EngineConfig::new()
  config.storage_config = @osrm_api.StorageConfig::from_path(base_path)
  config.use_shared_memory = false
  config.algorithm = algorithm
  @osrm_api.OSRM::new(config)
}

///|
fn assert_snapping_ok(
  status : @base.Status,
  response : @json.Object,
) -> Unit raise {
  guard response.values.get("code") is Some(String(code)) else {
    fail("expected a response code")
  }
  assert_eq(code.value, "Ok")
  assert_true(status is Ok)
}

///|
fn snapping_test_route_weight(
  engine : @osrm_api.OSRM,
  params : @osrm_api.RouteParameters,
) -> Double raise {
  let (status, response) = engine.route(params)
  assert_snapping_ok(status, response)
  guard response.values.get("routes") is Some(Array(routes)) &&
    routes.values[:] is [Object(route)] &&
    route.values.get("weight") is Some(Number(weight)) else {
    fail("expected one route with a weight")
  }
  weight.value
}

///|
fn remove_snapping_test_files(base_path : String) -> Unit {
  for
    extension in [
      ".osrm.nbg", ".osrm.restrictions", ".osrm.names", ".osrm.tls", ".osrm.tld",
      ".osrm.geometry", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.timestamp",
      ".osrm.edges", ".osrm.ramIndex", ".osrm.fileIndex", ".osrm.turn_duration_penalties",
      ".osrm.turn_weight_penalties", ".osrm.turn_penalties_index", ".osrm.enw", ".osrm.properties",
      ".osrm.icd", ".osrm.cnbg", ".osrm.cnbg_to_ebg", ".osrm.maneuver_overrides",
      ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
      ".osrm.datasource_names", ".osrm.hsgr", ".osrm.partition", ".osrm.cells", ".osrm.cell_metrics",
      ".osrm.mldgr",
    ] {
    @sys.fileio_remove(base_path + extension) catch {
      _ => ()
    }
  }
}

///|
test "partitioned roads can be snapped for nearest, route, table and trip" {
  let directory = "cmd/osrm-routed/.test-mld-snapping-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let input = directory + "/monaco.osm.pbf"
  let base_path = directory + "/monaco.osrm"
  defer {
    remove_snapping_test_files(base_path)
    ignore(@sys.fs_rmdir(directory))
  }
  let extraction = @extractor_main.ExtractorConfig::new()
  extraction.input_path = "src/osrm_extract/testdata/monaco.osm.pbf"
  extraction.profile_path = "profiles/car.lua"
  extraction.use_default_output_names(input)
  @osrm_extract.extract(extraction)

  let contraction = @contract.ContractorConfig::new()
  contraction.use_default_output_names(input)
  contraction.requested_num_threads = 1U
  @osrm_contract.contract(contraction)
  let route_base = @engine_api.BaseParameters::new(coordinates=[
    @geo.Coordinate::new(
      @geo.FixedLongitude(7411475),
      @geo.FixedLatitude(43743141),
    ),
    @geo.Coordinate::new(
      @geo.FixedLongitude(7435074),
      @geo.FixedLatitude(43737775),
    ),
  ])
  let route = @osrm_api.RouteParameters::new(base=route_base, overview=False)
  let ch_weight = {
    let ch = snapping_test_engine(base_path, CH)
    defer ch.close()
    snapping_test_route_weight(ch, route)
  }

  let partition = @osrm_partition.PartitionerConfig::new()
  partition.use_default_output_names(input)
  partition.set_requested_num_threads(1U)
  @osrm_partition.partition(partition)
  let customization = @osrm_customize.CustomizationConfig::new()
  customization.use_default_output_names(input)
  customization.requested_num_threads = 1U
  @osrm_customize.customize(customization)

  let mld = snapping_test_engine(base_path, MLD)
  defer mld.close()
  let nearest = @osrm_api.NearestParameters::new(
    base=@engine_api.BaseParameters::new(coordinates=[
      @geo.Coordinate::new(
        @geo.FixedLongitude(7412594),
        @geo.FixedLatitude(43747985),
      ),
    ]),
  )
  let (nearest_status, nearest_response) = mld.nearest(nearest)
  assert_snapping_ok(nearest_status, nearest_response)
  guard nearest_response.values.get("waypoints") is Some(Array(waypoints)) else {
    fail("expected nearest waypoints")
  }
  assert_eq(waypoints.values.length(), 1)
  assert_eq(snapping_test_route_weight(mld, route), ch_weight)

  let (table_status, table_response) = mld.table(
    @osrm_api.TableParameters::new(base=route_base),
  )
  assert_snapping_ok(table_status, table_response)
  let (trip_status, trip_response) = mld.trip(
    @osrm_api.TripParameters::new(route~),
  )
  assert_snapping_ok(trip_status, trip_response)
}
