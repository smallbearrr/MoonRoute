// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/partitioner.hpp, src/partitioner/partitioner.cpp

///|
pub struct Partitioner {}

///|
pub fn Partitioner::new() -> Partitioner {
  Partitioner::{ }
}

///|
pub impl GraphEdgeSource for @model.CompressedNodeBasedGraphEdge with fn source(
  self,
) {
  self.source
}

///|
pub impl BoundaryEdgeData for @model.EdgeData with fn forward(self) {
  self.forward
}

///|
pub impl BoundaryEdgeData for @model.EdgeData with fn backward(self) {
  self.backward
}

///|
pub impl BoundaryGraph for @mld_data.DynamicEdgeBasedGraph with fn get_number_of_nodes(
  self,
) {
  self.get_number_of_nodes()
}

///|
pub impl BoundaryGraph for @mld_data.DynamicEdgeBasedGraph with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.get_adjacent_edge_range(node)
}

///|
pub impl BoundaryGraph for @mld_data.DynamicEdgeBasedGraph with fn get_edge_data(
  self,
  edge,
) {
  self.get_edge_data(edge.to_uint()).base
}

///|
pub impl BoundaryGraph for @mld_data.DynamicEdgeBasedGraph with fn get_target(
  self,
  edge,
) {
  self.get_target(edge.to_uint())
}

///|
struct PartitionSegment {
  value : @model.EdgeBasedNodeSegment
}

///|
pub impl @platform.Bytewise for PartitionSegment with fn byte_width() {
  20
}

///|
pub impl @platform.Bytewise for PartitionSegment with fn to_bytes(record) {
  let value = record.value
  let writer = @io.BufferWriter::new()
  let forward = value.forward_segment_id.id |
    (if value.forward_segment_id.enabled { 1U << 31 } else { 0U })
  let reverse = value.reverse_segment_id.id |
    (if value.reverse_segment_id.enabled { 1U << 31 } else { 0U })
  writer.write_from(forward)
  writer.write_from(reverse)
  writer.write_from(value.u)
  writer.write_from(value.v)
  writer.write_from(value.fwd_segment_position)
  let startpoint : Byte = if value.is_startpoint { 1 } else { 0 }
  writer.write_from(startpoint)
  let padding_byte : Byte = 0
  writer.write_from(padding_byte)
  writer.get_buffer()
}

///|
pub impl @platform.Bytewise for PartitionSegment with fn from_bytes(bytes) {
  if bytes.length() != 20 {
    raise @base.exception("invalid edge-based node segment width")
  }
  let reader = @io.BufferReader::new(bytes.to_owned())
  let forward : UInt32 = reader.read_into()
  let reverse : UInt32 = reader.read_into()
  let u : UInt32 = reader.read_into()
  let v : UInt32 = reader.read_into()
  let position : UInt16 = reader.read_into()
  let startpoint : Byte = reader.read_into()
  let _padding : Byte = reader.read_into()
  {
    value: @model.EdgeBasedNodeSegment::with_values(
      @base.SegmentID::new(forward & 0x7fffffffU, forward >> 31 != 0U),
      @base.SegmentID::new(reverse & 0x7fffffffU, reverse >> 31 != 0U),
      u,
      v,
      position & 0x7fffU.to_uint16(),
      startpoint != 0,
    ),
  }
}

///|
fn get_graph_bisection(
  config : PartitionerConfig,
) -> ArrayView[@base.BisectionID] raise {
  let edges : Array[@model.CompressedNodeBasedGraphEdge] = @model.read_compressed_node_based_graph(
    input_path(config, ".osrm.cnbg"),
  )
  group_edges_by_source(edges)
  let coordinates = @model.read_node_coordinates(
    input_path(config, ".osrm.nbg_nodes"),
  )
  let input_edges = edges.map(edge => {
    GraphConstructionWrapper::new(
      edge.source,
      BisectionEdge::new(target=edge.target),
    )
  })
  let graph = make_bisection_graph(coordinates, input_edges)
  let recursive_bisection = RecursiveBisection::new(
    graph,
    config.max_cell_sizes[0],
    config.balance,
    config.boundary_factor,
    config.num_optimizing_cuts,
    config.small_component_size,
  )
  recursive_bisection.bisection_ids()
}

///|
fn input_path(config : PartitionerConfig, ext : String) -> String raise {
  let configured = is_configured(ext, [
    ".osrm.fileIndex", ".osrm.ebg_nodes", ".osrm.enw", ".osrm.hsgr", ".osrm.cnbg",
    ".osrm.ebg", ".osrm.cnbg_to_ebg", ".osrm.nbg_nodes", ".osrm.partition", ".osrm.cells",
    ".osrm.maneuver_overrides",
  ])
  if !configured {
    raise @base.exception(
      "Tried to access file which is not configured: " + ext,
    )
  }
  config.base_path + ext
}

///|
fn copy_file(source : String, destination : String) -> Unit raise {
  let reader = @io.FileReader::new(source, @io.HasNoFingerprint)
  errdefer (reader.close() catch { _ => () })
  let writer = @io.FileWriter::new(destination, @io.HasNoFingerprint)
  errdefer (writer.close() catch { _ => () })
  let size = reader.get_size()
  let mut remaining = size
  while remaining > 0L {
    let count = remaining.min(1048576L).to_int()
    writer.write_bytes(reader.read_bytes(count)[:])
    remaining -= count.to_int64()
  }
  reader.close()
  writer.close()
}

