// MoonRoute infrastructure, no OSRM source.

///|
priv struct ParallelTestProfile {
  state : @profile_api.ScriptingEnvironmentState
  parent : Int32
  parent_way_ids : Array[Int64]
  parent_node_ids : Array[Int64]
  way_locations_required : Bool
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn state(
  self,
) {
  self.state
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_profile_properties(
  _,
) {
  @model.ProfileProperties::new()
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_excludable_classes(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_class_names(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_name_suffix_list(
  _,
) {
  []
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_restrictions(
  _,
) {
  ["motorcar"]
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn get_relations(
  _,
) {
  ["route"]
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn process_turn(
  _,
  _,
) {
  ()
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn turn_processing_is_pure(
  _,
) {
  true
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn process_segment(
  _,
  _,
) {
  ()
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn process_relation(
  _,
  _,
) {
  ()
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn has_location_dependent_data(
  _,
) {
  false
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn needs_way_locations(
  self,
) {
  self.way_locations_required
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn observes_nodes_for_driving_side(
  _,
) {
  false
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn observe_nodes_for_driving_side(
  _,
  _,
) {
  ()
}

///|
fn ParallelTestProfile::evaluate_way(
  self : Self,
  way : @osmium.Way,
) -> @profile_api.ExtractionWay raise {
  let result = @profile_api.ExtractionWay::new()
  if @sys.shm_process_id() == self.parent {
    self.parent_way_ids.push(way.id)
  }
  let relations = self.state.relations_stash.get_relations_for(way)
  assert_eq(relations.length(), 1)
  if self.way_locations_required {
    assert_true(way.nodes[0].location.valid())
    assert_true(way.nodes[1].location.valid())
  }
  result.name = "route \{relations[0]}"
  result.forward_speed = 30.0
  result.backward_speed = 30.0
  result.forward_classes["toll"] = true
  result.backward_classes["ferry"] = true
  result.turn_lanes_forward = "left|through"
  result.turn_lanes_backward = "through|right"
  result.forward_ref = "A1"
  result.backward_ref = "B1"
  result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  result.backward_travel_mode = @model.TRAVEL_MODE_DRIVING
  result
}

///|
fn assert_parallel_profile_obstacle(
  profile : ParallelTestProfile,
) -> Unit raise {
  profile.state.obstacle_map.fixupNodes([@base.to_alias(1UL)])
  let obstacles = profile.state.obstacle_map.get_all(0U)
  assert_eq(obstacles.length(), 1)
  assert_eq(obstacles[0].kind, @osm_ext.Type::Stop)
  assert_eq(obstacles[0].duration, 0.0F)
  assert_eq(obstacles[0].weight, 0.0F)
}

///|
impl @profile_api.ScriptingEnvironment for ParallelTestProfile with fn process_elements(
  self,
  results,
  restrictions,
  maneuvers,
) {
  let empty_node = @profile_api.ExtractionNode::new()
  for item in results.osmium_buffer.unwrap().iter() {
    match item {
      Node(node) => {
        self.parent_node_ids.push(node.id)
        if node.id == 1L {
          self.state.obstacle_map.emplace_osm(
            @base.to_alias(1UL),
            @osm_ext.Obstacle::new(@osm_ext.Type::Stop),
          )
        }
        results.resulting_nodes.push((node, empty_node))
      }
      Way(way) => results.resulting_ways.push((way, self.evaluate_way(way)))
      Relation(relation) => {
        results.resulting_restrictions.append(restrictions.try_parse(relation))
        if maneuvers.try_parse(relation) is Some(maneuver) {
          results.resulting_maneuver_overrides.push(maneuver)
        }
      }
      _ => ()
    }
  }
}

///|
fn @buffer.Buffer::write_test_varint(self : Self, value : UInt64) -> Unit {
  let mut value = value
  while value >= 128UL {
    self.write_byte(((value & 127UL) | 128UL).to_byte())
    value = value >> 7
  }
  self.write_byte(value.to_byte())
}

///|
fn @buffer.Buffer::write_test_message(
  self : Self,
  field : Int32,
  data : BytesView,
) -> Unit {
  self.write_test_varint((field * 8 + 2).to_uint64())
  self.write_test_varint(data.length().to_uint64())
  self.write_bytesview(data)
}

///|
fn @buffer.Buffer::write_test_frame(
  self : Self,
  kind : BytesView,
  data : BytesView,
) -> Unit {
  let blob = @buffer.Buffer()
  blob.write_test_message(1, data)
  let header = @buffer.Buffer()
  header.write_test_message(1, kind)
  header.write_byte(24)
  header.write_test_varint(blob.length().to_uint64())
  self.write_uint_be(header.length().reinterpret_as_uint())
  self.write_bytesview(header.to_bytes()[:])
  self.write_bytesview(blob.to_bytes()[:])
}

///|
fn @buffer.Buffer::write_test_entity(
  self : Self,
  kind : Int32,
  fields : BytesView,
) -> Unit {
  let group = @buffer.Buffer()
  group.write_test_message(kind, fields)
  let block = @buffer.Buffer()
  block.write_test_message(
    1,
    b"\x0a\x00\x0a\x04type\x0a\x05route\x0a\x0brestriction\x0a\x0cno_left_turn\x0a\x04from\x0a\x03via\x0a\x02to"[:],
  )
  block.write_test_message(2, group.to_bytes()[:])
  self.write_test_frame(b"OSMData"[:], block.to_bytes()[:])
}

///|
fn parallel_test_map(side~ : Int32 = 20) -> Bytes {
  let bytes = @buffer.Buffer()
  bytes.write_test_frame(b"OSMHeader"[:], b"\x22\x0eOsmSchema-V0.6"[:])
  let roads : Array[(Int32, Int32)] = []
  for y in 0..<side {
    for x in 0..<side {
      let node = y * side + x + 1
      if x + 1 < side {
        roads.push((node, node + 1))
      }
      if y + 1 < side {
        roads.push((node, node + side))
      }
    }
  }
  let relation = @buffer.Buffer()
  relation.write_byte(8)
  relation.write_byte(99)
  relation.write_test_message(2, b"\x01"[:])
  relation.write_test_message(3, b"\x02"[:])
  let roles = @buffer.Buffer()
  let member_ids = @buffer.Buffer()
  let member_types = @buffer.Buffer()
  for index in 0..<roads.length() {
    roles.write_byte(0)
    member_ids.write_test_varint((if index == 0 { 40 } else { 2 }).to_uint64())
    member_types.write_byte(1)
  }
  relation.write_test_message(8, roles.to_bytes()[:])
  relation.write_test_message(9, member_ids.to_bytes()[:])
  relation.write_test_message(10, member_types.to_bytes()[:])
  bytes.write_test_entity(4, relation.to_bytes()[:])
  let restriction = @buffer.Buffer()
  restriction.write_byte(8)
  restriction.write_test_varint(200UL)
  restriction.write_test_message(2, b"\x01\x03"[:])
  restriction.write_test_message(3, b"\x03\x04"[:])
  let roles = @buffer.Buffer()
  let member_ids = @buffer.Buffer()
  let member_types = @buffer.Buffer()
  roles.write_byte(5)
  roles.write_byte(6)
  roles.write_byte(7)
  member_ids.write_test_varint(40UL)
  member_ids.write_test_varint(37UL)
  member_ids.write_test_varint(40UL)
  member_types.write_byte(1)
  member_types.write_byte(0)
  member_types.write_byte(1)
  restriction.write_test_message(8, roles.to_bytes()[:])
  restriction.write_test_message(9, member_ids.to_bytes()[:])
  restriction.write_test_message(10, member_types.to_bytes()[:])
  bytes.write_test_entity(4, restriction.to_bytes()[:])
  for id in 1..<(side * side + 1) {
    let node = @buffer.Buffer()
    node.write_byte(8)
    node.write_test_varint((id * 2).to_uint64())
    node.write_byte(64)
    node.write_test_varint(((id - 1) / side * 2000 * 2).to_uint64())
    node.write_byte(72)
    node.write_test_varint(((id - 1) % side * 2000 * 2).to_uint64())
    bytes.write_test_entity(1, node.to_bytes()[:])
  }
  for i, (first_node, second_node) in roads {
    let way = @buffer.Buffer()
    way.write_byte(8)
    way.write_test_varint((20 + i).to_uint64())
    let references = @buffer.Buffer()
    references.write_test_varint((first_node * 2).to_uint64())
    let delta = second_node - first_node
    references.write_test_varint(
      (if delta >= 0 { delta * 2 } else { -delta * 2 - 1 }).to_uint64(),
    )
    way.write_test_message(8, references.to_bytes()[:])
    bytes.write_test_entity(3, way.to_bytes()[:])
  }
  bytes.to_bytes()
}

///|
async test "PBF extraction preserves every output byte across worker counts" {
  @sys.fs_setenv("OSRM_EXTRACT_STAGE_TIMING", Some("1"))
  defer @sys.fs_setenv("OSRM_EXTRACT_STAGE_TIMING", None)
  let dir = "src/extractor_main/.extraction-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = dir + "/map.osm.pbf"
  @fs.write_binary(input, parallel_test_map()[:])
  let mut expected_files = []
  for workers in [1U, 2U, 4U, 8U] {
    let output = "\{dir}/\{workers}"
    @fs.mkdir(output)
    let config = ExtractorConfig::new()
    config.input_path = input
    config.use_default_output_names(output + "/map")
    config.requested_num_threads = workers
    config.dump_nbg_graph = true
    let profile : ParallelTestProfile = {
      state: @profile_api.ScriptingEnvironmentState::new(),
      parent: @sys.shm_process_id(),
      parent_way_ids: [],
      parent_node_ids: [],
      way_locations_required: true,
    }
    let extractor = Extractor::new(config)
    assert_eq(
      extractor.run_with_block_profile(profile, () => {
        Some(
          BlockProfile::new(buffer => {
            let ways = []
            for way in buffer.ways() {
              ways.push(profile.evaluate_way(way))
            }
            let obstacles = []
            for node in buffer.nodes() {
              if node.id == 1L {
                obstacles.push(
                  (node.id, @osm_ext.Obstacle::new(@osm_ext.Type::Stop)),
                )
              }
            }
            (ways, obstacles)
          }),
        )
      }),
      0,
    )
    assert_eq(profile.parent_node_ids.length(), 400)
    assert_parallel_profile_obstacle(profile)
    let files = @fs.readdir(output, sort=true)
    if workers == 1U {
      assert_eq(profile.parent_way_ids.length(), 760)
      assert_true(files.contains("map.osrm.ebg"))
      assert_true(files.contains("map.osrm.nbg"))
      expected_files = files
    } else {
      assert_true(profile.parent_way_ids.is_empty())
      assert_eq(files, expected_files)
      for file in files {
        let actual = @fs.read_binary(output + "/" + file)
        let expected = @fs.read_binary(dir + "/1/" + file)
        assert_true(actual == expected, msg=file)
      }
    }
  }
}

///|
async test "PBF fused worker result overflow falls back through the extractor entry" {
  let dir = "src/extractor_main/.fused-fallback-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = dir + "/map.osm.pbf"
  @fs.write_binary(input, parallel_test_map(side=2)[:])
  let old_output = dir + "/old"
  let fallback_output = dir + "/fallback"
  @fs.mkdir(old_output)
  @fs.mkdir(fallback_output)

  let old_config = ExtractorConfig::new()
  old_config.input_path = input
  old_config.use_default_output_names(old_output + "/map")
  old_config.requested_num_threads = 1U
  let old_profile : ParallelTestProfile = {
    state: @profile_api.ScriptingEnvironmentState::new(),
    parent: @sys.shm_process_id(),
    parent_way_ids: [],
    parent_node_ids: [],
    way_locations_required: false,
  }
  let old_extractor = Extractor::new(old_config)
  assert_eq(
    old_extractor.run_with_block_profile(old_profile, () => {
      Some(
        BlockProfile::new(buffer => {
          let ways = []
          for way in buffer.ways() {
            ways.push(old_profile.evaluate_way(way))
          }
          let obstacles = []
          for node in buffer.nodes() {
            if node.id == 1L {
              obstacles.push(
                (node.id, @osm_ext.Obstacle::new(@osm_ext.Type::Stop)),
              )
            }
          }
          (ways, obstacles)
        }),
      )
    }),
    0,
  )

  let fallback_config = ExtractorConfig::new()
  fallback_config.input_path = input
  fallback_config.use_default_output_names(fallback_output + "/map")
  fallback_config.requested_num_threads = 4U
  let fallback_profile : ParallelTestProfile = {
    state: @profile_api.ScriptingEnvironmentState::new(),
    parent: @sys.shm_process_id(),
    parent_way_ids: [],
    parent_node_ids: [],
    way_locations_required: false,
  }
  let fallback_extractor = Extractor::new(fallback_config)
  let stats : Array[@osmium.PbfTransformStats] = []
  assert_eq(
    fallback_extractor.run_with_pbf_fused_profile(fallback_profile, () => {
      Some(
        BlockProfile::new_with_result_capacity(
          buffer => {
            let ways = []
            for way in buffer.ways() {
              ways.push(fallback_profile.evaluate_way(way))
            }
            let obstacles = []
            for node in buffer.nodes() {
              if node.id == 1L {
                obstacles.push(
                  (node.id, @osm_ext.Obstacle::new(@osm_ext.Type::Stop)),
                )
              }
            }
            (ways, obstacles)
          },
          1,
          on_stats=actual => stats.push(actual),
        ),
      )
    }),
    0,
  )
  let actual_stats = stats.last().unwrap()
  assert_eq(stats.length(), 1)
  assert_eq(actual_stats.blob_count, 10)
  assert_eq(actual_stats.batch_count, 1)
  assert_eq(actual_stats.empty_blocks, 0)
  assert_eq(
    actual_stats.blob_count,
    actual_stats.worker_results +
    actual_stats.parent_fallbacks +
    actual_stats.serial_blocks +
    actual_stats.empty_blocks,
  )
  assert_eq(actual_stats.worker_attempts, 10)
  assert_eq(actual_stats.worker_results, 0)
  assert_eq(actual_stats.capacity_failures, actual_stats.worker_attempts)
  assert_eq(actual_stats.parent_fallbacks, actual_stats.capacity_failures)
  assert_eq(actual_stats.serial_blocks, 0)
  assert_eq(old_profile.parent_node_ids.length(), 4)
  assert_eq(fallback_profile.parent_node_ids.length(), 4)
  assert_eq(old_profile.parent_way_ids.length(), 4)
  assert_eq(fallback_profile.parent_way_ids.length(), 4)
  assert_parallel_profile_obstacle(old_profile)
  assert_parallel_profile_obstacle(fallback_profile)
  let expected_files = [
    "map.osrm.cnbg", "map.osrm.cnbg_to_ebg", "map.osrm.ebg", "map.osrm.ebg_nodes",
    "map.osrm.edges", "map.osrm.enw", "map.osrm.fileIndex", "map.osrm.geometry",
    "map.osrm.icd", "map.osrm.maneuver_overrides", "map.osrm.names", "map.osrm.nbg_nodes",
    "map.osrm.properties", "map.osrm.ramIndex", "map.osrm.restrictions", "map.osrm.timestamp",
    "map.osrm.tld", "map.osrm.tls", "map.osrm.turn_duration_penalties", "map.osrm.turn_penalties_index",
    "map.osrm.turn_weight_penalties",
  ]
  let old_files = @fs.readdir(old_output)
  let fallback_files = @fs.readdir(fallback_output)
  assert_eq(old_files.length(), expected_files.length())
  assert_eq(fallback_files.length(), expected_files.length())
  for file in expected_files {
    assert_true(old_files.contains(file), msg=file)
    assert_true(fallback_files.contains(file), msg=file)
    assert_eq(
      @fs.read_binary(fallback_output + "/" + file),
      @fs.read_binary(old_output + "/" + file),
      msg=file,
    )
  }
}

///|
test "an early worker exit preserves attempts and replays in file order" {
  let input = parallel_test_map(side=2)
  let expected = []
  let reader = @osmium.Reader::new(@osmium.BytesSource::new(input))
  defer reader.close()
  while reader.read() is Some(block) {
    expected.push(block.get(0).id())
  }
  let actual = []
  let parent = @sys.shm_process_id()
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(input),
    workers=4U,
    read_meta=false,
    result_capacity=32,
    block => {
      assert_true(@sys.shm_process_id() != parent)
      if block.get(0).id() == 99L {
        @env.exit(1)
      }
      Some(b"result")
    },
    _ => fail("results from the failed batch must be discarded"),
    block => actual.push(block.get(0).id()),
  )
  assert_eq(stats.blob_count, 10)
  assert_eq(stats.batch_count, 1)
  assert_eq(stats.worker_results, 0)
  assert_eq(stats.worker_attempts, 9)
  assert_eq(stats.parent_fallbacks, 10)
  assert_eq(stats.serial_blocks, 0)
  assert_eq(stats.empty_blocks, 0)
  assert_eq(stats.capacity_failures, 0)
  assert_eq(actual, expected)
}
