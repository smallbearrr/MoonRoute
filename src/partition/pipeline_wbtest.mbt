// MoonRoute infrastructure, no OSRM source.

///|
fn pipeline_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer reader.close()
  reader.read_bytes(reader.get_size().to_int())
}

///|
fn pipeline_fixture(base : String, side : Int32) -> Unit raise {
  let count = side * side
  let coordinates = Array::makei(count, i => {
    @geo.Coordinate::new(
      @geo.FixedLongitude(i % side * 1000),
      @geo.FixedLatitude(i / side * 1000),
    )
  })
  let cnbg : Array[@model.CompressedNodeBasedGraphEdge] = []
  let ebg : Array[@model.EdgeBasedEdge] = []
  for i in 0..<count {
    for target in [i + 1, i + side] {
      if target < count && (target != i + 1 || i % side != side - 1) {
        cnbg.push({ source: i.to_uint(), target: target.to_uint(), })
        cnbg.push({ source: target.to_uint(), target: i.to_uint(), })
        ebg.push(
          @model.EdgeBasedEdge::with_values(
            i.to_uint(),
            target.to_uint(),
            ebg.length().to_uint(),
            @base.to_alias(17 + i % 13),
            @base.to_alias(23 + i % 7),
            @base.to_alias(31.5F),
            true,
            true,
          ),
        )
      }
    }
  }
  @model.write_compressed_node_based_graph(base + ".osrm.cnbg", cnbg[:])
  let osm_ids = @model.PackedOSMIDs::new()
  for i in 0..<count {
    osm_ids.push_back(@base.to_alias(i.to_uint64()))
  }
  @model.write_nodes(base + ".osrm.nbg_nodes", coordinates[:], osm_ids)
  @model.write_edge_based_graph(
    base + ".osrm.ebg",
    count.to_uint(),
    ebg[:],
    123U,
  )
  let mapping : Array[@model.NBGToEBG] = Array::makei(count, i => {
    u: i.to_uint(),
    v: ((i + 1) % count).to_uint(),
    forward_ebg_node: i.to_uint(),
    backward_ebg_node: @base.SPECIAL_NODEID,
  })
  @model.write_nbg_mapping(base + ".osrm.cnbg_to_ebg", mapping[:])
  let nodes = @model.EdgeBasedNodeDataContainer::new(
    number_of_edge_based_nodes=count,
  )
  for i in 0..<count {
    nodes.set_node_metadata(
      i,
      @base.GeometryID::new(i.to_uint(), i % 2 == 0),
      0U,
      i % 3 == 0,
    )
  }
  @model.write_node_data(base + ".osrm.ebg_nodes", nodes)
  @model.write_edge_based_node_weights_durations_distances(
    base + ".osrm.enw",
    Array::makei(count, i => i * 3 + 1)[:],
    Array::makei(count, i => i * 2 + 3)[:],
    Array::makei(count, _i => 31.5F)[:],
  )
  let overrides : Array[@model.StorageManeuverOverride] = Array::makei(
    count / 8,
    i => {
      node_sequence_offset_begin: (i * 2).to_uint(),
      node_sequence_offset_end: (i * 2 + 2).to_uint(),
      start_node: (count - i - 1).to_uint(),
      instruction_node: i.to_uint(),
      override_type: 1,
      direction: 2,
    },
  )
  @model.write_maneuver_overrides(
    base + ".osrm.maneuver_overrides",
    overrides[:],
    Array::makei(count / 4, i => {
      if i % 7 == 0 {
        @base.SPECIAL_NODEID
      } else {
        i.to_uint()
      }
    })[:],
  )
  let writer = @io.FileWriter::new(
    base + ".osrm.fileIndex",
    @io.HasNoFingerprint,
  )
  defer writer.close()
  for i in 0..<(count * 8) {
    let record = PartitionSegment::{
      value: @model.EdgeBasedNodeSegment::with_values(
        @base.SegmentID::new((i % count).to_uint(), true),
        @base.SegmentID::new(((i + 1) % count).to_uint(), i % 3 != 0),
        (i % count).to_uint(),
        ((i + 1) % count).to_uint(),
        (i % 32768).to_uint16(),
        i % 2 == 0,
      ),
    }
    writer.write_bytes(@platform.Bytewise::to_bytes(record)[:])
  }
}

