// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/storage/io_config.cpp

///|
test "copy preserves the original base path and all configured file lists" {
  let config = IOConfig::new([".required"], [".optional"], [".output"])
  config.use_default_output_names("original")
  let copied = config.copy()
  config.use_default_output_names("changed")
  assert_eq(copied.get_path(".required"), "original.required")
  assert_eq(copied.get_path(".optional"), "original.optional")
  assert_eq(copied.get_path(".output"), "original.output")
  assert_eq(config.get_path(".required"), "changed.required")
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_format" {
  let config = IOConfig::new(
    [".osrm.ebg", ".osrm.edges"],
    [".osrm.hsgr", ".osrm.cells"],
    [],
  )
  let output = config.list_input_files()
  assert_true(output.contains("required .osrm.ebg"))
  assert_true(output.contains("required .osrm.edges"))
  assert_true(output.contains("optional .osrm.hsgr"))
  assert_true(output.contains("optional .osrm.cells"))
  assert_true(output.contains("required .osrm.ebg\n"))
  assert_true(output.contains("optional .osrm.hsgr\n"))
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_empty_string_skipped" {
  let config = IOConfig::new(["", ".osrm.ebg"], [".osrm.hsgr"], [])
  let output = config.list_input_files()
  assert_false(output.contains("required \n"))
  assert_true(output.contains("required .osrm.ebg"))
  assert_true(output.contains("optional .osrm.hsgr"))
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_empty_lists" {
  let config = IOConfig::new([], [], [])
  assert_eq(config.list_input_files(), "")
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_required_only" {
  let config = IOConfig::new([".osrm.ebg", ".osrm.edges"], [], [])
  let output = config.list_input_files()
  assert_true(output.contains("required .osrm.ebg"))
  assert_true(output.contains("required .osrm.edges"))
  assert_false(output.contains("optional"))
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_optional_only" {
  let config = IOConfig::new([], [".osrm.hsgr", ".osrm.cells"], [])
  let output = config.list_input_files()
  assert_false(output.contains("required"))
  assert_true(output.contains("optional .osrm.hsgr"))
  assert_true(output.contains("optional .osrm.cells"))
}

///|
test "unit_tests/storage/io_config.cpp::io_config/list_input_files_deduplication" {
  let first = IOConfig::new(
    [".osrm.ebg", ".osrm.ebg_nodes", ".osrm.properties"],
    [],
    [],
  )
  let second = IOConfig::new(
    [".osrm.ebg", ".osrm.turn_weight_penalties", ".osrm.ebg_nodes"],
    [],
    [],
  )
  let seen : Map[String, Bool] = Map([])
  let output = first.list_input_files_with_seen(seen) +
    second.list_input_files_with_seen(seen)
  assert_eq(count_occurrences(output, "required .osrm.ebg\n"), 1)
  assert_eq(count_occurrences(output, "required .osrm.ebg_nodes\n"), 1)
  assert_eq(count_occurrences(output, "required .osrm.properties\n"), 1)
  assert_eq(
    count_occurrences(output, "required .osrm.turn_weight_penalties\n"),
    1,
  )
}

///|
fn count_occurrences(value : String, needle : String) -> Int32 {
  let mut count = 0
  let mut offset = 0
  while offset < value.length() {
    match value[offset:].find(needle) {
      Some(index) => {
        count = count + 1
        offset = offset + index + needle.length()
      }
      None => return count
    }
  }
  count
}
