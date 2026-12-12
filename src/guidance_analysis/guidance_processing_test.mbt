// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/guidance/guidance_processing.cpp

///|
test "guidance appends eligible via-way turns after the final ordinary turn" {
  let graph = @model.with_nodes(103U)
  // Use two one-way roads with distinct bearings in separate checksum chunks.
  for (from, to) in [(0U, 1U), (1U, 2U), (2U, 3U), (100U, 101U), (101U, 102U)] {
    let edge = @model.NodeBasedEdgeData::new()
    edge.annotation_data = 0U
    ignore(@model.insert_edge(graph, from, to, edge))
    edge.reversed = true
    ignore(@model.insert_edge(graph, to, from, edge))
  }
  let coordinates = Array::makei(103, index => {
    if index < 100 {
      @geo.Coordinate::new(
        @geo.FixedLongitude(index * 1000),
        @geo.FixedLatitude(0),
      )
    } else {
      @geo.Coordinate::new(
        @geo.FixedLongitude(0),
        @geo.FixedLatitude((index - 100) * 1000),
      )
    }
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
  let names = @model.StringTable::default()
  let suffixes = @model.SuffixTable::SuffixTable([])
  let geometries = @model.CompressedEdgeContainer::new()
  for conditional in [true, false] {
    let restrictions = @restriction_graph.construct_restriction_graph([
      {
        turn_path: WayPath({ from: 0U, via: [1U, 2U], to: 3U, }),
        is_only: false,
        condition: if conditional {
          @ds.parse_opening_hours("Mo 08:00-09:00")
        } else {
          []
        },
      },
    ])
    let descriptions = @ds.ConcurrentIDMap::new()
    let lanes = @model.transformTurnLaneMapIntoArrays(descriptions)
    let turns = @model.TurnDataContainer::new()
    let bearing_ids : @guidance_analysis.BearingClassesVector = [42U]
    let bearing_classes : @guidance_analysis.BearingClassesMap = @ds.ConcurrentIDMap::new()
    let entry_classes : @guidance_analysis.EntryClassesMap = @ds.ConcurrentIDMap::new()
    let checksum = Ref(1U)
    @guidance_analysis.annotate_turns(
      graph,
      node_data,
      coordinates,
      geometries,
      obstacles,
      @restriction_graph.new_restriction_map(restrictions),
      @restriction_graph.WayRestrictionMap::new(restrictions),
      names,
      suffixes,
      lanes,
      descriptions,
      [],
      turns,
      bearing_ids,
      bearing_classes,
      entry_classes,
      checksum,
    )
    assert_eq(checksum.val, 0x21846e1fU)
    assert_eq(bearing_ids.length(), 103)
    assert_eq(bearing_ids[0], 42U)
    assert_eq(bearing_ids[1], bearing_ids[2])
    assert_eq(bearing_ids[99], 0xffff_ffffU)
    assert_eq(bearing_ids[100], 0xffff_ffffU)
    assert_true(bearing_ids[2] != bearing_ids[101])
    turns.write((instructions, lane_ids, entry_ids, pre_turn, post_turn) => {
      let expected_post_turn = if conditional {
        [90.0, 90.0, 0.0, 90.0]
      } else {
        [90.0, 90.0, 0.0]
      }
      assert_eq(post_turn.map(bearing => bearing.get()), expected_post_turn)
      assert_eq(pre_turn[0].get(), 270.0)
      assert_eq(pre_turn[2].get(), 180.0)
      if conditional {
        assert_eq(pre_turn[1].get(), pre_turn[3].get())
        assert_eq(instructions[1], instructions[3])
        assert_eq(lane_ids[1], lane_ids[3])
        assert_eq(entry_ids[1], entry_ids[3])
      }
    })
  }
}
