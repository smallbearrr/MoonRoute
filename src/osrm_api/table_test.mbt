// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/table.cpp

///|
fn table_json(
  params : @osrm_api.TableParameters,
  json_only : Bool,
) -> (@base.Status, @json.Object) raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  if json_only {
    engine.table(params)
  } else {
    let result = new_json_result()
    let status = engine.table_with_status(params, result)
    (status, json_payload(result.val))
  }
}

///|
fn assert_valid_waypoints(waypoints : ArrayView[@json.Value]) -> Unit raise {
  for waypoint in waypoints {
    let location = as_array(as_object(waypoint).values["location"])
    assert_true(
      coordinate(as_number(location[0]), as_number(location[1])).is_valid(),
    )
  }
}

///|
fn assert_fb_waypoints(waypoints : ArrayView[@flatbuffers.Table]) -> Unit raise {
  for waypoint in waypoints {
    let location = require_value(waypoint.get_struct_bytes(3, 8))
    let lon = Float::reinterpret_from_uint(location.unsafe_read_uint32_le(0)).to_double()
    let lat = Float::reinterpret_from_uint(location.unsafe_read_uint32_le(4)).to_double()
    assert_true(coordinate(lon, lat).is_valid())
  }
}

///|
fn test_single_table_cell(
  json_only : Bool,
  skip_waypoints : Bool,
) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(3, dummy_location()),
  )
  base.skip_waypoints = skip_waypoints
  let params = @osrm_api.TableParameters::new(
    base~,
    sources=[0],
    destinations=[2],
    annotations=All,
  )
  let (status, response) = table_json(params, json_only)
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  for field in ["durations", "distances"] {
    let matrix = as_array(response.values[field])
    assert_eq(matrix.length(), 1)
    for row in matrix {
      assert_eq(as_array(row).length(), 1)
    }
  }
  if skip_waypoints {
    assert_false(response.values.contains("destinations"))
    assert_false(response.values.contains("sources"))
  } else {
    for field in ["destinations", "sources"] {
      let waypoints = as_array(response.values[field])
      assert_eq(waypoints.length(), 1)
      assert_valid_waypoints(waypoints)
    }
  }
}

///|
fn test_table_three_coords_one_source_one_dest_matrix(
  json_only : Bool,
) -> Unit raise {
  test_single_table_cell(json_only, false)
}

///|
fn test_table_three_coords_one_source_one_dest_matrix_no_waypoints(
  json_only : Bool,
) -> Unit raise {
  test_single_table_cell(json_only, true)
}

///|
fn test_table_three_coords_one_source_matrix(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(3, dummy_location()),
  )
  let params = @osrm_api.TableParameters::new(base~, sources=[0])
  let (status, response) = table_json(params, json_only)
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  let durations = as_array(response.values["durations"])
  assert_eq(durations.length(), 1)
  for index, value in durations {
    let row = as_array(value)
    assert_eq(as_number(row[index]), 0.0)
    assert_eq(row.length(), 3)
  }
  let destinations = as_array(response.values["destinations"])
  assert_eq(destinations.length(), 3)
  assert_valid_waypoints(destinations)
  let sources = as_array(response.values["sources"])
  assert_eq(sources.length(), 1)
  assert_valid_waypoints(sources)
}

///|
fn test_table_three_coordinates_matrix(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(3, dummy_location()),
  )
  let params = @osrm_api.TableParameters::new(base~, annotations=Duration)
  let (status, response) = table_json(params, json_only)
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  let durations = as_array(response.values["durations"])
  assert_eq(durations.length(), 3)
  for index, value in durations {
    let row = as_array(value)
    assert_eq(as_number(row[index]), 0.0)
    assert_eq(row.length(), 3)
  }
  assert_valid_waypoints(as_array(response.values["destinations"]))
  let sources = as_array(response.values["sources"])
  assert_eq(sources.length(), 3)
  assert_valid_waypoints(sources)
}

///|
fn test_table_no_segment_for_some_coordinates(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(2, dummy_location()),
    radiuses=[Some(0.0), None],
  )
  let (status, response) = table_json(
    @osrm_api.TableParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Error)
  assert_eq(as_string(response.values["code"]), "NoSegment")
  assert_eq(
    as_string(response.values["message"]),
    "Could not find a matching segment for coordinate 0",
  )
}

///|
fn test_table_fb(skip_waypoints : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(3, dummy_location()),
  )
  base.skip_waypoints = skip_waypoints
  let params = @osrm_api.TableParameters::new(
    base~,
    sources=[0],
    destinations=[2],
    annotations=All,
  )
  let engine = make_osrm_fixture()
  defer engine.close()
  let result = new_fb_result()
  let status = engine.table_with_status(params, result)
  assert_true(status is @base.Ok || status is @base.Error)
  let fb = fb_payload(result.val)
  assert_false(fb.get_bool(0, false))
  let table = require_value(fb.get_table(5))
  assert_true(fb_has_field(table, 0))
  assert_eq(table.vector_len(0), 1)
  assert_true(fb_has_field(table, 3))
  assert_eq(table.vector_len(3), 1)
  if skip_waypoints {
    assert_false(fb_has_field(table, 4))
    assert_false(fb_has_field(fb, 3))
  } else {
    let destinations = table.vector_tables(4)
    assert_eq(destinations.length(), 1)
    assert_fb_waypoints(destinations)
    let sources = fb.vector_tables(3)
    assert_eq(sources.length(), 1)
    assert_fb_waypoints(sources)
  }
}

///|
test "unit_tests/library/table.cpp::table/test_table_serialiaze_fb" {
  test_table_fb(false)
}

///|
test "unit_tests/library/table.cpp::table/test_table_serialiaze_fb_no_waypoints" {
  test_table_fb(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_one_dest_matrix_old_api" {
  test_table_three_coords_one_source_one_dest_matrix(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_one_dest_matrix_new_api" {
  test_table_three_coords_one_source_one_dest_matrix(false)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_one_dest_matrix_no_waypoints_old_api" {
  test_table_three_coords_one_source_one_dest_matrix_no_waypoints(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_one_dest_matrix_no_waypoints_new_api" {
  test_table_three_coords_one_source_one_dest_matrix_no_waypoints(false)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_matrix_old_api" {
  test_table_three_coords_one_source_matrix(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coords_one_source_matrix_new_api" {
  test_table_three_coords_one_source_matrix(false)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coordinates_matrix_old_api" {
  test_table_three_coordinates_matrix(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_three_coordinates_matrix_new_api" {
  test_table_three_coordinates_matrix(false)
}

///|
test "unit_tests/library/table.cpp::table/test_table_no_segment_for_some_coordinates_old_api" {
  test_table_no_segment_for_some_coordinates(true)
}

///|
test "unit_tests/library/table.cpp::table/test_table_no_segment_for_some_coordinates_new_api" {
  test_table_no_segment_for_some_coordinates(false)
}
