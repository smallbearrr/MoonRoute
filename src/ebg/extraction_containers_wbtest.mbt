// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/extraction_containers.cpp

///|
test "parallel edge slots select by weight, duration and unsigned name bytes" {
  let extraction = ExtractionContainers::new()
  let first = @model.QueryNode::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
    @base.to_alias(10UL),
  )
  let second = { ..first, node_id: @base.to_alias(20UL), }
  extraction.used_node_id_list.append([
    second.node_id,
    first.node_id,
    second.node_id,
  ])
  extraction.all_nodes_list.append([second, first])
  extraction.prepare_nodes()
  let base = @model.InternalExtractorEdge::with_osm_nodes(
    first.node_id,
    second.node_id,
    @model.ByEdgeOrByMeterValue::new(),
    @model.ByEdgeOrByMeterValue::new(),
    @geo.Coordinate::new(first.lon, first.lat),
  )
  extraction.all_edges_list.append([base, base])
  extraction.set_source_coordinates()
  assert_false(
    physical_equal(extraction.all_edges_list[0], extraction.all_edges_list[1]),
  )

  let no_name : @model.NodeBasedEdgeAnnotation = {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  }
  extraction.all_edges_annotation_data_list.append([
    no_name,
    { ..no_name, string_view_id: 5, },
    { ..no_name, string_view_id: 6, },
  ])
  extraction.name_char_data.append([0xff, 0x7f])
  extraction.name_offsets.append([1, 2])
  let name_ranks = extraction.edge_name_ranks()
  assert_true(name_ranks[6] < name_ranks[5])
  assert_true(name_ranks[5] < name_ranks[0])
  let both = {
    ..base.result,
    source: 0,
    target: 1,
    flags: { ..base.result.flags, forward: true, backward: true, },
    weight: @base.to_alias(2),
    duration: @base.to_alias(20),
    annotation_data: 2,
  }
  extraction.all_edges_list[0].result = { ..both, annotation_data: 0, }
  extraction.all_edges_list[1].result = { ..both, annotation_data: 1, }
  extraction.all_edges_list.push({ ..base, result: both, })
  extraction.all_edges_list.push({
    ..base,
    result: {
      ..both,
      duration: @base.to_alias(10),
      flags: { ..both.flags, forward: false, },
    },
  })
  extraction.all_edges_list.push({
    ..base,
    result: { ..both, weight: @base.to_alias(3), duration: @base.to_alias(1), },
  })
  extraction.all_edges_list.sort_by((left, right) => {
    extraction.compare_extracted_edges(left.result, right.result)
  })
  extraction.select_directional_edges()
  let selected = extraction.all_edges_list.filter_map(edge => {
    let result = edge.result
    if result.source != @base.SPECIAL_NODEID {
      Some(result)
    } else {
      None
    }
  })
  assert_eq(selected.length(), 2)
  for result in selected {
    assert_eq(result.annotation_data, 2)
    assert_true(result.flags.forward)
    assert_false(result.flags.backward)
    assert_true(result.flags.is_split)
    if result.source == 0 {
      assert_eq(
        (result.source, result.target, result.duration.value()),
        (0U, 1U, 20),
      )
    } else {
      assert_eq(
        (result.source, result.target, result.duration.value()),
        (1U, 0U, 10),
      )
    }
  }
}

///|
test "packed-key sorting keeps equal-key values in input order" {
  let values : Array[(UInt32, UInt32, String)] = [
    (9U, 4U, "first invalid"),
    (2U, 8U, "second"),
    (9U, 3U, "third invalid"),
    (2U, 7U, "fourth"),
  ]
  sort_by_packed_key(values, (value, _) => {
    let target = if value.0 == 9U { 0U } else { value.1 }
    (value.0, target, 0)
  })
  assert_eq(values, [
    (2U, 7U, "fourth"),
    (2U, 8U, "second"),
    (9U, 4U, "first invalid"),
    (9U, 3U, "third invalid"),
  ])
}

