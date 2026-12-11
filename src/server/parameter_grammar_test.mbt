// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/nearest_parameter_grammar.hpp, include/server/api/route_parameters_grammar.hpp, include/server/api/table_parameter_grammar.hpp

///|
test "nearest count matches the unsigned field width" {
  let input = b"8,9.json?number=4294967295&skip_waypoints=true"
  let position = Ref(0)
  let params = @engine_api.NearestParameters::new()
  assert_true(@server.nearest_root_rule(input[:], position, params))
  assert_eq(position.val, input.length())
  assert_eq(params.number_of_results, 4294967295U)
  assert_true(params.base.skip_waypoints)

  let input = b"8,9?number=4294967296"
  position.val = 0
  let failed = @server.nearest_root_rule(input[:], position, params) catch {
    @base.Exception(_) => false
  }
  assert_false(failed)
  assert_eq(position.val, b"8,9?number=".length())
  assert_eq(params.number_of_results, 4294967295U)
}

///|
test "size parser accepts the full native unsigned range" {
  let position = Ref(0)
  assert_eq(@server.size_t_(b"2147483648"[:], position), Some(2147483648UL))
  assert_eq(position.val, 10)

  position.val = 1
  assert_eq(
    @server.size_t_(b"=18446744073709551615;"[:], position),
    Some(0xffffffffffffffffUL),
  )
  assert_eq(position.val, 21)

  position.val = 1
  assert_eq(@server.size_t_(b"=18446744073709551616;"[:], position), None)
  assert_eq(position.val, 1)
}

///|
test "route accumulates annotations and keeps the explicit straight option" {
  let input = @utf8.encode(
    "8,9;10,11?alternatives=true&alternatives=2&continue_straight=false" +
    "&continue_straight=default&steps=true&geometries=polyline6&overview=by_legs" +
    "&annotations=distance,speed&annotations=false&annotations=nodes&waypoints=0;1",
  )
  let position = Ref(0)
  let params = @engine_api.RouteParameters::new()
  assert_true(@server.route_root_rule(input[:], position, params))
  assert_eq(position.val, input.length())
  assert_eq(params.number_of_alternatives, 2U)
  assert_true(params.alternatives)
  assert_eq(params.continue_straight, Some(false))
  assert_true(params.steps)
  assert_true(params.geometries is Polyline6)
  assert_true(params.overview is ByLegs)
  let expected : @server.RouteAnnotationsType = Distance | Speed | Nodes
  assert_true(params.annotations_type == expected)
  assert_true(params.annotations)
  assert_eq(params.waypoints, [0, 1])
}

///|
test "table combines one annotation list and replaces it on a repeated option" {
  let input = @utf8.encode(
    "8,9;10,11?annotations=distance,duration&annotations=distance" +
    "&sources=1;0&sources=all&destinations=1&destinations=all" +
    "&fallback_coordinate=snapped&fallback_speed=+.5&scale_factor=2.25",
  )
  let position = Ref(0)
  let params = @engine_api.TableParameters::new()
  assert_true(@server.table_root_rule(input[:], position, params))
  assert_eq(position.val, input.length())
  assert_true(params.annotations is Distance)
  assert_eq(params.sources, [1, 0])
  assert_eq(params.destinations, [1])
  assert_true(params.fallback_coordinate_type is Snapped)
  assert_eq(params.fallback_speed, 0.5)
  assert_eq(params.scale_factor, 2.25)

  let input = b"duration,distance,"
  position.val = 0
  assert_true(@server.annotations_list(input[:], position) is Some(All))
  assert_eq(position.val, input.length() - 1)
}

///|
test "roots distinguish an unmatched option from a committed value failure" {
  let input = b"8,9?number=2&unknown=3"
  let position = Ref(0)
  let params = @engine_api.NearestParameters::new()
  assert_true(@server.nearest_root_rule(input[:], position, params))
  assert_eq(position.val, b"8,9?number=2".length())

  let input = b"8,9?number=2&number=-3"
  position.val = 0
  let failed = @server.nearest_root_rule(input[:], position, params) catch {
    @base.Exception(_) => false
  }
  assert_false(failed)
  assert_eq(position.val, b"8,9?number=2&number=".length())
  assert_eq(params.number_of_results, 2U)
}
