// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/partitioner.hpp, src/partitioner/partitioner.cpp

///|
#derive(Eq, @debug.Debug)
priv enum AnnotationPath {
  BoundaryCandidates
  BoundaryFullScan
  PackedPermutation
  ComparisonPermutation
}

///|
pub struct Partitioner {
  priv observe_annotation : ((AnnotationPath) -> Unit)?
}

///|
pub fn Partitioner::new() -> Partitioner {
  { observe_annotation: None, }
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
  let forward = value.forward_segment_id.id |
    (if value.forward_segment_id.enabled { 1U << 31 } else { 0U })
  let reverse = value.reverse_segment_id.id |
    (if value.reverse_segment_id.enabled { 1U << 31 } else { 0U })
  // The leaf stores the startpoint flag in bit 15 of the position word.
  let position = value.fwd_segment_position.to_uint() |
    (if value.is_startpoint { 0x8000U } else { 0U })
  let bytes : Array[Byte] = Array::make(20, 0)
  write_u32_bytes(bytes, 0, forward)
  write_u32_bytes(bytes, 4, reverse)
  write_u32_bytes(bytes, 8, value.u)
  write_u32_bytes(bytes, 12, value.v)
  write_u32_bytes(bytes, 16, position)
  Bytes::from_array(bytes)
}

///|
pub impl @platform.Bytewise for PartitionSegment with fn from_bytes(bytes) {
  if bytes.length() != 20 {
    raise @base.exception("invalid edge-based node segment width")
  }
  let forward = read_u32_bytes(bytes, 0)
  let reverse = read_u32_bytes(bytes, 4)
  let u = read_u32_bytes(bytes, 8)
  let v = read_u32_bytes(bytes, 12)
  let position = read_u32_bytes(bytes, 16)
  {
    value: @model.EdgeBasedNodeSegment::with_values(
      @base.SegmentID::new(forward & 0x7fffffffU, forward >> 31 != 0U),
      @base.SegmentID::new(reverse & 0x7fffffffU, reverse >> 31 != 0U),
      u,
      v,
      (position & 0x7fffU).to_uint16(),
      (position & 0x8000U) != 0U,
    ),
  }
}

///|
fn read_u32_bytes(bytes : BytesView, offset : Int32) -> UInt32 {
  bytes[offset].to_uint() |
  (bytes[offset + 1].to_uint() << 8) |
  (bytes[offset + 2].to_uint() << 16) |
  (bytes[offset + 3].to_uint() << 24)
}

///|
fn read_u32_array(bytes : Array[Byte], offset : Int32) -> UInt32 {
  bytes[offset].to_uint() |
  (bytes[offset + 1].to_uint() << 8) |
  (bytes[offset + 2].to_uint() << 16) |
  (bytes[offset + 3].to_uint() << 24)
}

///|
fn write_u32_bytes(bytes : Array[Byte], offset : Int32, value : UInt32) -> Unit {
  bytes[offset] = (value & 255U).to_byte()
  bytes[offset + 1] = ((value >> 8) & 255U).to_byte()
  bytes[offset + 2] = ((value >> 16) & 255U).to_byte()
  bytes[offset + 3] = ((value >> 24) & 255U).to_byte()
}

///|
fn get_graph_bisection(
  config : PartitionerConfig,
  phases : PartitionPhases,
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
  phases.finish("load_bisection_graph") |> ignore
  let recursive_bisection = RecursiveBisection::new(
    graph,
    config.max_cell_sizes[0],
    config.balance,
    config.boundary_factor,
    config.num_optimizing_cuts,
    config.small_component_size,
    workers=config.requested_num_threads.to_int(),
  )
  let seconds = phases.finish("bisection")
  @base.Log::new(@base.LogInfo)
  .write("Bisection took \{seconds} seconds.")
  .flush()
  recursive_bisection.bisection_ids()
}

///|
struct PartitionPhases {
  mut timer : @platform.Timer
  observe : (String, Double) -> Unit
}

