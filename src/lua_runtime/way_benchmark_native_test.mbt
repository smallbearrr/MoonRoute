// MoonRoute infrastructure, no OSRM source.

///|
test "car profile synthetic node and way benchmark" {
  let count = 1000
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "src/lua_runtime/testdata/car.lua",
    [],
  )
  let node_buffer = @osmium.Buffer::new()
  for index in 0..<count {
    ignore(
      node_buffer.add_node(id=index.to_int64() + 1L, tags=[
        ("name", "synthetic node"),
      ]),
    )
  }
  let restriction_parser = @profile_api.RestrictionParser::new(
    false,
    false,
    environment.get_restrictions(),
  )
  let maneuver_override_parser = @profile_api.ManeuverOverrideRelationParser::new()
  environment.process_elements(
    @profile_api.ScriptingResults::new(osmium_buffer=node_buffer),
    restriction_parser,
    maneuver_override_parser,
  )

  let way_buffer = @osmium.Buffer::new()
  for index in 0..<count {
    ignore(
      way_buffer.add_way(
        id=index.to_int64() + 1L,
        nodes=[
          @osmium.NodeRef::new(ref=index.to_int64() + 1L),
          @osmium.NodeRef::new(ref=index.to_int64() + 2L),
        ],
        tags=[("highway", "primary"), ("name", "synthetic way")],
      ),
    )
  }
  let rounds = 5
  for round in 0..<rounds {
    let results = @profile_api.ScriptingResults::new(osmium_buffer=way_buffer)
    let start = @bench.monotonic_clock_start()
    environment.process_elements(
      results, restriction_parser, maneuver_override_parser,
    )
    let elapsed_ms = @bench.monotonic_clock_end(start) / 1000.0
    println(
      "car.lua round \{round + 1}: \{count} synthetic ways: \{elapsed_ms} ms",
    )
    assert_eq(results.resulting_ways.length(), count)
  }
  println(
    "Per way: 3 userdata plus 3 lazy-metatable callbacks; these are known creation sites, not the full heap allocation count",
  )
}