///|
test "turn relations retain via-way direction and reject missing nodes" {
  let extraction = ExtractionContainers::new()
  let node_ids : Array[UInt64] = [10, 20, 30, 40, 40, 35, 20, 40, 60, 50]
  extraction.used_node_id_list.append(node_ids.map(id => @base.to_alias(id)))
  for id in [50UL, 40UL, 30UL, 20UL, 10UL, 35UL] {
    extraction.all_nodes_list.push(
      @model.QueryNode::new(
        @geo.FixedLongitude(0),
        @geo.FixedLatitude(0),
        @base.to_alias(id),
      ),
    )
  }
  let (from, via, to, broken) = (
    @base.to_alias(1UL),
    @base.to_alias(2UL),
    @base.to_alias(3UL),
    @base.to_alias(4UL),
  )
  extraction.ways_list.append([from, to, via, broken])
  extraction.way_node_id_offsets.append([2, 4, 7, 10])
  let path : @model.InputTurnPath = AsWayPath({ from, via: [via], to, })
  let missing : @model.InputTurnPath = AsWayPath({
    from,
    via: [via],
    to: broken,
  })
  let conditional : @model.InputTurnRestriction = {
    turn_path: path,
    is_only: true,
    condition: [{ times: [], weekdays: [], monthdays: [], modifier: Is24_7, }],
  }
  extraction.restrictions_list.append([
    conditional,
    { ..conditional, turn_path: missing, is_only: false, },
  ])
  extraction.external_maneuver_overrides_list.push({
    turn_path: path,
    via_node: @base.to_alias(35UL),
    maneuver: "uturn",
    direction: "right",
  })
  let restriction_ways = extraction.identify_restriction_ways()
  let override_ways = extraction.identify_maneuver_override_ways()
  extraction.prepare_nodes()
  extraction.prepare_restrictions(restriction_ways)
  extraction.prepare_maneuver_overrides(override_ways)
  assert_eq(extraction.used_node_id_list.map(id => id.value()), [
    10UL, 20UL, 30UL, 35UL, 40UL, 50UL,
  ])
  assert_eq(extraction.turn_restrictions.length(), 1)
  let restriction = extraction.turn_restrictions[0]
  let resolved = restriction.turn_path.as_via_way_path()
  assert_eq((resolved.from, resolved.via, resolved.to), (0U, [1U, 3U, 4U], 2U))
  assert_true(restriction.is_only)
  let input_condition = extraction.restrictions_list[0].condition
  assert_eq(input_condition.length(), 1)
  assert_eq(extraction.restrictions_list[1].condition.length(), 1)
  assert_eq(restriction.condition.length(), 1)
  assert_eq(restriction.condition[0].modifier, input_condition[0].modifier)
  assert_false(physical_equal(restriction.condition, input_condition))
  restriction.condition.clear()
  assert_eq(input_condition.length(), 1)
  assert_eq(extraction.internal_maneuver_overrides.length(), 1)
  let maneuver = extraction.internal_maneuver_overrides[0]
  assert_eq(maneuver.instruction_node, 3)
  assert_eq(maneuver.override_type, @model.Turn)
  assert_eq(maneuver.direction, @model.Right)
}

///|
test "via-node restrictions preserve independent weekday conditions" {
  let extraction = ExtractionContainers::new()
  let (a, b, c) : (@base.OSMNodeID, @base.OSMNodeID, @base.OSMNodeID) = (
    @base.to_alias(10UL),
    @base.to_alias(20UL),
    @base.to_alias(30UL),
  )
  let from : @base.OSMWayID = @base.to_alias(1UL)
  let to : @base.OSMWayID = @base.to_alias(2UL)
  extraction.used_node_id_list.append([a, b, b, c])
  extraction.ways_list.append([from, to])
  extraction.way_node_id_offsets.append([2, 4])
  for id in [a, b, c] {
    extraction.all_nodes_list.push(
      @model.QueryNode::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0), id),
    )
  }
  let input : @model.InputTurnRestriction = {
    turn_path: AsNodePath({ from, via: b, to, }),
    is_only: false,
    condition: [
      {
        times: [
          {
            from: { event: NoEvent, minutes: 7 * 60, },
            to: { event: NoEvent, minutes: 9 * 60, },
          },
        ],
        weekdays: [{ weekdays: 0b0111110, overnight_weekdays: 0b1111100, }],
        monthdays: [],
        modifier: Open,
      },
    ],
  }
  extraction.restrictions_list.push(input)
  let ways = extraction.identify_restriction_ways()
  extraction.prepare_nodes()
  extraction.prepare_restrictions(ways)

  assert_eq(extraction.turn_restrictions.length(), 1)
  let output = extraction.turn_restrictions[0]
  let path = output.turn_path.as_via_node_path()
  assert_eq((path.from, path.via, path.to), (0U, 1U, 2U))
  assert_eq(extraction.restrictions_list[0].condition.length(), 1)
  assert_eq(output.condition.length(), 1)
  let input_hours = input.condition[0]
  let output_hours = output.condition[0]
  assert_eq(output_hours.modifier, input_hours.modifier)
  assert_eq(output_hours.times, input_hours.times)
  assert_eq(output_hours.weekdays, input_hours.weekdays)
  output_hours.times.clear()
  output_hours.weekdays.clear()
  assert_eq(input_hours.times.length(), 1)
  assert_eq(input_hours.weekdays.length(), 1)
}
