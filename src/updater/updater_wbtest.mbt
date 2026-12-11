// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/updater/updater.cpp

///|
fn write_update_fixture_text(path : String, text : String) -> Unit raise {
  let writer = @io.FileWriter::new(path, @io.HasNoFingerprint)
  defer writer.close()
  writer.write_bytes(@utf8.encode(text)[:])
}

///|
fn write_update_fixture(
  config : UpdaterConfig,
  coordinates : Array[@geo.Coordinate],
) -> Unit raise {
  let osm_ids = @model.PackedOSMIDs::new()
  for id in [100UL, 101UL, 102UL] {
    osm_ids.push_back(@base.to_alias(id))
  }
  @model.write_nodes(
    config.get_path(".osrm.nbg_nodes"),
    coordinates[:],
    osm_ids,
  )
  @model.write_edge_based_node_weights_durations_distances(
    config.get_path(".osrm.enw"),
    [0x8000001e, 70],
    [43, 63],
    [222.0, 222.0],
  )
  // The graph edge order is independent of the turn penalty index order.
  let edges = [2U, 1U, 0U].map(turn => {
    let source = if turn == 1U { 1U } else { 0U }
    @model.EdgeBasedEdge::with_values(
      source,
      1U - source,
      turn,
      @base.to_alias(31),
      @base.to_alias(45),
      @base.to_alias(222.0),
      true,
      false,
    )
  })
  @model.write_edge_based_graph(config.get_path(".osrm.ebg"), 2U, edges[:], 42U)
  let nodes = [true, false].map(forward => @model.EdgeBasedNode::{
    geometry_id: @base.GeometryID::new(0U, forward),
    component_id: { id: 1U, is_tiny: false, },
    annotation_id: 0U,
    segregated: false,
  })
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(nodes, [])
  @model.write_node_data(config.get_path(".osrm.ebg_nodes"), node_data)
  let geometry = @model.SegmentDataContainer::new(
    [0U, 3U],
    [0U, 1U, 2U],
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_WEIGHT_BITS,
      [0U, 10U, 20U].map(@base.to_alias),
    ),
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_WEIGHT_BITS,
      [30U, 40U, 0U].map(@base.to_alias),
    ),
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [0U, 21U, 22U].map(@base.to_alias),
    ),
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [31U, 32U, 0U].map(@base.to_alias),
    ),
    [0, 0, 0],
    [0, 0, 0],
  )
  @model.write_segment_data_file(config.get_path(".osrm.geometry"), geometry)
  @model.write_profile_properties_file(
    config.get_path(".osrm.properties"),
    @model.ProfileProperties::new(),
  )
  let turn_weights : Array[Int16] = [1, 2, 3]
  let turn_durations : Array[Int16] = [2, 3, 4]
  @model.write_turn_weight_penalty(
    config.get_path(".osrm.turn_weight_penalties"),
    turn_weights.map(@base.to_alias)[:],
  )
  @model.write_turn_duration_penalty(
    config.get_path(".osrm.turn_duration_penalties"),
    turn_durations.map(@base.to_alias)[:],
  )
  let indices : Array[@ebg.TurnIndexBlock] = [
    { from_id: 0U, via_id: 1U, to_id: 2U, },
    { from_id: 2U, via_id: 1U, to_id: 0U, },
    { from_id: 0U, via_id: 1U, to_id: 0U, },
  ]
  @model.write_turn_penalties_index(
    config.get_path(".osrm.turn_penalties_index"),
    indices[:],
  )
  let restrictions : Array[@model.ConditionalTurnPenalty] = [
    {
      turn_offset: 2UL,
      location: coordinates[1],
      conditions: @ds.parse_opening_hours("We"),
    },
  ]
  @model.write_conditional_restrictions(
    config.get_path(".osrm.restrictions"),
    restrictions[:],
  )
}

///|
fn remove_update_fixture(prefix : String) -> Unit {
  for
    suffix in [
      ".osrm.nbg_nodes", ".osrm.enw", ".osrm.ebg", ".osrm.ebg_nodes", ".osrm.geometry",
      ".osrm.properties", ".osrm.turn_weight_penalties", ".osrm.turn_duration_penalties",
      ".osrm.turn_penalties_index", ".osrm.restrictions", ".osrm.datasource_names",
      ".speeds.csv", ".turns.csv", ".zones.json",
    ] {
    let path = prefix + suffix
    @sys.fileio_remove(path) catch {
      _ => ()
    }
  }
}

