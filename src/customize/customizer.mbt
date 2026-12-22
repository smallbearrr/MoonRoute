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
}

///|
impl CellGraph for PartitionGraphAdapter with fn number_of_nodes(self) {
  self.graph.get_number_of_nodes()
}

///|
impl CellGraph for PartitionGraphAdapter with fn internal_edges(
  self,
  level,
  node,
) {
  {
    start: self.graph.begin_edges(node).reinterpret_as_int(),
    end: self.graph.begin_border_edges(level, node).reinterpret_as_int(),
    ids: [],
  }
}

///|
impl CellGraph for PartitionGraphAdapter with fn target(self, edge) {
  self.graph.get_target(edge)
}

///|
impl CellGraph for PartitionGraphAdapter with fn edge_data(self, edge) {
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
  let reading_timer = @bench.monotonic_clock_start()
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
  log_stage("read and update .osrm.ebg and .osrm.enw", reading_timer)
  let preparation_timer = @bench.monotonic_clock_start()
  let tidied = prepare_customizer_edges(
    edges[:],
    split=true,
    node_count=Some(node_count),
  )
  log_stage("split and sort directed edges", preparation_timer)
  let graph_timer = @bench.monotonic_clock_start()
  let graph = build_customization_graph(partition, node_count, tidied[:])
  log_stage("build multilevel graph", graph_timer)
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
  let adapter : PartitionGraphAdapter = { graph, }
  let filtered_metrics : Array[FilteredCellMetric] = node_filters.map(filter => {
    allowed_nodes: filter[:],
    metric: storage.make_metric(),
  })
  customizer.customize_with_workers(
    adapter,
    storage,
    filtered_metrics[:],
    workers,
  )
  filtered_metrics.map(filtered => filtered.metric)
}

///|
fn elapsed_seconds(start : @bench.Timestamp) -> Double {
  0.000001 * @bench.monotonic_clock_end(start).to_int64().to_double()
}

///|
fn log_stage(stage : String, start : @bench.Timestamp) -> Unit {
  let policy = @base.get_instance()
  if !policy.is_mute() && policy.get_level() == @base.LogDebug {
    let microseconds = @bench.monotonic_clock_end(start).to_int64()
    @base.Log::new(@base.LogDebug)
    .write("Customize \{stage}: \{microseconds} us")
    .flush()
  }
}

///|
pub fn Customizer::run(
  _self : Customizer,
  config : CustomizationConfig,
) -> Int32 raise {
  let loading_timer = @bench.monotonic_clock_start()
  let partition = @mld_data.MultiLevelPartitionImpl::new()
  @mld_data.read_partition(config.get_path(".osrm.partition"), partition)
  log_stage("read .osrm.partition", loading_timer)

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
  let storage_timer = @bench.monotonic_clock_start()
  @mld_data.read_cells(config.get_path(".osrm.cells"), storage)
  log_stage("read .osrm.cells", storage_timer)
  let loading_time = elapsed_seconds(loading_timer)
  let metadata_timer = @bench.monotonic_clock_start()
  let node_data = @model.read_node_data(config.get_path(".osrm.ebg_nodes"))
  let properties = @model.read_profile_properties_file(
    config.get_path(".osrm.properties"),
  )
  log_stage("read .osrm.ebg_nodes and .osrm.properties", metadata_timer)
  @base.Log::new(@base.LogInfo)
  .write("Loading partition data took \{loading_time} seconds")
  .flush()

  let customize_timer = @bench.monotonic_clock_start()
  let filters = @model.exclude_flags_to_node_filter(
    node_count.reinterpret_as_uint(),
    node_data,
    properties,
  )
  log_stage("prepare node filters", customize_timer)
  let cells_timer = @bench.monotonic_clock_start()
  let metrics = customize_filtered_metrics(
    graph,
    storage,
    CellCustomizer::new(partition),
    filters,
    config.requested_num_threads,
  )
  log_stage("customize cells", cells_timer)
  let customize_time = elapsed_seconds(customize_timer)
  @base.Log::new(@base.LogInfo)
  .write("Cells customization took \{customize_time} seconds")
  .flush()

  let statistics_timer = @bench.monotonic_clock_start()
  @mld_data.print_cell_statistics(partition, storage)
  for metric in metrics {
    print_unreachable_statistics(partition, storage, metric)
  }
  log_stage("cell statistics", statistics_timer)

  let metrics_write_timer = @bench.monotonic_clock_start()
  let metric_exclude_classes = Map([(properties.get_weight_name(), metrics)])
  @mld_data.write_cell_metrics(
    config.get_output_path(".osrm.cell_metrics"),
    metric_exclude_classes,
  )
  let metrics_write_time = elapsed_seconds(metrics_write_timer)
  log_stage("write .osrm.cell_metrics", metrics_write_timer)
  @base.Log::new(@base.LogInfo)
  .write("MLD customization writing took \{metrics_write_time} seconds")
  .flush()

  let graph_write_timer = @bench.monotonic_clock_start()
  write_customization_graph(
    config.get_output_path(".osrm.mldgr"),
    graph,
    node_weights[:],
    node_durations[:],
    node_distances[:],
    checksum,
  )
  let graph_write_time = elapsed_seconds(graph_write_timer)
  log_stage("write .osrm.mldgr", graph_write_timer)
  @base.Log::new(@base.LogInfo)
  .write("Graph writing took \{graph_write_time} seconds")
  .flush()
  0
}
