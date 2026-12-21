// MoonRoute infrastructure, no OSRM source.

///|
test "way processing benchmark" {
  let state = @vm.State::new()
  let script =
    #|local speeds = { primary = 65, residential = 25, service = 15 }
    #|local way = { tags = {} }
    #|function way:get_value_by_key(key)
    #|  return self.tags[key]
    #|end
    #|function process_way(way, result)
    #|  local highway = way:get_value_by_key('highway')
    #|  local speed = speeds[highway]
    #|  if not speed or way:get_value_by_key('access') == 'no' then
    #|    return false
    #|  end
    #|  local maxspeed = tonumber(way:get_value_by_key('maxspeed'))
    #|  if maxspeed and maxspeed < speed then speed = maxspeed end
    #|  result.forward_speed = speed
    #|  result.backward_speed = speed
    #|  if way:get_value_by_key('oneway') == 'yes' then
    #|    result.backward_speed = 0
    #|  end
    #|  return true
    #|end
    #|local result = {}
    #|local total = 0
    #|for i = 1, 20000 do
    #|  way.tags.highway = i % 2 == 0 and 'primary' or 'residential'
    #|  way.tags.maxspeed = '50'
    #|  way.tags.oneway = i % 2 == 0 and 'yes' or 'no'
    #|  if process_way(way, result) then
    #|    total = total + result.forward_speed + result.backward_speed
    #|  end
    #|end
    #|return total
  let process_ways = state.load(@utf8.encode(script), "=way-benchmark")
  let samples = []
  for _ in 0..<5 {
    let start = @bench.monotonic_clock_start()
    let result = state.call(process_ways, [])
    samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_eq(result[0].as_int(), Some(1000000L))
  }
  samples.sort()
  println("20,000 ways: \{samples[2]} ms median, samples: \{Repr(samples)}")
}
