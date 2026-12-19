// MoonRoute infrastructure, no OSRM source.

///|
fn write_customization_fixture(
  input : String,
  node_count : Int32,
) -> Unit raise {
  let sizes = [32, 128, 512]
  let partitions = sizes.map(size => {
    Array::makei(node_count, node => (node / size).reinterpret_as_uint())[:]
  })
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    partitions[:],
    sizes.map(size => (node_count / size).reinterpret_as_uint())[:],
  )
  let edges = random_cell_metric_graph(node_count.reinterpret_as_uint())
  let cells = @mld_data.CellStorageImpl::from_partition(
    partition,
    @mld_data.DynamicEdgeBasedGraph::from_edges(
      node_count.reinterpret_as_uint(),
      edges[:],
    ),
  )
  @mld_data.write_partition(input + ".osrm.partition", partition)
  @mld_data.write_cells(input + ".osrm.cells", cells)
  let edges = edges.map(edge => {
    @model.EdgeBasedEdge::with_data(edge.source, edge.target, edge.data.base)
  })
  @model.write_edge_based_graph(
    input + ".osrm.ebg",
    node_count.reinterpret_as_uint(),
    edges[:],
    42,
  )
  @model.write_edge_based_node_weights_durations_distances(
    input + ".osrm.enw",
    Array::makei(node_count, index => index % 89 + 1)[:],
    Array::makei(node_count, index => index % 37 + 1)[:],
    Array::makei(node_count, index => Float::from_int(index % 97) / 7.0F)[:],
  )
  @model.write_nodes(input + ".osrm.nbg_nodes", [], @model.PackedOSMIDs::new())
  let annotations = [0, 1].map(classes => @model.NodeBasedEdgeAnnotation::{
    string_view_id: 0,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: classes.to_byte(),
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  })
  let nodes = Array::makei(node_count, index => @model.EdgeBasedNode::{
    geometry_id: @base.GeometryID::new(0, true),
    component_id: { id: 1, is_tiny: false, },
    annotation_id: if index % 13 == 0 {
      1U
    } else {
      0U
    },
    segregated: false,
  })
  @model.write_node_data(
    input + ".osrm.ebg_nodes",
    @model.EdgeBasedNodeDataContainer::from_arrays(nodes, annotations),
  )
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("weight")
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 1)
  @model.write_profile_properties_file(input + ".osrm.properties", properties)
}

///|
fn remove_fixture(base : String, extensions : ArrayView[String]) -> Unit {
  for ext in extensions {
    @sys.fileio_remove(base + ext) catch {
      _ => ()
    }
  }
}

///|
fn fixture_extensions() -> ArrayView[String] {
  [
    ".osrm.partition", ".osrm.cells", ".osrm.ebg", ".osrm.enw", ".osrm.nbg_nodes",
    ".osrm.ebg_nodes", ".osrm.properties", ".osrm.datasource_names",
  ][:]
}

///|
test "customization artifacts are byte identical with one, two, and four workers" {
  let input = "customizer-artifacts-fixture"
  let output = "customizer-artifacts-result"
  let artifacts = [".osrm.cell_metrics", ".osrm.mldgr"]
  let reference_graph = "customizer-artifacts-reference.osrm.mldgr"
  defer remove_fixture(input, fixture_extensions())
  defer remove_fixture(output, artifacts[:])
  defer remove_fixture(reference_graph, [""][:])
  write_customization_fixture(input, 2048)
  let config = CustomizationConfig::new()
  config.use_default_output_names(input)
  config.output_path = output
  config.requested_num_threads = 1U
  assert_eq(Customizer::new().run(config), 0)
  let expected = artifacts.map(ext => read_metric_bytes(output + ext))
  let datasource_names = read_metric_bytes(input + ".osrm.datasource_names")

  // The graph written by the ordinary archive serializer must match the
  // streamed one, including direction bits, edge order and tar padding.
  let partition = @mld_data.MultiLevelPartitionImpl::new()
  @mld_data.read_partition(input + ".osrm.partition", partition)
  let (node_count, edges, checksum) = @model.read_edge_based_graph(
    input + ".osrm.ebg",
  )
  let directed = @mld_data.split_bidirectional_edges(edges[:])
  let tidied : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    directed[:],
  )
  let graph = @mld_data.MultiLevelGraph::new(partition, node_count, tidied[:])
  let (weights, durations) = @model.read_edge_based_node_weights_durations(
    input + ".osrm.enw",
  )
  let distances = @model.read_edge_based_node_distances(input + ".osrm.enw")
  @mld_data.write_customizer_graph_file(
    reference_graph,
    @mld_data.CustomizerMultiLevelGraph::from_partitioner_graph(
      graph,
      @base.VectorView::new(weights),
      @base.VectorView::new(durations),
      @base.VectorView::new(distances),
    ),
    checksum,
  )
  assert_true(read_metric_bytes(reference_graph) == expected[1])
  for workers in [2U, 4U] {
    config.requested_num_threads = workers
    assert_eq(Customizer::new().run(config), 0)
    for index, ext in artifacts {
      assert_true(
        read_metric_bytes(output + ext) == expected[index],
        msg="\{ext} differs with \{workers} workers",
      )
    }
    assert_true(
      read_metric_bytes(input + ".osrm.datasource_names") == datasource_names,
    )
  }
}