///|
fn update_fixture_coordinates() -> Array[@geo.Coordinate] {
  [0, 1000, 2000].map(lon => {
    @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(0))
  })
}

///|
test "graph updater refreshes directional costs and persists traffic data" {
  let prefix = "graph-updater-traffic-fixture"
  let config = UpdaterConfig::new()
  config.use_default_output_names(prefix)
  defer remove_update_fixture(prefix)
  write_update_fixture(config, update_fixture_coordinates())
  let edges = [@model.EdgeBasedEdge::new()]
  let weights = [@base.to_alias(999)]
  let durations = [@base.to_alias(999)]
  let distances : Array[@base.EdgeDistance] = [@base.to_alias(999.0)]
  let checksum = @ref.Ref(0U)
  let load_only = Updater::new(config)
  let count = load_only.load_and_update_edge_expanded_graph(
    edges, weights, checksum,
  )
  assert_eq(count, 2U)
  assert_eq(checksum.val, 42U)
  assert_eq(edges.length(), 3)
  assert_eq(weights.map(value => value.value()), [0x8000001e, 70])
  let names = @model.read_datasources_file(
    config.get_path(".osrm.datasource_names"),
  )
  assert_eq(names.get_source_name(0), "lua profile")

  let speed_path = prefix + ".speeds.csv"
  let penalty_path = prefix + ".turns.csv"
  let timezone_path = prefix + ".zones.json"
  write_update_fixture_text(speed_path, "100,101,36,\n101,100,0\n")
  write_update_fixture_text(penalty_path, "100,101,102,-20.25,-10.25\n")
  let zones =
    #|{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"tzid":"UTC"},"geometry":{"type":"Polygon","coordinates":[[[-1,-1],[1,-1],[1,1],[-1,1],[-1,-1]]]}}]}
  write_update_fixture_text(timezone_path, zones)
  config.segment_speed_lookup_paths = [speed_path]
  config.turn_penalty_lookup_paths = [penalty_path]
  config.valid_now = 1765324800L
  config.tz_file_path = timezone_path
  let updater = Updater::new(config)
  let count = updater.load_and_update_edge_expanded_graph_with_distances(
    edges, weights, durations, distances, checksum,
  )
  assert_eq(count, 2U)
  assert_eq(checksum.val, 42U)
  assert_eq(distances.map(value => value.value()), [222.0, 222.0])
  assert_eq(weights.map(value => value.value()), [0x8000001e, 0x7fffffff])
  let invalid_segment_duration = @base.invalid_segment_duration.value()
  assert_eq(durations.map(value => value.value()), [
    133,
    invalid_segment_duration.reinterpret_as_int() + 32,
  ])
  assert_eq(edges.map(edge => edge.data.weight.value()), [32797, 0x7fffffff, 3])
  assert_eq(edges.map(edge => edge.data.duration.value()), [137, 45, 3])
  assert_eq(edges.map(edge => edge.data.distance.value()), [222.0, 222.0, 222.0])

  let geometry = @model.read_segment_data_file(
    config.get_path(".osrm.geometry"),
  )
  assert_eq(
    geometry
    .get_forward_weights(0U)
    .iter()
    .map(value => value.value())
    .to_array(),
    [10U, 20U],
  )
  assert_eq(
    geometry
    .get_forward_durations(0U)
    .iter()
    .map(value => value.value())
    .to_array(),
    [111U, 22U],
  )
  assert_eq(geometry.get_forward_datasources(0U).iter().to_array(), [1, 0])
  assert_eq(
    geometry
    .get_reverse_durations(0U)
    .iter()
    .map(value => value.value())
    .to_array(),
    [32U, invalid_segment_duration],
  )
  assert_eq(geometry.get_reverse_datasources(0U).iter().to_array(), [0, 1])
  let persisted_weights = @model.read_turn_weight_penalty(
    config.get_path(".osrm.turn_weight_penalties"),
  )
  let persisted_durations = @model.read_turn_duration_penalty(
    config.get_path(".osrm.turn_duration_penalties"),
  )
  assert_eq(persisted_weights.map(value => value.value().to_int()), [
    -27, 2, 32767,
  ])
  assert_eq(persisted_durations.map(value => value.value().to_int()), [
    -130, 3, 4,
  ])
  let names = @model.read_datasources_file(
    config.get_path(".osrm.datasource_names"),
  )
  assert_eq(names.get_source_name(1), prefix + ".speeds")
}

///|
test "turn penalties round negative halves away from zero" {
  assert_eq(rounded_turn_penalty(-2.5).value().to_int(), -3)
  assert_eq(rounded_turn_penalty(2.5).value().to_int(), 3)
}

