// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/header_size.hpp, unit_tests/server/header_size.cpp

///|
fn generate_worst_case_request(num_coordinates : Int32) -> String {
  if num_coordinates == 0 {
    "/table/v1/driving/"
  } else {
    let request = StringBuilder::new()
    request.write_string("/table/v1/driving/")
    for i in 0..<num_coordinates {
      request.write_string("179.123456,89.123456")
      if i < num_coordinates - 1 {
        request.write_string(";")
      }
    }
    request.write_string("?radiuses=")
    for i in 0..<num_coordinates {
      request.write_string("999")
      if i < num_coordinates - 1 {
        request.write_string(";")
      }
    }
    request.write_string("&sources=")
    write_indices(request, num_coordinates)
    request.write_string("&destinations=")
    write_indices(request, num_coordinates)
    request.write_string("&approaches=")
    for i in 0..<num_coordinates {
      request.write_string("unrestricted")
      if i < num_coordinates - 1 {
        request.write_string(";")
      }
    }
    request.to_string()
  }
}

///|
fn write_indices(request : StringBuilder, num_coordinates : Int32) -> Unit {
  for i in 0..<num_coordinates {
    request.write_string("9999")
    if i < num_coordinates - 1 {
      request.write_string(";")
    }
  }
}

///|
test "unit_tests/server/header_size.cpp::header_size/minimum_header_size" {
  let config = @engine_main.EngineConfig::new()
  config.max_locations_trip = 0
  config.max_locations_viaroute = 0
  config.max_locations_distance_table = 0
  config.max_locations_map_matching = 0
  assert_eq(deriveMaxHeaderSize(config), 8U * 1024U)
}

///|
test "unit_tests/server/header_size.cpp::header_size/negative_values_treated_as_zero" {
  let config = @engine_main.EngineConfig::new()
  assert_eq(deriveMaxHeaderSize(config), 8U * 1024U)
}

///|
test "unit_tests/server/header_size.cpp::header_size/calculation_formula_verification" {
  for num_coordinates in [10, 100, 1000, 10000] {
    let config = @engine_main.EngineConfig::new()
    config.max_locations_trip = num_coordinates
    config.max_locations_viaroute = num_coordinates
    config.max_locations_distance_table = num_coordinates
    config.max_locations_map_matching = num_coordinates
    let calculated_size = deriveMaxHeaderSize(config)
    let worst_case_request = generate_worst_case_request(num_coordinates)
    assert_true(calculated_size.to_int() > worst_case_request.length())
  }
}

///|
test "unit_tests/server/header_size.cpp::header_size/minimum_body_size" {
  let zeroed = @engine_main.EngineConfig::new()
  zeroed.max_locations_trip = 0
  zeroed.max_locations_viaroute = 0
  zeroed.max_locations_distance_table = 0
  zeroed.max_locations_map_matching = 0
  assert_eq(deriveMaxBodySize(zeroed), 1024UL * 1024UL)

  let defaulted = @engine_main.EngineConfig::new()
  assert_eq(deriveMaxBodySize(defaulted), 1024UL * 1024UL)
}

///|
test "unit_tests/server/header_size.cpp::header_size/body_size_grows_with_the_coordinate_limit" {
  let config = @engine_main.EngineConfig::new()
  config.max_locations_trip = 0
  config.max_locations_viaroute = 0
  config.max_locations_distance_table = 0
  config.max_locations_map_matching = 100000

  let size = deriveMaxBodySize(config)
  assert_true(size > 1024UL * 1024UL)
  let encoded_coordinate = "[13.388860,52.517037],"
  let encoded_options = "[90,10],100,\"unrestricted\","
  assert_true(
    size >
    100000UL *
    (encoded_coordinate.length() + encoded_options.length()).to_uint64(),
  )
}
