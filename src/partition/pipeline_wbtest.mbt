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
