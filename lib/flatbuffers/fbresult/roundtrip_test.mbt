// MoonRoute infrastructure, no OSRM source.

///|
test "result scalar and string fields" {
  let builder = @flatbuffers.Builder::new()
  let version = builder.create_string("東京")
  let result = FBResultBuilder::new(builder)
  result.add_data_version(version)
  let root = result.finish()
  finish_fbresult(builder, root)
  let table = @flatbuffers.root_table(builder.finished_bytes()[:])
  assert_false(table.get_bool(0, false))
  assert_eq(table.get_string(2), Some("東京"))
}

///|
test "direct metadata string vector" {
  let builder = @flatbuffers.Builder::new()
  let metadata = create_metadata_direct(builder, ["road", "rail"])
  builder.finish(metadata)
  let table = @flatbuffers.root_table(builder.finished_bytes()[:])
  assert_eq(table.vector_strings(0), ["road", "rail"])
}

///|
test "position structure vector" {
  let builder = @flatbuffers.Builder::new()
  let positions = create_position_vector(builder, [
    { longitude: 1.25, latitude: -3.5, },
    { longitude: 12.0, latitude: 45.5, },
  ])
  builder.start_table()
  builder.add_offset(0, positions)
  let root = builder.end_table()
  builder.finish(root)
  let table = @flatbuffers.root_table(builder.finished_bytes()[:])
  let items = table.vector_struct_bytes(0, 8)
  assert_eq(items.length(), 2)
  assert_eq(items[0].length(), 8)
  assert_eq(items[1].length(), 8)
}

///|
test "repeated construction produces identical bytes" {
  let build = fn() {
    let builder = @flatbuffers.Builder::new()
    let error = create_error_direct(builder, "NoRoute", "No route found")
    let result = FBResultBuilder::new(builder)
    result.add_code(error)
    let root = result.finish()
    finish_fbresult(builder, root)
    builder.finished_bytes()
  }
  assert_eq(build(), build())
}
