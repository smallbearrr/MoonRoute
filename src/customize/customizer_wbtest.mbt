// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/customize/customizer.cpp

///|
test "customization writes filtered metrics and a checksummed graph" {
  let input = "customizer-fixture"
  let output = "customizer-result"
  let config = CustomizationConfig::new()
  config.use_default_output_names(input)
  config.output_path = output
  defer {
    for
      ext in [
        ".osrm.partition", ".osrm.enw", ".osrm.ebg", ".osrm.nbg_nodes", ".osrm.cells",
        ".osrm.ebg_nodes", ".osrm.properties", ".osrm.datasource_names",
      ] {
      @sys.fileio_remove(input + ext) catch {
        _ => ()
      }
    }
    for ext in [".osrm.cell_metrics", ".osrm.mldgr"] {
      @sys.fileio_remove(output + ext) catch {
        _ => ()
      }
    }
  }
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [[0, 0, 1, 1]],
    [2],
  )
  let edges = [(0U, 1U), (1U, 3U), (2U, 0U)].mapi((turn, endpoints) => {
    let (source, target) = endpoints
    @model.EdgeBasedEdge::with_values(
      source,
      target,
      turn.reinterpret_as_uint(),
      @base.to_alias(7),
      @base.to_alias(11),
      @base.to_alias(3.5F),
      true,
      false,
    )
  })
  @mld_data.write_partition(input + ".osrm.partition", partition)
  @model.write_edge_based_graph(input + ".osrm.ebg", 4, edges[:], 42)
  let graph = @mld_data.load_edge_based_graph(input + ".osrm.ebg")
  let cells = @mld_data.CellStorageImpl::from_partition(partition, graph)
  @mld_data.write_cells(input + ".osrm.cells", cells)
  @model.write_edge_based_node_weights_durations_distances(
    input + ".osrm.enw",
    [0x8000001e, 70, 80, 90],
    [31, 71, 81, 91],
    [1, 2, 3, 4],
  )
  @model.write_nodes(input + ".osrm.nbg_nodes", [], @model.PackedOSMIDs::new())
  let class_masks : Array[@model.ClassData] = [0, 1]
  let annotations = class_masks.map(classes => @model.NodeBasedEdgeAnnotation::{
    string_view_id: 0,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  })
  let annotation_ids : Array[@base.AnnotationID] = [0, 1, 0, 0]
  let nodes = annotation_ids.map(annotation_id => @model.EdgeBasedNode::{
    geometry_id: @base.GeometryID::new(0, true),
    component_id: { id: 1, is_tiny: false, },
    annotation_id,
    segregated: false,
  })
  @model.write_node_data(
    input + ".osrm.ebg_nodes",
    @model.EdgeBasedNodeDataContainer::from_arrays(nodes, annotations),
  )
  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("custom_weight")
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 1)
  @model.write_profile_properties_file(input + ".osrm.properties", properties)

  assert_eq(Customizer::new().run(config), 0)
  let metrics : Map[String, Array[@mld_data.CellMetric]] = {
    "custom_weight": [],
  }
  @mld_data.read_cell_metrics(output + ".osrm.cell_metrics", metrics)
  let filtered_metrics = metrics["custom_weight"]
  assert_eq(filtered_metrics.length(), 2)
  let unrestricted = cells.get_const_cell(filtered_metrics[0], 1, 0)
  assert_eq(unrestricted.get_out_weight(0)[0].value(), 7)
  assert_eq(unrestricted.get_out_duration(0)[0].value(), 11)
  assert_eq(unrestricted.get_out_distance(0)[0].value(), 3.5F)
  let restricted = cells.get_const_cell(filtered_metrics[1], 1, 0)
  assert_eq(
    restricted.get_out_weight(0)[0].value(),
    @base.invalid_edge_weight.value(),
  )

  let result = @mld_data.CustomizerMultiLevelGraph::new(
    @mld_data.MultiLevelGraph::empty(),
    @base.VectorView::new([]),
    @base.VectorView::new([]),
    @base.VectorView::new([]),
  )
  let checksum = Ref(0U)
  @mld_data.read_customizer_graph_file(output + ".osrm.mldgr", result, checksum)
  assert_eq(checksum.val, 42U)
  assert_eq(result.graph().get_number_of_nodes(), 4)
  assert_eq(result.get_node_weight(0).value(), 30)
  assert_eq(result.get_node_duration(0).value(), 31)
  assert_eq(result.get_node_distance(0).value(), 1.0F)
  let edge = result.graph().find_edge(0, 1)
  assert_true(result.is_forward_edge(edge))
  assert_false(result.is_backward_edge(edge))
}
