// MoonRoute infrastructure, no OSRM source.

///|
fn test_way(tags : Array[(String, String)]) -> @osmium.Way {
  let buffer = @osmium.Buffer::new()
  ignore(
    buffer.add_way(
      id=1L,
      nodes=[@osmium.NodeRef::new(ref=1L), @osmium.NodeRef::new(ref=2L)],
      tags~,
    ),
  )
  buffer.ways()[0]
}

///|
test "native standard car honors vehicle-specific oneway exceptions" {
  let result = evaluate_way(
    test_way([("highway", "motorway"), ("oneway:motorcar", "no")]),
    @model.ProfileProperties::new(),
  )
  assert_eq(result.forward_travel_mode, @model.TRAVEL_MODE_DRIVING)
  assert_eq(result.backward_travel_mode, @model.TRAVEL_MODE_DRIVING)
}

///|
test "native standard car keeps ferry access blocks" {
  let result = evaluate_way(
    test_way([
      ("highway", "residential"),
      ("route", "ferry"),
      ("motorcar", "no"),
    ]),
    @model.ProfileProperties::new(),
  )
  assert_eq(result.forward_travel_mode, @model.TRAVEL_MODE_INACCESSIBLE)
  assert_eq(result.backward_travel_mode, @model.TRAVEL_MODE_INACCESSIBLE)
}

///|
test "native standard car permits proposed upgrades on real highways" {
  let result = evaluate_way(
    test_way([("highway", "primary"), ("proposed", "cycleway")]),
    @model.ProfileProperties::new(),
  )
  assert_eq(result.forward_travel_mode, @model.TRAVEL_MODE_DRIVING)
  assert_eq(result.backward_travel_mode, @model.TRAVEL_MODE_DRIVING)
}

///|
test "native standard car applies lane markings before width" {
  let result = evaluate_way(
    test_way([
      ("highway", "residential"),
      ("width", "5.5"),
      ("lane_markings", "no"),
    ]),
    @model.ProfileProperties::new(),
  )
  assert_true((result.forward_rate - 25.0 * 0.8 / 3.6).abs() < 0.0000001)
  assert_true((result.backward_rate - 25.0 * 0.8 / 3.6).abs() < 0.0000001)
}
