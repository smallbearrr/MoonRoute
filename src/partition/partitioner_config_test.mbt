// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

///|
test "PartitionerConfig lists required and optional input files in order" {
  let config = PartitionerConfig::new()
  assert_eq(
    config.list_input_files(),
    "required .osrm.fileIndex\nrequired .osrm.ebg_nodes\nrequired .osrm.enw\noptional .osrm.hsgr\noptional .osrm.cnbg\n",
  )
}
