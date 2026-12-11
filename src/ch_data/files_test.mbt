// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/contractor/files.cpp

///|
test "unit_tests/contractor/files.cpp::tar/read_write_hsgr" {
  let reference_connectivity_checksum = 0xDEADBEEFU
  let edge_data_1 = EdgeData::new(
    0U,
    false,
    @base.to_alias(3),
    @base.to_alias(3),
    @base.to_alias(0.0),
    true,
    true,
  )
  let edge_data_2 = EdgeData::new(
    0U,
    false,
    @base.to_alias(1),
    @base.to_alias(1),
    @base.to_alias(0.0),
    true,
    true,
  )
  let reference_graph = QueryGraph::new(6U, [
    { source: 0U, target: 1U, data: edge_data_1, },
    { source: 0U, target: 5U, data: edge_data_2, },
    { source: 1U, target: 3U, data: edge_data_1, },
    { source: 1U, target: 4U, data: edge_data_2, },
    { source: 3U, target: 1U, data: edge_data_2, },
    { source: 4U, target: 3U, data: edge_data_2, },
    { source: 5U, target: 1U, data: edge_data_2, },
  ])
  let reference_filters : Array[Array[Bool]] = [
    [false, false, true, true, false, false, true],
    [true, false, true, false, true, false, true],
    [false, false, false, false, false, false, false],
    [true, true, true, true, true, true, true],
  ]
  let reference_edge_filter : @base.Vector[@base.Vector[Bool]] = @base.Vector::new()
  for filter in reference_filters {
    reference_edge_filter.push(@base.Vector::new(data=filter))
  }
  let reference_metrics : Map[String, ContractedMetric] = Map([
    (
      "duration",
      { graph: reference_graph, edge_filter: reference_edge_filter, },
    ),
  ])

  let path = "read_write_hsgr_test.osrm.hsgr"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_graph(path, reference_metrics, reference_connectivity_checksum)

  let edge_filter : @base.Vector[@base.Vector[Bool]] = @base.Vector::new()
  let metrics : Map[String, ContractedMetric] = Map([
    ("duration", { graph: QueryGraph::empty(), edge_filter, }),
  ])
  let connectivity_checksum = read_graph(path, metrics)
  assert_eq(connectivity_checksum, reference_connectivity_checksum)
  assert_eq(
    metrics["duration"].edge_filter.size(),
    reference_metrics["duration"].edge_filter.size(),
  )
  assert_eq(
    metrics["duration"].edge_filter[0].view().data(),
    reference_metrics["duration"].edge_filter[0].view().data(),
  )
  assert_eq(
    metrics["duration"].edge_filter[1].view().data(),
    reference_metrics["duration"].edge_filter[1].view().data(),
  )
  assert_eq(
    metrics["duration"].edge_filter[2].view().data(),
    reference_metrics["duration"].edge_filter[2].view().data(),
  )
  assert_eq(
    metrics["duration"].edge_filter[3].view().data(),
    reference_metrics["duration"].edge_filter[3].view().data(),
  )
}
