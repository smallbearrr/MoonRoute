// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/customizer.hpp, src/customize/customizer.cpp

///|
pub struct Customizer {}

///|
pub fn Customizer::new() -> Customizer {
  Customizer::{ }
}

///|
priv struct PartitionGraphAdapter {
  graph : @mld_data.MultiLevelEdgeBasedGraph
  edge_ids : Array[@base.EdgeID]
}

///|
impl CustomizerGraph for PartitionGraphAdapter with fn get_number_of_nodes(self) {
  self.graph.get_number_of_nodes()
}

///|
impl CustomizerGraph for PartitionGraphAdapter with fn get_internal_edge_range(
  self,
  level,
  node,
) {
  let range = self.graph.get_internal_edge_range(level, node)
  self.edge_ids[range.first:range.last]
}

///|
impl CustomizerGraph for PartitionGraphAdapter with fn get_target(self, edge) {
  self.graph.get_target(edge)
}

///|
impl CustomizerGraph for PartitionGraphAdapter with fn get_edge_data(self, edge) {
  self.graph.get_edge_data(edge).base
}

///|
fn print_unreachable_statistics(
  partition : @mld_data.MultiLevelPartition,
  storage : @mld_data.CellStorage,
  metric : @mld_data.CellMetric,
) -> Unit {
  @base.Log::new(@base.LogInfo)
  .write("Unreachable nodes statistics per level")
  .flush()
  for level in 1..<partition.get_number_of_levels().to_int() {
    let level_id = level.to_byte()
    let num_cells = partition.get_number_of_cells(level_id)
    let mut invalid_sources = 0UL
    let mut invalid_destinations = 0UL
    for id in 0U..<num_cells {
      let cell = storage.get_const_cell(metric, level_id, id)
      for node in cell.get_source_nodes() {
        if cell
          .get_out_weight(node)
          .iter()
          .all(weight => weight == @base.invalid_edge_weight) {
          invalid_sources += 1UL
        }
      }
      for node in cell.get_destination_nodes() {
        if cell
          .get_in_weight(node)
          .iter()
          .all(weight => weight == @base.invalid_edge_weight) {
          invalid_destinations += 1UL
        }
      }
    }
    if invalid_sources > 0UL || invalid_destinations > 0UL {
      let sources = Float::from_uint64(invalid_sources) /
        Float::from_uint(num_cells)
      let destinations = Float::from_uint64(invalid_destinations) /
        Float::from_uint(num_cells)
      @base.Log::new(@base.LogWarning)
      .write(
        "Level \{level} unreachable boundary nodes per cell: \{sources} sources, \{destinations} destinations",
      )
      .flush()
    }
  }
}

///|
fn load_and_update_edge_expanded_graph(
  config : CustomizationConfig,
  partition : @mld_data.MultiLevelPartition,
) -> (
  @mld_data.MultiLevelEdgeBasedGraph,
  Array[@base.EdgeWeight],
  Array[@base.EdgeDuration],
  Array[@base.EdgeDistance],
  UInt32,
) raise {
  let updater = @updater.Updater::new(config.updater_config)
  let edges = []
  let node_weights = []
  let node_durations = []
  let connectivity_checksum = Ref(0U)
  let node_count = updater.load_and_update_edge_expanded_graph_with_durations(
    edges, node_weights, node_durations, connectivity_checksum,
  )
  let node_distances = @model.read_edge_based_node_distances(
    config.get_path(".osrm.enw"),
  )
  let directed = @mld_data.split_bidirectional_edges(edges[:])
  let tidied : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    directed[:],
  )
  let graph = @mld_data.MultiLevelGraph::new(partition, node_count, tidied[:])
  (
    graph,
    node_weights,
    node_durations,
    node_distances,
    connectivity_checksum.val,
  )
}