///|
test "geometry is written before an out-of-range turn penalty fails" {
  let prefix = "graph-updater-penalty-error"
  let config = UpdaterConfig::new()
  config.use_default_output_names(prefix)
  defer remove_update_fixture(prefix)
  write_update_fixture(config, update_fixture_coordinates())
  let speed_path = prefix + ".speeds.csv"
  let penalty_path = prefix + ".turns.csv"
  write_update_fixture_text(speed_path, "100,101,36\n")
  write_update_fixture_text(penalty_path, "100,101,102,4000\n")
  config.segment_speed_lookup_paths = [speed_path]
  config.turn_penalty_lookup_paths = [penalty_path]

  let updater = Updater::new(config)
  try updater.load_and_update_edge_expanded_graph([], [], @ref.Ref(0U)) catch {
    @base.Exception::Exception(message) =>
      assert_true(message.has_prefix("Turn penalty is out of range:"))
    error => raise error
  } noraise {
    _ => fail("expected a turn penalty conversion error")
  }
  let geometry = @model.read_segment_data_file(
    config.get_path(".osrm.geometry"),
  )
  assert_eq(geometry.get_forward_weights(0U)[0].value(), 111U)
  assert_eq(geometry.get_forward_durations(0U)[0].value(), 111U)
  assert_eq(geometry.get_forward_datasources(0U)[0], 1)
  let penalties = @model.read_turn_duration_penalty(
    config.get_path(".osrm.turn_duration_penalties"),
  )
  assert_eq(penalties.map(value => value.value().to_int()), [2, 3, 4])
}

///|
test "loaded outputs are visible when the node archive is missing" {
  let prefix = "graph-updater-node-file-error"
  let config = UpdaterConfig::new()
  config.use_default_output_names(prefix)
  defer remove_update_fixture(prefix)
  write_update_fixture(config, update_fixture_coordinates())
  let nodes_path = config.get_path(".osrm.nbg_nodes")
  @sys.fileio_remove(nodes_path)

  let edges = [@model.EdgeBasedEdge::new()]
  let weights = [@base.to_alias(999)]
  let durations = [@base.to_alias(999)]
  let checksum = @ref.Ref(99U)
  let updater = Updater::new(config)
  try
    updater.load_and_update_edge_expanded_graph_with_durations(
      edges, weights, durations, checksum,
    )
  catch {
    @base.RuntimeError::RuntimeError(@base.FileOpenError, message) =>
      assert_true(message.has_prefix(nodes_path))
    error => raise error
  } noraise {
    _ => fail("expected an error opening the node archive")
  }
  assert_eq(edges.map(edge => edge.data.turn_id), [2U, 1U, 0U])
  assert_eq(edges.map(edge => edge.data.weight.value()), [31, 31, 31])
  assert_eq(weights.map(value => value.value()), [0x8000001e, 70])
  assert_eq(durations.map(value => value.value()), [43, 63])
  assert_eq(checksum.val, 42U)
}

///|
test "reverse threshold warnings read datasources in travel order" {
  let prefix = "graph-updater-reverse-warning"
  let config = UpdaterConfig::new()
  config.use_default_output_names(prefix)
  defer remove_update_fixture(prefix)
  write_update_fixture(config, update_fixture_coordinates())
  let (coordinates, osm_ids) = @model.read_nodes(
    config.get_path(".osrm.nbg_nodes"),
  )
  let data = @model.read_segment_data_file(config.get_path(".osrm.geometry"))
  let reverse = data.get_reverse_durations(0U)
  reverse[0] = @base.to_alias(100U)
  reverse[1] = @base.to_alias(100U)
  let speed_path = prefix + ".speeds.csv"
  write_update_fixture_text(speed_path, "100,101,400\n101,100,400\n")
  config.segment_speed_lookup_paths = [speed_path]
  config.log_edge_updates_factor = 2.0
  let warnings = []
  ignore(
    update_segment_data(
      config,
      @model.ProfileProperties::new(),
      read_segment_values([speed_path]),
      data,
      coordinates,
      osm_ids,
      warn_duration_update=warning => warnings.push(warning),
    ),
  )
  assert_eq(reverse[0].value(), 100U)
  assert_eq(reverse[1].value(), 10U)
  assert_eq(data.get_reverse_datasources(0U).iter().to_array(), [0, 1])
  assert_eq(warnings.length(), 1)
  assert_true(warnings[0].contains("Segment: 100,101"))
}
