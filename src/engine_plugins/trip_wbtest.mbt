// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/plugins/trip.cpp

///|
test "trip endpoint constraints preserve the directed duration table" {
  let durations : Array[@base.EdgeDuration] = [0, 3, 5, 7, 0, 11, 13, 17, 0].map(duration => {
      @base.to_alias(duration)
    },
  )
  let invalid = @base.from_alias(@base.invalid_edge_duration)
  for
    (fixed_start, fixed_end, roundtrip, expected) in [
      (true, true, false, [0, 3, invalid, invalid, 0, 11, 0, invalid, 0]),
      (true, true, true, [0, 3, invalid, invalid, 0, 11, 0, invalid, 0]),
      (true, false, false, [0, 3, 5, 0, 0, 11, 0, 17, 0]),
      (false, true, false, [0, 3, 5, 7, 0, 11, 0, 0, 0]),
      (true, false, true, [0, 3, 5, 7, 0, 11, 13, 17, 0]),
      (false, true, true, [0, 3, 5, 7, 0, 11, 13, 17, 0]),
    ] {
    let table = @ds.DistTableWrapper::new(durations, 3)
    constrain_trip_table(table, fixed_start, fixed_end, roundtrip)
    assert_eq(
      table.get_table().map(duration => @base.from_alias(duration)),
      expected,
    )
  }
}
