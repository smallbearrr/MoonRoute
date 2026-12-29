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
  let properties = @model.ProfileProperties::new()
  properties.use_turn_restrictions = true
  properties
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
fn assert_parallel_profile_routes(base : String) -> Unit raise {
  let (_, osm_ids) = @model.read_nodes(base + ".osrm.nbg_nodes")
  let turns : Array[@ebg.TurnIndexBlock] = @model.read_turn_penalties_index(
    base + ".osrm.turn_penalties_index",
  )
  let paths = turns.map(turn => {
    (
      osm_ids[turn.from_id.reinterpret_as_int()].value(),
      osm_ids[turn.via_id.reinterpret_as_int()].value(),
      osm_ids[turn.to_id.reinterpret_as_int()].value(),
    )
  })
  // The restriction blocks east-to-south at node 1. Reverse traversal and
  // the first two turns of the detour around the adjacent square remain open.
  assert_false(paths.contains((2UL, 1UL, 21UL)))
  assert_true(paths.contains((21UL, 1UL, 2UL)))
  assert_true(paths.contains((2UL, 22UL, 21UL)))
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
    assert_parallel_profile_routes(output + "/map")
    let files = @fs.readdir(output, sort=true)
    assert_eq(files.filter(file => file != "map.osrm.nbg").length(), 21)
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
  let rejected_output = dir + "/rejected"
  @fs.mkdir(rejected_output)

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
  let old_files = @fs.readdir(old_output, sort=true)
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

  let rejected_config = ExtractorConfig::new()
  rejected_config.input_path = input
  rejected_config.use_default_output_names(rejected_output + "/map")
  rejected_config.requested_num_threads = 4U
  let rejected_profile : ParallelTestProfile = {
    state: @profile_api.ScriptingEnvironmentState::new(),
    parent: @sys.shm_process_id(),
    parent_way_ids: [],
    parent_node_ids: [],
    way_locations_required: false,
  }
  let rejected_stats : Array[@osmium.PbfTransformStats] = []
  assert_eq(
    Extractor::new(rejected_config).run_with_pbf_fused_profile(
      rejected_profile,
      () => {
        Some(
          BlockProfile::new_with_result_capacity(
            buffer => {
              let ways = []
              let obstacles = []
              for way in buffer.ways() {
                ways.push(rejected_profile.evaluate_way(way))
              }
              if buffer.get(0) is Node(node) && node.id == 1L {
                // The worker can encode this member, but the parent rejects it.
                // The original PBF block contains only the valid node.
                ignore(
                  buffer.add_relation(id=1001L, members=[
                    @osmium.RelationMember::new(ref=1L, member_type=Area),
                  ]),
                )
                obstacles.push(
                  (node.id, @osm_ext.Obstacle::new(@osm_ext.Type::Stop)),
                )
              }
              (ways, obstacles)
            },
            FUSED_PBF_RESULT_CAPACITY,
            on_stats=actual => rejected_stats.push(actual),
          ),
        )
      },
    ),
    0,
  )
  assert_eq(rejected_stats.length(), 1)
  let rejected = rejected_stats[0]
  assert_eq(rejected.worker_attempts, 10)
  assert_eq(rejected.worker_results, 9)
  assert_eq(rejected.parent_fallbacks, 1)
  assert_eq(rejected.capacity_failures, 0)
  assert_eq(rejected_profile.parent_node_ids, [1L])
  assert_true(rejected_profile.parent_way_ids.is_empty())
  assert_parallel_profile_obstacle(rejected_profile)
  assert_pbf_workers_reaped()
  assert_eq(@fs.readdir(rejected_output, sort=true), old_files)
  for file in expected_files {
    assert_eq(
      @fs.read_binary(rejected_output + "/" + file),
      @fs.read_binary(old_output + "/" + file),
      msg=file,
    )
  }

  let (old_coordinates, old_ids) = @model.read_nodes(
    old_output + "/map.osrm.nbg_nodes",
  )
  for label in ["truncated", "trailing", "oversized", "way-trailing"] {
    let output = dir + "/" + label
    @fs.mkdir(output)
    let config = ExtractorConfig::new()
    config.input_path = input
    config.use_default_output_names(output + "/map")
    config.requested_num_threads = 4U
    let profile : ParallelTestProfile = {
      state: @profile_api.ScriptingEnvironmentState::new(),
      parent: @sys.shm_process_id(),
      parent_way_ids: [],
      parent_node_ids: [],
      way_locations_required: false,
    }
    let captured = []
    let extractor = Extractor::new(config)
    let parsed = extractor.parse_osm_data(
      profile,
      () => {
        Some(
          BlockProfile::new_with_result_capacity(
            buffer => (buffer.ways().map(way => profile.evaluate_way(way)), []),
            if label == "oversized" {
              512
            } else {
              FUSED_PBF_RESULT_CAPACITY
            },
            on_stats=stats => captured.push(stats),
          ),
        )
      },
      false,
      true,
      encode_worker_result=(buffer, ways, obstacles, capacity) => {
        let corrupt = match buffer.get(0) {
          Node(node) => label != "way-trailing" && node.id == 1L
          Way(way) => label == "way-trailing" && way.id == 20L
          _ => false
        }
        if corrupt {
          assert_true(@sys.shm_process_id() != profile.parent)
          if label == "oversized" {
            ignore(
              buffer.add_relation(id=1001L, members=[
                @osmium.RelationMember::new(
                  ref=1L,
                  member_type=Node,
                  role="路".repeat(1024),
                ),
              ]),
            )
            return encode_fused_block_results(buffer, ways, obstacles, capacity)
          }
          let complete = encode_fused_block_results(
            buffer,
            ways,
            [(1L, @osm_ext.Obstacle::new(@osm_ext.Type::Gate))],
            capacity,
          ).unwrap()
          Some(
            if label == "truncated" || label == "way-trailing" {
              complete[:complete.length() - 1].to_owned()
            } else {
              complete + b"\xff"
            },
          )
        } else {
          encode_fused_block_results(buffer, ways, obstacles, capacity)
        }
      },
    )
    assert_eq(captured.length(), 1, msg=label)
    assert_eq(captured[0].worker_attempts, 10, msg=label)
    assert_eq(captured[0].worker_results, 9, msg=label)
    assert_eq(captured[0].parent_fallbacks, 1, msg=label)
    assert_eq(
      captured[0].capacity_failures,
      if label == "oversized" {
        1
      } else {
        0
      },
      msg=label,
    )
    if label == "way-trailing" {
      assert_true(profile.parent_node_ids.is_empty(), msg=label)
      assert_eq(profile.parent_way_ids, [20L], msg=label)
    } else {
      assert_eq(profile.parent_node_ids, [1L], msg=label)
      assert_true(profile.parent_way_ids.is_empty(), msg=label)
    }
    assert_eq(parsed.used_nodes.length(), 4, msg=label)
    assert_true(parsed.osm_coordinates == old_coordinates, msg=label)
    assert_eq(parsed.osm_node_ids.size(), old_ids.size(), msg=label)
    for index in 0..<old_ids.size() {
      assert_eq(
        parsed.osm_node_ids[index].value(),
        old_ids[index].value(),
        msg=label,
      )
    }
    if label != "way-trailing" {
      assert_parallel_profile_obstacle(profile)
    }
    for suffix in [".names", ".properties", ".timestamp"] {
      let file = "/map.osrm" + suffix
      assert_eq(
        @fs.read_binary(output + file),
        @fs.read_binary(old_output + file),
        msg=label + file,
      )
    }
    assert_pbf_workers_reaped()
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
  assert_pbf_workers_reaped()
}

///|
fn assert_pbf_workers_reaped() -> Unit raise {
  if @sys.fileio_platform() == @sys.Linux &&
    @sys.fs_path_status("/proc/thread-self/children") == 0 {
    let children = @sys.fileio_open(
      "/proc/thread-self/children", false, false, false, false, false,
    )
    defer @sys.fileio_close(children)
    assert_eq(@sys.fileio_read(children, Bytes::make(32, 0), 32L), 0L)
  }
}

///|
test "ordered replay survives completion inversion and a callback error" {
  let input = parallel_test_map(side=5)
  let reader = @osmium.Reader::new(@osmium.BytesSource::new(input))
  defer reader.close()
  let expected = []
  while reader.read() is Some(block) {
    expected.push(block.get(0).id())
  }

  // The completion markers are written only after each worker has published
  // its result slot. The larger slot completes first and the smaller slot
  // waits for that publication, proving a real inverse completion order.
  let completion = @sys.ForkJoinBuffer::new(2, 4)
  defer completion.close()
  let completion_marker = @sys.ForkJoinBuffer::new(1, 12)
  defer completion_marker.close()
  let completion_handle = @sys.fork_join_start(
    2,
    completion,
    workers=2,
    clear=false,
    (start, end, output) => {
      for index in start..<end {
        if index == 0 {
          let started = @bench.monotonic_clock_start()
          while completion_marker.get_int(0) == 0 &&
                @bench.monotonic_clock_end(started) < 2_000_000.0 {
            @sys.sleep_millis(1)
          }
          guard completion_marker.get_int(0) == 1 else {
            fail("larger worker did not publish first")
          }
        }
        output.set_int(index, 1)
        if index == 1 {
          completion_marker.set_int(0, @sys.shm_process_id(), offset=4)
          completion_marker.set_int(0, 1)
        } else {
          completion_marker.set_int(0, @sys.shm_process_id(), offset=8)
          completion_marker.set_int(0, 2)
        }
      }
    },
  )
  completion_handle.wait()
  assert_eq(completion.get_int(0), 1)
  assert_eq(completion.get_int(1), 1)
  assert_eq(completion_marker.get_int(0), 2)
  assert_true(
    completion_marker.get_int(0, offset=4) !=
    completion_marker.get_int(0, offset=8),
  )

  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(input),
    workers=2U,
    read_meta=false,
    result_capacity=32,
    block => {
      let id = block.get(0).id()
      let payload = @buffer.Buffer()
      payload.write_int64_le(id)
      Some(payload.to_bytes())
    },
    payload => {
      actual.push(payload.unsafe_read_uint64_le(0).reinterpret_as_int64())
      true
    },
    _ => fail("expected a complete worker result"),
  )
  assert_eq(stats.batch_count, 3)
  assert_eq(stats.worker_results, expected.length())
  assert_eq(actual, expected)

  let interrupted = []
  try {
    ignore(
      @osmium.for_each_pbf_transformed(
        @osmium.BytesSource::new(input),
        workers=2U,
        read_meta=false,
        result_capacity=32,
        _ => Some(b"result"),
        _ => {
          interrupted.push(1)
          raise @base.exception("stop replay")
        },
        _ => fail("expected a complete worker result"),
      ),
    )
    fail("expected replay error")
  } catch {
    @base.Exception(message) => assert_eq(message, "stop replay")
    other => raise other
  }
  assert_eq(interrupted, [1])
  assert_pbf_workers_reaped()
  let probe = @sys.ForkJoinBuffer::new(2, 4)
  defer probe.close()
  let parent = @sys.shm_process_id()
  @sys.fork_join(2, probe, workers=2, (start, end, output) => {
    for index in start..<end {
      output.set_int(index, @sys.shm_process_id())
    }
  })
  assert_true(probe.get_int(0) != parent)
  assert_true(probe.get_int(1) != parent)
}
