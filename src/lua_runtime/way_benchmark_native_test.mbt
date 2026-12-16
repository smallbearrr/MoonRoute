// MoonRoute infrastructure, no OSRM source.

///|
test "car profile synthetic node and way benchmark" {
  let environment = @lua_runtime.Sol2ScriptingEnvironment::new(
    "src/lua_runtime/testdata/car.lua",
    [],
  )
  let restriction_parser = @profile_api.RestrictionParser::new(
    false,
    false,
    environment.get_restrictions(),
  )
  let maneuver_override_parser = @profile_api.ManeuverOverrideRelationParser::new()
  let buffer = @osmium.Buffer::new()
  for id in 1..<=1000 {
    ignore(buffer.add_node(id=id.to_int64()))
  }
  for id in 1..<=1000 {
    let node_id = id.to_int64()
    ignore(
      buffer.add_way(
        id=node_id,
        nodes=[
          @osmium.NodeRef::new(ref=node_id),
          @osmium.NodeRef::new(ref=(node_id + 1L).min(1000L)),
        ],
        tags=[("highway", "residential"), ("maxspeed", "30")],
      ),
    )
  }
  let samples : Array[Double] = []
  for _ in 0..<5 {
    let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
    let start = @bench.monotonic_clock_start()
    environment.process_elements(
      results, restriction_parser, maneuver_override_parser,
    )
    samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_eq(results.resulting_ways.length(), 1000)
  }
  samples.sort()
  println(
    "car.lua 1000 nodes + 1000 ways, median ms: \{samples[2]}, samples: \{Repr(samples)}",
  )
}
