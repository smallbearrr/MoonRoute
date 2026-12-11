// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/extractor_callbacks.cpp

///|
test "way callbacks split directional edges and reuse lane and name IDs" {
  let memory = @ebg.ExtractionContainers::new()
  let classes : @extractor_main.ClassesMap = Map([])
  let lanes : @model.LaneDescriptionMap = @ds.ConcurrentIDMap::new()
  let properties = @model.ProfileProperties::new()
  properties.fallback_to_duration = false
  let callbacks = @extractor_main.ExtractorCallbacks::new(
    memory, classes, lanes, properties,
  )
  let input : @osmium.Way = {
    id: 10L,
    version: 0U,
    visible: true,
    timestamp: 0L,
    uid: 0,
    changeset: 0L,
    user: "",
    tags: @osmium.TagList::new(),
    nodes: [
      @osmium.NodeRef::new(ref=21L),
      @osmium.NodeRef::new(ref=22L),
      @osmium.NodeRef::new(ref=23L),
    ],
  }
  let parsed = @profile_api.ExtractionWay::new()
  parsed.forward_travel_mode = @model.TRAVEL_MODE_DRIVING
  parsed.backward_travel_mode = @model.TRAVEL_MODE_DRIVING
  parsed.duration = 20.0
  parsed.forward_rate = 2.0
  parsed.backward_rate = 4.0
  parsed.name = "É"
  parsed.destinations = "D"
  parsed.pronunciation = "P"
  parsed.forward_ref = "F"
  parsed.backward_ref = "B"
  parsed.exits = "X"
  parsed.turn_lanes_forward = "left;left|"
  parsed.turn_lanes_backward = "left|;"
  parsed.forward_classes["toll"] = true
  parsed.backward_restricted = true

  callbacks.process_way(input, parsed)

  assert_eq(memory.name_offsets, [
    0, 0, 0, 0, 0, 0, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12,
  ])
  assert_eq(memory.name_char_data, @utf8.encode("ÉDPFXÉDPBX").to_array())
  let annotations = memory.all_edges_annotation_data_list
  assert_eq(annotations.map(annotation => annotation.string_view_id), [5U, 10U])
  assert_eq(annotations.map(annotation => annotation.lane_description_id), [
    1, 1,
  ])
  assert_eq(annotations.map(annotation => annotation.classes), [1, 0])
  let lane_arrays = @model.transformTurnLaneMapIntoArrays(lanes)
  assert_eq(lane_arrays.offsets, [0U, 0U, 2U])
  assert_eq(lane_arrays.masks, [@model.left, @model.none])
  let edges = memory.all_edges_list
  assert_eq(edges.length(), 4)
  assert_eq(edges.map(edge => edge.result.annotation_data), [0U, 0U, 1U, 1U])
  assert_eq(edges.map(edge => edge.result.osm_source_id.value()), [
    21UL, 22UL, 21UL, 22UL,
  ])
  assert_eq(edges.map(edge => edge.result.osm_target_id.value()), [
    22UL, 23UL, 22UL, 23UL,
  ])
  assert_true(edges[0].result.flags.forward && !edges[0].result.flags.backward)
  assert_true(!edges[2].result.flags.forward && edges[2].result.flags.backward)
  assert_true(edges[0].result.flags.is_split && edges[2].result.flags.is_split)
  assert_true(edges[2].result.flags.restricted)
  assert_eq(edges[0].weight_data.call(12.0), 6.0)
  assert_eq(edges[2].weight_data.call(12.0), 3.0)
  assert_eq(edges[0].duration_data.call(12.0), 10.0)
  assert_eq(edges[2].result.flags.road_classification.get_number_of_lanes(), 4)
  assert_eq(parsed.road_classification.get_number_of_lanes(), 0)
  assert_eq(memory.used_node_id_list.map(id => id.value()), [21UL, 22UL, 23UL])
  assert_eq(memory.ways_list.map(id => id.value()), [10UL])
  assert_eq(memory.way_node_id_offsets, [0, 3])

  callbacks.process_way({ ..input, id: 11L, }, parsed)
  assert_eq(memory.name_char_data.length(), 12)
  assert_eq(annotations.map(annotation => annotation.string_view_id), [
    5U, 10U, 5U, 10U,
  ])
  assert_eq(memory.way_node_id_offsets, [0, 3, 6])
}