///|
fn renumber_partition_segments(
  segments : @base.VectorView[PartitionSegment],
  permutation : ArrayView[@base.NodeID],
) -> Unit {
  for index in 0..<segments.size() {
    segments[index] = renumber_partition_segment(segments[index], permutation)
  }
}

///|
fn renumber_partition_segment(
  segment : PartitionSegment,
  permutation : ArrayView[@base.NodeID],
) -> PartitionSegment {
  let value = segment.value
  let forward_segment_id = {
    ..value.forward_segment_id,
    id: permutation[value.forward_segment_id.id.reinterpret_as_int()],
  }
  let reverse_segment_id = if value.reverse_segment_id.enabled {
    {
      ..value.reverse_segment_id,
      id: permutation[value.reverse_segment_id.id.reinterpret_as_int()],
    }
  } else {
    value.reverse_segment_id
  }
  { value: { ..value, forward_segment_id, reverse_segment_id, }, }
}

///|
fn PartitionPhases::finish(self : PartitionPhases, name : String) -> Double {
  let seconds = self.timer.stop().sec()
  (self.observe)(name, seconds)
  self.timer = @platform.Timer::start()
  seconds
}

///|
fn PartitionPhases::record(
  self : PartitionPhases,
  name : String,
  seconds : Double,
) -> Unit {
  (self.observe)(name, seconds)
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
fn read_enw_arrays(
  path : String,
) -> (
  Array[@base.EdgeWeight],
  Array[@base.EdgeDuration],
  Array[@base.EdgeDistance],
) raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let weights : Array[Int32] = []
  let durations : Array[Int32] = []
  let distances : Array[Float] = []
  try {
    @io.read_tar_array(reader, "/extractor/edge_based_node_weights", weights)
    @io.read_tar_array(
      reader, "/extractor/edge_based_node_durations", durations,
    )
    @io.read_tar_array(
      reader, "/extractor/edge_based_node_distances", distances,
    )
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  (
    weights.map(value => @base.to_alias(value)),
    durations.map(value => @base.to_alias(value)),
    distances.map(value => @base.to_alias(value)),
  )
}

///|
fn process_file_index(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
  workers : Int32,
) -> Unit raise {
  let file_index = config.get_output_path(".osrm.fileIndex")
  if config.output_path != "" {
    copy_file(input_path(config, ".osrm.fileIndex"), file_index)
  }
  let reader = @io.FileReader::new(file_index, @io.HasNoFingerprint)
  let file_size = reader.get_size()
  reader.close()
  let records = (file_size / 20L).to_int()
  if workers <= 1 || records < 1024 {
    let segments : @platform.MappedFile[PartitionSegment] = @platform.mmap_file_readwrite(
      file_index,
    )
    renumber_partition_segments(segments.view(), permutation)
    segments.close()
    return
  }
  let tasks = workers.min(records)
  let output = @sys.ForkJoinBuffer::new(tasks, 1)
  defer output.close()
  @sys.fork_join(tasks, output, workers~, (start, end, _shared) => {
    for task in start..<end {
      let begin_record = records * task / tasks
      let end_record = records * (task + 1) / tasks
      let byte_offset = begin_record * 20
      let byte_count = (end_record - begin_record) * 20
      let input = @sys.fileio_open(
        file_index, false, false, false, false, false,
      )
      errdefer (@sys.fileio_close(input) catch { _ => () })
      @sys.fileio_seek(input, byte_offset.to_int64()) |> ignore
      let bytes = Bytes::make(byte_count, 0)
      let mut received = @sys.fileio_read(input, bytes, byte_count.to_int64()).to_int()
      let data = bytes.to_array()
      while received < byte_count {
        let remaining = Bytes::make(byte_count - received, 0)
        let count = @sys.fileio_read(
          input,
          remaining,
          (byte_count - received).to_int64(),
        ).to_int()
        if count <= 0 {
          raise @base.exception("unexpected end of file")
        }
        for index in 0..<count {
          data[received + index] = remaining[index]
        }
        received += count
      }
      @sys.fileio_close(input)
      for local_record in 0..<(end_record - begin_record) {
        let offset = local_record * 20
        let forward = read_u32_array(data, offset)
        let reverse = read_u32_array(data, offset + 4)
        write_u32_bytes(
          data,
          offset,
          permutation[(forward & 0x7fffffffU).reinterpret_as_int()] |
          (forward & 0x80000000U),
        )
        if (reverse & 0x80000000U) != 0U {
          write_u32_bytes(
            data,
            offset + 4,
            permutation[(reverse & 0x7fffffffU).reinterpret_as_int()] |
            (reverse & 0x80000000U),
          )
        }
      }
      let writer = @sys.fileio_open(
        file_index, true, false, false, false, false,
      )
      errdefer (@sys.fileio_close(writer) catch { _ => () })
      @sys.fileio_seek(writer, byte_offset.to_int64()) |> ignore
      let encoded = Bytes::from_array(data[:])
      let mut written = 0
      while written < byte_count {
        let rest = encoded[written:].to_owned()
        let count = @sys.fileio_write(writer, rest, rest.length().to_int64()).to_int()
        if count <= 0 {
          raise @base.exception("file write failed")
        }
        written += count
      }
      @sys.fileio_close(writer)
    }
  })
}

///|
fn process_file_index_legacy(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise {
  let file_index = config.get_output_path(".osrm.fileIndex")
  if config.output_path != "" {
    copy_file(input_path(config, ".osrm.fileIndex"), file_index)
  }
  let segments : @platform.MappedFile[PartitionSegment] = @platform.mmap_file_readwrite(
    file_index,
  )
  let segment_values = segments.view().data().map(record => record.value)
  let segment_view = @base.VectorView::new(segment_values)
  renumber_edge_based_node_segments(segment_view, permutation)
  for index in 0..<segment_values.length() {
    segments.view()[index] = { value: segment_values[index], }
  }
  segments.close()
}

///|
fn process_node_data(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise {
  let node_data = @model.read_node_data(input_path(config, ".osrm.ebg_nodes"))
  renumber_edge_based_node_data_container(node_data, permutation)
  @model.write_node_data(config.get_output_path(".osrm.ebg_nodes"), node_data)
}

///|
fn process_weights(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise {
  let (weights, durations, distances) = read_enw_arrays(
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
}

///|
fn process_weights_legacy(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise {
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
}

///|
fn process_maneuvers(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Unit raise {
  let (maneuver_overrides, node_sequences) = @model.read_maneuver_overrides(
    input_path(config, ".osrm.maneuver_overrides"),
  )
  renumber_maneuver_overrides(maneuver_overrides, permutation)
  renumber_node_ids(node_sequences, permutation)
  maneuver_overrides.sort_by((left, right) => {
    left.start_node.compare(right.start_node)
  })
  @model.write_maneuver_overrides(
    config.get_output_path(".osrm.maneuver_overrides"),
    maneuver_overrides[:],
    node_sequences[:],
  )
}

///|
fn process_file_stages(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Array[Double] raise {
  let output = @sys.ForkJoinBuffer::new(4, 8)
  defer output.close()
  let workers = config.requested_num_threads.to_int().max(1)
  @sys.fork_join(4, output, workers~, (start, end, shared) => {
    for task in start..<end {
      let timer = @platform.Timer::start()
      match task {
        0 => process_file_index(config, permutation, workers)
        1 => process_node_data(config, permutation)
        2 => process_weights(config, permutation)
        _ => process_maneuvers(config, permutation)
      }
      shared.set_double(task, timer.stop().sec())
    }
  })
  Array::makei(4, index => output.get_double(index))
}

///|
fn process_file_stages_legacy(
  config : PartitionerConfig,
  permutation : ArrayView[@base.NodeID],
) -> Array[Double] raise {
  let times : Array[Double] = []
  let timer = @platform.Timer::start()
  process_file_index_legacy(config, permutation)
  times.push(timer.stop().sec())
  let timer = @platform.Timer::start()
  process_node_data(config, permutation)
  times.push(timer.stop().sec())
  let timer = @platform.Timer::start()
  process_weights_legacy(config, permutation)
  times.push(timer.stop().sec())
  let timer = @platform.Timer::start()
  process_maneuvers(config, permutation)
  times.push(timer.stop().sec())
  times
}

///|
pub fn Partitioner::run(
  self : Partitioner,
  config : PartitionerConfig,
) -> Int32 raise {
  run_partition_phases(
    config,
    (name, seconds) => {
      @base.Log::new(@base.LogDebug)
      .write("Partition stage \{name} took \{seconds} seconds.")
      .flush()
    },
    observe_annotation=self.observe_annotation,
  )
}

///|
fn run_partition_phases(
  config : PartitionerConfig,
  observe : (String, Double) -> Unit,
  legacy~ : Bool = false,
  observe_annotation~ : ((AnnotationPath) -> Unit)? = None,
) -> Int32 raise {
  let phases = PartitionPhases::{ timer: @platform.Timer::start(), observe, }
  let node_based_partition_ids = get_graph_bisection(config, phases)
  let mapping : Array[@model.NBGToEBG] = @model.read_nbg_mapping(
    input_path(config, ".osrm.cnbg_to_ebg"),
  )
  let edge_based_graph = @mld_data.load_edge_based_graph(
    input_path(config, ".osrm.ebg"),
  )
  phases.finish("load_edge_graph") |> ignore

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
  // The loader emits both endpoint orders of each retained input edge and
  // merges each order independently. Thus outgoing neighbors cover incoming
  // neighbors as well, regardless of the forward and backward flags.
  let num_unconnected = remove_unconnected_boundary_nodes_dynamic(
    edge_based_graph,
    partitions,
    loaded=true,
    observe_annotation~,
  )
  @base.Log::new(@base.LogInfo)
  .write("Fixed \{num_unconnected} unconnected nodes")
  .flush()

  @base.Log::new(@base.LogInfo).write("Edge-based-graph annotation:").flush()
  for level, number_of_cells in level_to_num_cells {
    let bit_size = @math.ceil(@math.log2(number_of_cells.to_double() + 1.0))
    @base.Log::new(@base.LogInfo)
    .write(
      "  level \{level + 1} #cells \{number_of_cells} bit size \{bit_size}",
    )
    .flush()
  }

  let permutation = make_permutation_with_observer(
    edge_based_graph, partitions, observe_annotation,
  )
  phases.finish("annotate_permutation") |> ignore
  renumber_dynamic_edge_based_graph(edge_based_graph, permutation[:])
  renumber_partitions(partitions, permutation[:])
  phases.finish("renumber_graph") |> ignore
  renumber_nbg_to_ebg_mapping(mapping, permutation[:])
  @model.write_nbg_mapping(
    config.get_output_path(".osrm.cnbg_to_ebg"),
    mapping[:],
  )
  phases.finish("mapping") |> ignore

  let file_stage_times = if legacy {
    process_file_stages_legacy(config, permutation[:])
  } else {
    process_file_stages(config, permutation[:])
  }
  phases.finish(
    if legacy {
      "file_stages_legacy"
    } else {
      "file_stages_dispatch"
    },
  )
  |> ignore
  phases.record("file_index", file_stage_times[0])
  phases.record("node_data", file_stage_times[1])
  phases.record("weights", file_stage_times[2])
  phases.record("maneuvers", file_stage_times[3])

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
  phases.finish("multilevel_partition") |> ignore
  let storage = @mld_data.CellStorageImpl::from_partition(mlp, edge_based_graph)
  phases.finish("cell_storage") |> ignore
  @mld_data.write_partition(config.get_output_path(".osrm.partition"), mlp)
  @mld_data.write_cells(config.get_output_path(".osrm.cells"), storage)
  @model.write_edge_based_graph(
    config.get_output_path(".osrm.ebg"),
    edge_based_graph.get_number_of_nodes().to_uint(),
    @mld_data.graph_to_edges(edge_based_graph)[:],
    edge_based_graph.connectivity_checksum,
  )
  phases.finish("write_graph_cells") |> ignore
  @mld_data.print_cell_statistics(mlp, storage)
  phases.finish("statistics") |> ignore
  0
}