///|
test "pipeline artifacts are identical for one two and four workers" {
  let benchmark = if @sys.is_regular_file(
      "src/partition/partition-benchmark.flag",
    ) {
    Some("partition-bench")
  } else {
    @sys.fs_getenv("PARTITION_BENCH_PREFIX")
  }
  let prefix = benchmark.unwrap_or("partition-pipeline-test")
  let side = if benchmark is Some(_) { 200 } else { 12 }
  let base = prefix + "-input"
  let extensions = [
    ".osrm.cnbg_to_ebg", ".osrm.fileIndex", ".osrm.ebg_nodes", ".osrm.enw", ".osrm.maneuver_overrides",
    ".osrm.partition", ".osrm.cells", ".osrm.ebg",
  ]
  let workers = if benchmark is Some(_) { [1, 8] } else { [1, 2, 4] }
  defer {
    for ext in extensions + [".osrm.cnbg", ".osrm.nbg_nodes"] {
      @sys.fileio_remove(base + ext) catch {
        _ => ()
      }
    }
    for worker in workers {
      for ext in extensions {
        @sys.fileio_remove(prefix + "-\{worker}" + ext) catch {
          _ => ()
        }
      }
      @sys.fileio_remove(prefix + "-\{worker}.timings") catch {
        _ => ()
      }
    }
    for ext in extensions {
      @sys.fileio_remove(prefix + "-baseline" + ext) catch {
        _ => ()
      }
    }
  }
  pipeline_fixture(base, side)
  if benchmark is Some(_) {
    let baseline = PartitionerConfig::new()
    baseline.base_path = base
    baseline.output_path = prefix + "-baseline"
    baseline.requested_num_threads = 1U
    baseline.small_component_size = 0
    baseline.num_optimizing_cuts = 2
    baseline.max_cell_sizes = [64, 1024, 16384]
    let baseline_times = StringBuilder::new()
    let baseline_exit = run_partition_phases(
      baseline,
      (name, seconds) => {
        baseline_times.write_string("baseline \{name} \{seconds}\n")
      },
      legacy=true,
    )
    assert_eq(baseline_exit, 0)
    println(baseline_times.to_string())
    @sys.flush_stdout()
  }
  for worker in workers {
    let config = PartitionerConfig::new()
    config.base_path = base
    config.output_path = prefix + "-\{worker}"
    config.requested_num_threads = worker.to_uint()
    config.small_component_size = 0
    config.num_optimizing_cuts = 2
    config.max_cell_sizes = [64, 1024, 16384]
    let times = StringBuilder::new()
    let exit_code = run_partition_phases(config, (name, seconds) => {
      times.write_string("\{worker} \{name} \{seconds}\n")
    })
    assert_eq(exit_code, 0)
    if benchmark is Some(_) {
      println(times.to_string())
      @sys.flush_stdout()
      let writer = @io.FileWriter::new(
        prefix + "-\{worker}.timings",
        @io.HasNoFingerprint,
      )
      writer.write_bytes(@utf8.encode(times.to_string())[:])
      writer.close()
    }
    for ext in extensions {
      assert_eq(
        pipeline_bytes(prefix + "-1" + ext),
        pipeline_bytes(config.output_path + ext),
      )
      if benchmark is Some(_) && worker == 1 {
        assert_eq(
          pipeline_bytes(prefix + "-baseline" + ext),
          pipeline_bytes(config.output_path + ext),
        )
      }
    }
  }
}

///|
fn[T] time_partition_annotation(run : () -> T) -> (T, Int64, Int64) {
  let cpu = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
  let timer = @platform.Timer::start()
  let result = run()
  let wall = timer.stop().usec()
  (result, @sys.spmd_cpu_time_microseconds().unwrap_or(0L) - cpu, wall)
}

