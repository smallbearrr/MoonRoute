// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
test "partition options accept inline values" {
  let config = @partition.PartitionerConfig::new()
  assert_true(
    parse_arguments(
      [
        "osrm-partition", "roads.osrm", "--threads=4", "--balance=1.1", "--output=partitioned",
        "--max-cell-sizes=32,64,",
      ],
      config,
    )
    is Proceed("INFO"),
  )
  assert_eq(config.requested_num_threads, 4U)
  assert_eq(config.balance, 1.1)
  assert_eq(config.output_path, "partitioned")
  assert_eq(config.max_cell_sizes, [32, 64])
}

///|
test "a corrupt partition input returns its runtime error code" {
  let base_path = "partition_corrupt_input_\{@env.now()}"
  let extensions = [".osrm.ebg", ".osrm.cnbg_to_ebg", ".osrm.cnbg"]
  defer (for extension in extensions {
    @sys.fileio_remove(base_path + extension) catch {
      _ => ()
    }
  })
  for extension in extensions {
    let descriptor = @sys.fileio_open(
      base_path + extension,
      true,
      true,
      true,
      false,
      false,
    )
    @sys.fileio_close(descriptor)
  }
  let log_policy = @base.get_instance()
  let old_level = log_policy.get_level()
  defer log_policy.set_level(old_level)
  assert_eq(
    run(["osrm-partition", base_path + ".osrm", "--threads=1"]),
    @base.FileIOError.value(),
  )
}