///|
pub fn Partitioner::run(
  _self : Partitioner,
  config : PartitionerConfig,
) -> Int32 raise {
  let node_based_partition_ids = get_graph_bisection(config)
  let mapping : Array[@model.NBGToEBG] = @model.read_nbg_mapping(
    input_path(config, ".osrm.cnbg_to_ebg"),
  )
  let edge_based_graph = @mld_data.load_edge_based_graph(
    input_path(config, ".osrm.ebg"),
  )

  let edge_based_partition_ids = Array::make(
    edge_based_graph.get_number_of_nodes(),
    @base.SPECIAL_NODEID,
  )
  for entry in mapping {
    edge_based_partition_ids[entry.forward_ebg_node.to_int()] = node_based_partition_ids[entry.u.to_int()]
    if entry.backward_ebg_node != @base.SPECIAL_NODEID {
      edge_based_partition_ids[entry.backward_ebg_node.to_int()] = node_based_partition_ids[entry.v.to_int()]
    }
  }

  let (partitions, level_to_num_cells) = bisection_to_partition(
    edge_based_partition_ids[:],
    config.max_cell_sizes[:],
  )
  let num_unconnected = remove_unconnected_boundary_nodes(
    edge_based_graph, partitions,
  )
  @base.Log::new(@base.LogInfo)
  .write("Fixed {num_unconnected} unconnected nodes")
  .flush()

  @base.Log::new(@base.LogInfo).write("Edge-based-graph annotation:").flush()
  for level, number_of_cells in level_to_num_cells {
    let bit_size = @math.ceil(@math.log2(number_of_cells.to_double() + 1.0))
    @base.Log::new(@base.LogInfo)
    .write("  level {level + 1} #cells {number_of_cells} bit size {bit_size}")
    .flush()
  }

  let permutation = make_permutation(edge_based_graph, partitions)
  renumber_dynamic_edge_based_graph(edge_based_graph, permutation[:])
  renumber_partitions(partitions, permutation[:])
  renumber_nbg_to_ebg_mapping(mapping, permutation[:])
  @model.write_nbg_mapping(
    config.get_output_path(".osrm.cnbg_to_ebg"),
    mapping[:],
  )

  let file_index = config.get_output_path(".osrm.fileIndex")
  if config.output_path != "" {
    copy_file(input_path(config, ".osrm.fileIndex"), file_index)
  }
  let segments : @platform.MappedFile[PartitionSegment] = @platform.mmap_file_readwrite(
    file_index,
  )
  let segment_values = segments.view().data().map(record => record.value)
  let segment_view = @base.VectorView::new(segment_values)
  renumber_edge_based_node_segments(segment_view, permutation[:])
  for index in 0..<segment_values.length() {
    segments.view()[index] = { value: segment_values[index], }
  }
  segments.close()

  let node_data = @model.read_node_data(input_path(config, ".osrm.ebg_nodes"))
  renumber_edge_based_node_data_container(node_data, permutation[:])
  @model.write_node_data(config.get_output_path(".osrm.ebg_nodes"), node_data)

  let (weights, durations) = @model.read_edge_based_node_weights_durations(
    input_path(config, ".osrm.enw"),
  )
  let distances = @model.read_edge_based_node_distances(
    input_path(config, ".osrm.enw"),
  )
  let indices = permutation.map(node => node.to_int())
  let raw_weights = weights.map(value => value.value())
  let raw_durations = durations.map(value => value.value())
  let raw_distances = distances.map(value => value.value())
  @base.inplace_permutation(raw_weights, indices[:])
  @base.inplace_permutation(raw_durations, indices[:])
  @base.inplace_permutation(raw_distances, indices[:])
  @model.write_edge_based_node_weights_durations_distances(
    config.get_output_path(".osrm.enw"),
    raw_weights[:],
    raw_durations[:],
    raw_distances[:],
  )

  let (maneuver_overrides, node_sequences) = @model.read_maneuver_overrides(
    input_path(config, ".osrm.maneuver_overrides"),
  )
  renumber_maneuver_overrides(maneuver_overrides, permutation[:])
  renumber_node_ids(node_sequences, permutation[:])
  maneuver_overrides.sort_by((left, right) => {
    left.start_node.compare(right.start_node)
  })
  @model.write_maneuver_overrides(
    config.get_output_path(".osrm.maneuver_overrides"),
    maneuver_overrides[:],
    node_sequences[:],
  )

  let hsgr_path = config.get_output_path(".osrm.hsgr")
  if @sys.is_regular_file(hsgr_path) {
    @base.Log::new(@base.LogWarning)
    .write(
      "Found existing .osrm.hsgr file, removing. You need to re-run osrm-contract after osrm-partition.",
    )
    .flush()
    @sys.fileio_remove(hsgr_path)
  }

  let mlp = @mld_data.MultiLevelPartitionImpl::from_partitions(
    partitions.map(partition => partition[:])[:],
    level_to_num_cells[:],
  )
  let storage = @mld_data.CellStorageImpl::from_partition(mlp, edge_based_graph)
  @mld_data.write_partition(config.get_output_path(".osrm.partition"), mlp)
  @mld_data.write_cells(config.get_output_path(".osrm.cells"), storage)
  @model.write_edge_based_graph(
    config.get_output_path(".osrm.ebg"),
    edge_based_graph.get_number_of_nodes().to_uint(),
    @mld_data.graph_to_edges(edge_based_graph)[:],
    edge_based_graph.connectivity_checksum,
  )
  @mld_data.print_cell_statistics(mlp, storage)
  0
}