///|
test "loaded partition annotation matches the full scans and comparison sort" {
  let native_cpu = @sys.spmd_cpu_time_microseconds() is Some(_)
  let side = if native_cpu { 128 } else { 16 }
  let prefix = "partition-annotation-test"
  let input = prefix + "-input"
  let output = prefix + "-output"
  let shared_extensions = [
    ".osrm.cnbg_to_ebg", ".osrm.fileIndex", ".osrm.ebg_nodes", ".osrm.enw", ".osrm.maneuver_overrides",
    ".osrm.ebg",
  ]
  defer {
    for ext in shared_extensions + [".osrm.cnbg", ".osrm.nbg_nodes"] {
      @sys.fileio_remove(input + ext) catch {
        _ => ()
      }
    }
    for ext in shared_extensions + [".osrm.partition", ".osrm.cells"] {
      @sys.fileio_remove(output + ext) catch {
        _ => ()
      }
    }
  }
  pipeline_fixture(input, side)
  let config = PartitionerConfig::new()
  config.base_path = input
  config.output_path = output
  config.requested_num_threads = 1U
  config.small_component_size = 0
  config.num_optimizing_cuts = 2
  config.max_cell_sizes = [64, 256, 1024, 4096]

  let graph = @mld_data.load_edge_based_graph(input + ".osrm.ebg")
  // This fixture maps each edge node to the node with the same original ID.
  let bisections = get_graph_bisection(config, {
    timer: @platform.Timer::start(),
    observe: (_, _) => (),
  })
  let (initial, cell_counts) = bisection_to_partition(
    bisections,
    config.max_cell_sizes[:],
  )
  guard initial_boundary_candidates(graph, initial, loaded=true)
    is Some(candidates) else {
    fail("expected candidates for the loaded graph")
  }
  assert_eq(
    initial_boundary_candidates(graph, initial, loaded=false),
    Some(candidates),
  )
  let nodes = graph.get_number_of_nodes()
  let edges = graph.get_number_of_edges()
  let levels = initial.length()
  let mut candidate_nodes = 0
  let mut candidate_edges = 0
  for node in 0..<nodes {
    let marked_levels = candidates[node] + 1
    candidate_nodes += marked_levels
    candidate_edges += marked_levels * graph.get_out_degree(node.to_uint())
  }
  assert_true(candidate_nodes > 0 && candidate_nodes < nodes * levels)
  assert_true(edges + candidate_edges < edges * levels)

  // With no moves on the grid, the initial candidates give the exact witness
  // scan counts. The focused boundary tests exercise updates after moves.
  let oracle = initial.map(level => level.copy())
  assert_eq(remove_unconnected_boundary_nodes(graph, oracle), 0)
  let expected = reference_permutation(graph, oracle)
  assert_eq(packed_permutation(graph, oracle), Some(expected))
  for round in 0..<3 {
    let old = initial.map(level => level.copy())
    let actual = initial.map(level => level.copy())
    let (old_count, old_cleanup_cpu, old_cleanup_wall) = time_partition_annotation(() => {
        remove_unconnected_boundary_nodes(graph, old)
      },
    )
    let (count, cleanup_cpu, cleanup_wall) = time_partition_annotation(() => {
      remove_unconnected_boundary_nodes_dynamic(graph, actual, loaded=true)
    })
    let (old_permutation, old_sort_cpu, old_sort_wall) = time_partition_annotation(() => {
        make_permutation_by_comparison(graph, old)
      },
    )
    let (permutation, sort_cpu, sort_wall) = time_partition_annotation(() => {
      make_permutation(graph, actual)
    })
    assert_eq(count, old_count)
    assert_eq(actual, oracle)
    assert_eq(old, oracle)
    assert_eq(old_permutation, expected)
    assert_eq(permutation, expected)
    if native_cpu {
      println(
        "annotation cleanup round=\{round} full_nodes=\{nodes * levels} candidate_nodes=\{candidate_nodes} full_edges=\{edges * levels} seed_edges=\{edges} witness_edges=\{candidate_edges} full_cpu_us=\{old_cleanup_cpu} candidate_cpu_us=\{cleanup_cpu} full_wall_us=\{old_cleanup_wall} candidate_wall_us=\{cleanup_wall}",
      )
      println(
        "annotation permutation round=\{round} keys=\{nodes} full_edges=\{edges * levels} packed_edges=\{edges} full_cpu_us=\{old_sort_cpu} packed_cpu_us=\{sort_cpu} full_wall_us=\{old_sort_wall} packed_wall_us=\{sort_wall}",
      )
    }
  }
  if native_cpu {
    @sys.flush_stdout()
  }

  let paths : Array[AnnotationPath] = []
  let partitioner : Partitioner = {
    observe_annotation: Some(path => paths.push(path)),
  }
  assert_eq(partitioner.run(config), 0)
  let mapping : Array[@model.NBGToEBG] = @model.read_nbg_mapping(
    output + ".osrm.cnbg_to_ebg",
  )
  assert_eq(mapping.map(entry => entry.forward_ebg_node), expected)
  renumber_partitions(oracle, expected[:])
  let expected_mlp = @mld_data.MultiLevelPartitionImpl::from_partitions(
    oracle.map(level => level[:])[:],
    cell_counts[:],
  )
  let actual_mlp = @mld_data.MultiLevelPartitionImpl::new()
  @mld_data.read_partition(output + ".osrm.partition", actual_mlp)
  assert_eq(
    actual_mlp.get_number_of_levels(),
    expected_mlp.get_number_of_levels(),
  )
  for level in 1..<=levels {
    let id = level.to_byte()
    assert_eq(
      actual_mlp.get_number_of_cells(id),
      expected_mlp.get_number_of_cells(id),
    )
    for node in 0..<nodes {
      assert_eq(
        actual_mlp.get_cell(id, node.to_uint()),
        expected_mlp.get_cell(id, node.to_uint()),
      )
    }
  }
  assert_eq(paths, [BoundaryCandidates, PackedPermutation])
}
