// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/plugins/viaroute.cpp

///|
test "route validates limits and endpoint waypoints before snapping" {
  let algorithms : &@routing.RoutingAlgorithmsInterface = @routing.RoutingAlgorithms::new_mld(
    @engine_types.MLDSearchEngineData::new(),
    None,
  )
  let coordinates = [0, 100, 200].map(lon => {
    @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(0))
  })
  let parameters = @engine_api.RouteParameters::new(
    base=@engine_api.BaseParameters::new(coordinates~),
    waypoints=[1, 2],
  )
  // The boolean flag can be sent with an explicit count of zero.
  parameters.alternatives = true
  for
    (limit, alternatives, expected_code, expected_message) in [
      (2, 0, "TooBig", "Number of entries 3 is higher than current maximum (2)"),
      (
        3, 0, "TooBig", "Requested number of alternatives is higher than current maximum (0)",
      ),
      (
        3, 1, "InvalidValue", "First and last coordinates must be specified as waypoints.",
      ),
    ] {
    let object : @json.Object = { values: Map([]), }
    let result : @ref.Ref[@engine_api.ResultT] = Ref(JsonObject(object))
    let plugin = @engine_plugins.ViaRoutePlugin::new(limit, alternatives)
    assert_true(plugin.handle_request(algorithms, parameters, result) is Error)
    assert_true(
      object.values["code"] is String({ value, }) && value == expected_code,
    )
    assert_true(
      object.values["message"] is String({ value, }) &&
      value == expected_message,
    )
  }
}