///|
fn customize_filtered_metrics(
  graph : @mld_data.MultiLevelEdgeBasedGraph,
  storage : @mld_data.CellStorage,
  customizer : CellCustomizer,
  node_filters : Array[Array[Bool]],
  workers : UInt32,
) -> Array[@mld_data.CellMetric] raise {
  let adapter : PartitionGraphAdapter = {
    graph,
    // Keep contiguous ID slices available for the search across all filters.
    edge_ids: Array::makei(graph.get_number_of_edges(), index => {
      index.reinterpret_as_uint()
    }),
  }
  node_filters.map(filter => {
    let metric = storage.make_metric()
    customizer.customize_with_workers(
      adapter,
      storage,
      filter[:],
      metric,
      workers,
    )
    metric
  })
}

///|
fn elapsed_seconds(start : @bench.Timestamp) -> Double {
  0.000001 * @bench.monotonic_clock_end(start).to_int64().to_double()
}

///|
pub fn Customizer::run(
  _self : Customizer,
  config : CustomizationConfig,
) -> Int32 raise {
  let loading_timer = @bench.monotonic_clock_start()
  let partition = @mld_data.MultiLevelPartitionImpl::new()
  @mld_data.read_partition(config.get_path(".osrm.partition"), partition)

  let (graph, node_weights, node_durations, node_distances, checksum) = load_and_update_edge_expanded_graph(
    config, partition,
  )
  let node_count = graph.get_number_of_nodes()
  // The graph and node weights are expected to have the same node count.
  for index, weight in node_weights {
    node_weights[index] = @base.to_alias(weight.value() & 0x7fffffff)
  }
  @base.Log::new(@base.LogInfo)
  .write(
    "Loaded edge based graph: \{graph.get_number_of_edges()} edges, \{node_count} nodes",
  )
  .flush()

  let storage = @mld_data.CellStorageImpl::new()
  @mld_data.read_cells(config.get_path(".osrm.cells"), storage)
  let loading_time = elapsed_seconds(loading_timer)
  let node_data = @model.read_node_data(config.get_path(".osrm.ebg_nodes"))
  let properties = @model.read_profile_properties_file(
    config.get_path(".osrm.properties"),
  )
  @base.Log::new(@base.LogInfo)
  .write("Loading partition data took \{loading_time} seconds")
  .flush()

  let customize_timer = @bench.monotonic_clock_start()
  let filters = @model.exclude_flags_to_node_filter(
    node_count.reinterpret_as_uint(),
    node_data,
    properties,
  )
  let metrics = customize_filtered_metrics(
    graph,
    storage,
    CellCustomizer::new(partition),
    filters,
    config.requested_num_threads,
  )
  let customize_time = elapsed_seconds(customize_timer)
  @base.Log::new(@base.LogInfo)
  .write("Cells customization took \{customize_time} seconds")
  .flush()

  @mld_data.print_cell_statistics(partition, storage)
  for metric in metrics {
    print_unreachable_statistics(partition, storage, metric)
  }

  let metrics_write_timer = @bench.monotonic_clock_start()
  let metric_exclude_classes = Map([(properties.get_weight_name(), metrics)])
  @mld_data.write_cell_metrics(
    config.get_output_path(".osrm.cell_metrics"),
    metric_exclude_classes,
  )
  let metrics_write_time = elapsed_seconds(metrics_write_timer)
  @base.Log::new(@base.LogInfo)
  .write("MLD customization writing took \{metrics_write_time} seconds")
  .flush()

  let graph_write_timer = @bench.monotonic_clock_start()
  let shaved_graph = @mld_data.CustomizerMultiLevelGraph::from_partitioner_graph(
    graph,
    @base.VectorView::new(node_weights),
    @base.VectorView::new(node_durations),
    @base.VectorView::new(node_distances),
  )
  @mld_data.write_customizer_graph_file(
    config.get_output_path(".osrm.mldgr"),
    shaved_graph,
    checksum,
  )
  let graph_write_time = elapsed_seconds(graph_write_timer)
  @base.Log::new(@base.LogInfo)
  .write("Graph writing took \{graph_write_time} seconds")
  .flush()
  0
}
