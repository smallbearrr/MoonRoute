// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/plugin_base.hpp

///|
test "plugin error responses preserve the selected format" {
  let plugin = @engine_plugins.BasePlugin::new()
  let object : @json.Object = {
    values: { "existing": @json.Value::Number({ value: 1.0, }) },
  }
  let json_result : @ref.Ref[@engine_api.ResultT] = Ref(JsonObject(object))
  assert_true(
    plugin.error("NoSegment", "No segment found", json_result) is Error,
  )
  assert_true(object.values["code"] is String({ value: "NoSegment", }))
  assert_true(
    object.values["message"] is String({ value: "No segment found", }),
  )
  assert_true(object.values["existing"] is Number({ value: 1.0, }))

  let text_result : @ref.Ref[@engine_api.ResultT] = Ref(String(b"old"))
  assert_true(
    plugin.error("NoSegment", "No segment found", text_result) is Error,
  )
  assert_true(
    text_result.val is String(b"code=NoSegment message=No segment found"),
  )

  let builder = @flatbuffers.Builder::new()
  let buffer_result : @ref.Ref[@engine_api.ResultT] = Ref(
    FlatBufferBuilder(builder),
  )
  assert_true(
    plugin.error("NoSegment", "No segment found", buffer_result) is Error,
  )
  let root = @flatbuffers.root_table(builder.finished_bytes()[:])
  assert_true(root.get_bool(0, false))
  let error = root.get_table(1).unwrap()
  assert_eq(error.get_string(0), Some("NoSegment"))
  assert_eq(error.get_string(1), Some("No segment found"))
}

///|
test "snapping retains a shared tiny component and otherwise uses available fallbacks" {
  let plugin = @engine_plugins.BasePlugin::new()
  let small = {
    ..@engine_types.PhantomNode::new(),
    component: { id: 1U, is_tiny: true, },
  }
  let shared = { ..small, component: { id: 2U, is_tiny: true, }, }
  let large = { ..small, component: { id: 3U, is_tiny: false, }, }
  let first = ([small, shared], [large])
  let second = ([shared], [large])
  let selected = plugin.snap_phantom_nodes([first, second])
  assert_eq(selected.map(group => group.map(node => node.component.id)), [
    [1U, 2U],
    [2U],
  ])
  let fallback = plugin.snap_phantom_nodes([first, ([large], []), ([small], [])])
  assert_eq(fallback.map(group => group.map(node => node.component.id)), [
    [3U],
    [3U],
    [1U],
  ])
  assert_true(plugin.snap_phantom_nodes([]).is_empty())
}

///|
test "failed snapping identifies the first mismatched coordinate" {
  let plugin = @engine_plugins.BasePlugin::new()
  let first = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let second = @geo.Coordinate::new(
    @geo.FixedLongitude(1),
    @geo.FixedLatitude(1),
  )
  let third = @geo.Coordinate::new(
    @geo.FixedLongitude(2),
    @geo.FixedLatitude(2),
  )
  let candidate = { ..@engine_types.PhantomNode::new(), input_location: first, }
  let match_at_start = ([candidate], [])
  assert_eq(
    plugin.missing_phantom_error_message([match_at_start, ([], [])], [
      first, second, third,
    ]),
    "Could not find a matching segment for coordinate 1",
  )
  assert_eq(
    plugin.missing_phantom_error_message([match_at_start], [first, second]),
    "Could not find a matching segment for coordinate 1",
  )
}
