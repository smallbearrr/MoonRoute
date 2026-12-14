// MoonRoute infrastructure, no OSRM source.

///|
priv struct ParallelTestProfile {
  state : @profile_api.ScriptingEnvironmentState
  parent : Int32
  parent_way_ids : Array[Int64]
  parent_node_ids : Array[Int64]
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
  _,
) {
  true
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
  assert_true(way.nodes[0].location.valid())
  assert_true(way.nodes[1].location.valid())
  result.name = "route \{relations[0]}"
  result.forward_speed = 30.0
  result.backward_speed = 30.0
  result.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  result.backward_travel_mode = @model.TRAVEL_MODE_DRIVING
  result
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
  // String table contains the empty entry and "type", "route".
  block.write_test_message(1, b"\x0a\x00\x0a\x04type\x0a\x05route"[:])
  block.write_test_message(2, group.to_bytes()[:])
  self.write_test_frame(b"OSMData"[:], block.to_bytes()[:])
}

///|
fn parallel_test_map() -> Bytes {
  let bytes = @buffer.Buffer()
  bytes.write_test_frame(b"OSMHeader"[:], b"\x22\x0eOsmSchema-V0.6"[:])
  // A route relation appears before all its ways. Node IDs arrive out of
  // order in separate blocks. Each of the eight ways is in its own block.
  bytes.write_test_entity(
    4,
    b"\x08\x63\x12\x01\x01\x1a\x01\x02\x42\x08\x00\x00\x00\x00\x00\x00\x00\x00\x4a\x08\x28\x02\x02\x02\x02\x02\x02\x02\x52\x08\x01\x01\x01\x01\x01\x01\x01\x01"[:],
  )
  for id in [3, 1, 2, 4, 5, 6, 7, 8, 9] {
    let node = @buffer.Buffer()
    node.write_byte(8)
    node.write_test_varint((id * 2).to_uint64())
    node.write_bytesview(b"\x40\x00\x48"[:])
    node.write_test_varint((id * 2000).to_uint64())
    bytes.write_test_entity(1, node.to_bytes()[:])
  }
  for i in 0..<8 {
    let way = @buffer.Buffer()
    way.write_byte(8)
    way.write_byte((20 + i).to_byte())
    way.write_bytesview(b"\x42\x02"[:])
    way.write_byte(((i + 1) * 2).to_byte())
    way.write_byte(2)
    bytes.write_test_entity(3, way.to_bytes()[:])
  }
  bytes.to_bytes()
}

///|
async test "PBF extraction preserves every output byte across worker counts" {
  let dir = "src/extractor_main/.extraction-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = dir + "/map.osm.pbf"
  @fs.write_binary(input, parallel_test_map()[:])
  let mut expected_files = []
  for workers in [1U, 2U, 4U] {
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
            (ways, [])
          }),
        )
      }),
      0,
    )
    assert_eq(profile.parent_node_ids, [3L, 1L, 2L, 4L, 5L, 6L, 7L, 8L, 9L])
    let files = @fs.readdir(output, sort=true)
    if workers == 1U {
      assert_eq(profile.parent_way_ids.length(), 8)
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
