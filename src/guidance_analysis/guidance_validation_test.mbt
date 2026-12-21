// MoonRoute infrastructure, no OSRM source.

///|
fn validation_fixture(
  node_count : Int32,
) -> (
  @model.NodeBasedDynamicGraph,
  @model.EdgeBasedNodeDataContainer,
  Array[@geo.Coordinate],
  @model.CompressedEdgeContainer,
  @osm_ext.ObstacleMap,
  @restriction_graph.RestrictionMap,
  @restriction_graph.WayRestrictionMap,
  @model.StringTable,
  @model.SuffixTable,
  @model.TurnLanesIndexedArray,
) raise @base.Exception {
  let graph = @model.with_nodes(node_count.to_uint())
  for i in 0..<(node_count - 1) {
    let edge = @model.NodeBasedEdgeData::new()
    edge.annotation_data = 0U
    ignore(@model.insert_edge(graph, i.to_uint(), (i + 1).to_uint(), edge))
    edge.reversed = true
    ignore(@model.insert_edge(graph, (i + 1).to_uint(), i.to_uint(), edge))
  }
  let coordinates = Array::makei(node_count, i => {
    @geo.Coordinate::new(@geo.FixedLongitude(i * 1000), @geo.FixedLatitude(0))
  })
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    {
      string_view_id: @base.EMPTY_STRINGVIEWID,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: 0,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
  ])
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let restrictions = @restriction_graph.construct_restriction_graph([])
  (
    graph,
    node_data,
    coordinates,
    @model.CompressedEdgeContainer::new(),
    obstacles,
    @restriction_graph.new_restriction_map(restrictions),
    @restriction_graph.WayRestrictionMap::new(restrictions),
    @model.StringTable::default(),
    @model.SuffixTable::SuffixTable([]),
    @model.TurnLanesIndexedArray::{ offsets: [0U], masks: [], },
  )
}

///|
fn validation_run_once(
  node_count : Int32,
  workers : Int32,
) -> (Double, UInt32, Bytes) raise {
  let (
    graph,
    node_data,
    coordinates,
    geometries,
    obstacles,
    restrictions,
    way_restrictions,
    names,
    suffixes,
    lanes,
  ) = validation_fixture(node_count)
  let descriptions = @ds.ConcurrentIDMap::new()
  let lane_data : @model.LaneDataIdMap = []
  let turns = @model.TurnDataContainer::new()
  let bearing_ids : BearingClassesVector = []
  let bearing_classes : BearingClassesMap = @ds.ConcurrentIDMap::new()
  let entry_classes : EntryClassesMap = @ds.ConcurrentIDMap::new()
  let checksum = Ref(1U)
  let start = @bench.monotonic_clock_start()
  @guidance_analysis.annotate_turns(
    graph,
    node_data,
    coordinates,
    geometries,
    obstacles,
    restrictions,
    way_restrictions,
    names,
    suffixes,
    lanes,
    descriptions,
    lane_data,
    turns,
    bearing_ids,
    bearing_classes,
    entry_classes,
    checksum,
    workers~,
  )
  let artifact = @buffer.Buffer()
  for bearing_id in bearing_ids {
    artifact.write_uint_le(bearing_id)
  }
  for lane in lane_data {
    artifact.write_byte(lane.first.lanes_in_turn)
    artifact.write_byte(lane.first.first_lane_from_the_right)
    artifact.write_uint16_le(lane.second)
  }
  for bearing_class, id in bearing_classes.data {
    artifact.write_uint_le(id)
    for bearing in bearing_class.getAvailableBearings() {
      artifact.write_uint16_le(bearing)
    }
    artifact.write_uint16_le(65535U.to_uint16())
  }
  for entry_class, id in entry_classes.data {
    artifact.write_uint_le(id)
    artifact.write_uint64_le(entry_class.hash())
  }
  turns.write((instructions, lane_ids, entry_ids, pre_turn, post_turn) => {
    for index in 0..<instructions.length() {
      artifact.write_byte(instructions[index].type_)
      artifact.write_byte(instructions[index].direction_modifier)
      artifact.write_uint16_le(lane_ids[index])
      artifact.write_uint16_le(entry_ids[index])
      artifact.write_bytesview(@io.Bytewise::to_bytes(pre_turn[index])[:])
      artifact.write_bytesview(@io.Bytewise::to_bytes(post_turn[index])[:])
    }
  })
  (@bench.monotonic_clock_end(start), checksum.val, artifact.to_bytes())
}

///|
test "guidance fixed-size performance and replay validation" {
  for node_count in [103, 1003] {
    let expected_permission_checks = if node_count == 103 { 202 } else { 2002 }
    let expected_linear_find_eid = expected_permission_checks
    let expected_index_visits = expected_permission_checks
    assert_eq(expected_permission_checks, (node_count - 2) * 2)
    assert_eq(expected_linear_find_eid, expected_index_visits)
    let mut expected_artifact : Bytes? = None
    for workers in [1, 2, 4] {
      let samples : Array[Double] = []
      let mut checksum = 0U
      for _ in 0..<5 {
        let (elapsed, result, artifact) = validation_run_once(
          node_count, workers,
        )
        samples.push(elapsed)
        checksum = result
        match expected_artifact {
          Some(expected) => assert_eq(artifact, expected)
          None => expected_artifact = Some(artifact)
        }
      }
      samples.sort()
      let artifact_bytes = expected_artifact.unwrap().length()
      println(
        "guidance validation nodes=\{node_count} workers=\{workers} median_us=\{samples[2]} checksum=\{checksum} artifact_bytes=\{artifact_bytes} permission_checks=\{expected_permission_checks} index_visits=\{expected_index_visits}",
      )
    }
  }
}
