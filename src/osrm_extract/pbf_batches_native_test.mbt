// MoonRoute infrastructure, no OSRM source.

///|
fn @buffer.Buffer::write_grid_frame(
  self : Self,
  kind : Bytes,
  fields : Bytes,
) -> Unit {
  let blob = @buffer.Buffer()
  blob.write_single_blob_message(1, fields[:])
  let header = @buffer.Buffer()
  header.write_single_blob_message(1, kind[:])
  header.write_byte(24)
  header.write_single_blob_varint(blob.length().to_uint64())
  self.write_uint_be(header.length().reinterpret_as_uint())
  self.write_bytesview(header.to_bytes()[:])
  self.write_bytesview(blob.to_bytes()[:])
}

///|
fn @buffer.Buffer::write_grid_group(
  self : Self,
  table : Bytes,
  group : @buffer.Buffer,
) -> Unit {
  let block = @buffer.Buffer()
  block.write_single_blob_message(1, table[:])
  block.write_single_blob_message(2, group.to_bytes()[:])
  self.write_grid_frame(b"OSMData", block.to_bytes())
}

///|
fn @buffer.Buffer::write_grid_value(
  self : Self,
  field : Int32,
  v : Int32,
) -> Unit {
  self.write_single_blob_varint((field * 8).to_uint64())
  self.write_single_blob_varint(v.to_uint64())
}

///|
fn pbf_grid_fixture(scale : Int32) -> Bytes {
  let file = @buffer.Buffer()
  file.write_grid_frame(b"OSMHeader", b"\x22\x0eOsmSchema-V0.6")
  let table = @buffer.Buffer()
  for
    value in [
      b"", b"highway", b"primary", b"name", b"Grid Road", b"Grid Avenue", b"traffic_signals",
    ] {
    table.write_single_blob_message(1, value[:])
  }
  let strings = table.to_bytes()
  let width = 128
  let rows = 128 * scale
  let nodes_per_block = width * rows / 32
  for block in 0..<32 {
    let group = @buffer.Buffer()
    for index in (block * nodes_per_block)..<((block + 1) * nodes_per_block) {
      let node = @buffer.Buffer()
      node.write_grid_value(1, 2 * (index + 1))
      node.write_grid_value(8, 2 * (100000000 + index / width * 2000))
      node.write_grid_value(9, 2 * (10000000 + index % width * 2000))
      if index % 507 == 0 {
        node.write_single_blob_message(2, b"\x01"[:])
        node.write_single_blob_message(3, b"\x06"[:])
      }
      group.write_single_blob_message(1, node.to_bytes()[:])
    }
    file.write_grid_group(strings, group)
  }
  file.write_grid_group(strings, @buffer.Buffer())
  let ways_per_block = 256 * scale
  let horizontal_count = rows * (width - 1)
  for block in 0..<96 {
    let group = @buffer.Buffer()
    for index in (block * ways_per_block)..<((block + 1) * ways_per_block) {
      let way = @buffer.Buffer()
      way.write_grid_value(1, index + 1)
      way.write_single_blob_message(2, b"\x01\x03"[:])
      way.write_single_blob_message(
        3,
        if block % 2 == 0 {
          b"\x02\x04"[:]
        } else {
          b"\x02\x05"[:]
        },
      )
      let refs = @buffer.Buffer()
      if index < horizontal_count {
        let first = if index == 0 {
          2
        } else {
          index / (width - 1) * width + index % (width - 1) + 1
        }
        refs.write_single_blob_varint((2 * first).to_uint64())
        refs.write_single_blob_varint(2UL)
      } else {
        let first = index - horizontal_count + 1
        refs.write_single_blob_varint((2 * first).to_uint64())
        refs.write_single_blob_varint((2 * width).to_uint64())
      }
      way.write_single_blob_message(8, refs.to_bytes()[:])
      group.write_single_blob_message(3, way.to_bytes()[:])
    }
    file.write_grid_group(strings, group)
  }
  file.to_bytes()
}

///|
fn grid_extract_args(
  input : String,
  output : String,
  workers : Int32,
) -> Array[String] {
  [
    input,
    "--profile",
    "profiles/car.lua",
    "--output",
    output + "/map",
    "--threads",
    workers.to_string(),
    "--driving-side-index",
    "off",
    "--verbosity",
    "DEBUG",
  ]
}

///|
async fn check_multi_batch_car_extraction(
  extract : String,
  dir : String,
) -> Unit {
  let input = dir + "/grid.osm.pbf"
  @fs.write_binary(input, pbf_grid_fixture(1)[:])
  let oracle = dir + "/grid-lua"
  let parallel = dir + "/grid-native"
  for (output, native, workers) in [(oracle, "0", 1), (parallel, "1", 4)] {
    @fs.mkdir(output)
    let result = @process.run(
      extract,
      grid_extract_args(input, output, workers)[:],
      extra_env={
        "MOONROUTE_NATIVE_CAR_PROFILE": native,
        "MOONROUTE_PBF_TIMING": "1",
      },
      stdout=Collect,
      stderr=Collect,
    )
    let log = result.stdout_text()
    assert_eq(result.exit_code, 0, msg=log + result.stderr_text())
    assert_eq(log.contains("Using native standard car profile"), native == "1")
    assert_eq(log.contains("PBF fused profile stats blobs="), native == "1")
    if native == "1" {
      assert_fused_stats_consistent(log)
      assert_eq(log_count_after(log, "blobs="), 129)
      assert_eq(log_count_after(log, "batches="), 5)
      assert_eq(log_count_after(log, "worker_results="), 127)
      assert_eq(log_count_after(log, "serial_blocks="), 1)
      assert_eq(log_count_after(log, "empty_blocks="), 1)
      assert_eq(log_count_after(log, "parent_fallbacks="), 0)
      assert_eq(log_count_after(log, "node_wrappers_skipped="), 16384)
      assert_eq(log_count_after(log, "query_nodes_submitted="), 16384)
    }
  }
  assert_eq(@fs.readdir(oracle).length(), 21)
  assert_car_archives(parallel, oracle)
}

///|
async fn grid_benchmark_cpus() -> String {
  let affinity = @process.run(
    "taskset",
    ["-pc", @sys.shm_process_id().to_string()],
    extra_env={ "LC_ALL": "C" },
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(affinity.exit_code, 0, msg=affinity.stderr_text())
  guard affinity.stdout_text().split(": ").collect() is [_, cpus] else {
    fail("could not read the benchmark CPU affinity")
  }
  cpus.trim().to_owned()
}

///|
async test "standard car on serial and PBF block worker release measurements" {
  guard @sys.fileio_platform() == @sys.Linux else { return }
  let available : Array[String] = []
  for span in grid_benchmark_cpus().split(",") {
    let endpoints = span.split("-").collect()
    let first = log_count_after("cpu=" + endpoints[0].to_owned(), "cpu=")
    let last = log_count_after(
      "cpu=" + endpoints[endpoints.length() - 1].to_owned(),
      "cpu=",
    )
    assert_true(first >= 0 && first <= last)
    for cpu in first..<=last {
      available.push(cpu.to_string())
      if available.length() == 12 {
        break
      }
    }
    if available.length() == 12 {
      break
    }
  }
  guard available.length() == 12 else { return }
  let cpus = available.join(",")
  let dir = @sys.fs_absolute(
    "src/osrm_extract/testdata/.block-bench-\{@sys.shm_process_id()}",
  )
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = @sys.fs_absolute("src/osrm_extract/testdata/monaco.osm.pbf")
  let test_build_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let build_dir = test_build_dir + "/block-bench-\{@sys.shm_process_id()}"
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let moon = @env.get_env_var("MOON_HOME")
    .map(home => home + "/bin/moon")
    .unwrap_or("moon")
  let args = [
    "-c", cpus, moon, "test", "--target", "native", "--release", "-j", "1", "--target-dir",
    build_dir, "src/osrm_extract/car_profile_native_wbtest.mbt", "--index", "5",
  ]
  let arms = ["serial", "single", "multi", "legacy"]
  let oracle = dir + "/0-serial"
  println("PBF block benchmark cpus=\{cpus}")
  for round in 0..<3 {
    for offset in 0..<arms.length() {
      let arm = arms[(offset + round) % arms.length()]
      let output = dir + "/\{round}-\{arm}"
      @fs.mkdir(output)
      let result = @process.run(
        "taskset",
        args[:],
        extra_env={
          "MOONROUTE_BLOCK_BENCH_ARM": arm,
          "MOONROUTE_BLOCK_BENCH_INPUT": input,
          "MOONROUTE_BLOCK_BENCH_OUTPUT": output,
        },
        stdout=Collect,
        stderr=Collect,
      )
      let log = result.stdout_text()
      assert_eq(result.exit_code, 0, msg=log + result.stderr_text())
      assert_true(log.contains("PBF block bench arm=" + arm), msg=log)
      println("PBF block benchmark round=\{round} arm=\{arm}")
      for line in log.split("\n") {
        if line.contains("PBF") ||
          line.contains("Raw input contains") ||
          line.contains("Lua evaluation") ||
          line.contains("Node location updates") ||
          line.contains("Extraction callbacks") {
          println(line)
        }
      }
      if arm == "single" {
        assert_eq(log_count_after(log, "completed_workers="), 1)
      } else if arm != "serial" {
        assert_true(log_count_after(log, "completed_workers=") >= 2)
      }
      if arm != "serial" {
        assert_eq(log_count_after(log, "worker_results="), 2)
        assert_eq(log_count_after(log, "parent_fallbacks="), 0)
      }
      let files = @fs.readdir(output, sort=true)
      assert_eq(files.length(), 21)
      assert_eq(@fs.readdir(oracle, sort=true), files)
      for file in files {
        assert_eq(
          @fs.read_binary(output + "/" + file),
          @fs.read_binary(oracle + "/" + file),
          msg=arm + "/" + file,
        )
      }
    }
  }
}

///|
async test "native car multi-batch phase measurements" {
  guard @sys.fileio_platform() == @sys.Linux else { return }
  let cpus = grid_benchmark_cpus()
  let dir = @sys.fs_absolute(
    "src/osrm_extract/testdata/.grid-bench-\{@sys.shm_process_id()}",
  )
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let test_build_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let build_dir = test_build_dir + "/grid-extract-\{@sys.shm_process_id()}"
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let extract = build_extract(build_dir, release=true)
  let input = dir + "/grid.osm.pbf"
  @fs.write_binary(input, pbf_grid_fixture(1)[:])
  println("Grid benchmark cpus=\{cpus} scale=1")
  let mut expected : String? = None
  for round in 1..<=3 {
    let runs = []
    if round == 1 {
      runs.push(("reader", 1, "0", "wrapped"))
    }
    runs.append(
      if round % 2 == 1 {
        [("baseline", 8, "1", "wrapped"), ("candidate", 8, "1", "direct")]
      } else {
        [("candidate", 8, "1", "direct"), ("baseline", 8, "1", "wrapped")]
      },
    )
    for (arm, workers, diagnostic, replay) in runs {
      let output = dir + "/\{round}-\{arm}-\{diagnostic}-\{replay}"
      @fs.mkdir(output)
      let args = [
        "-f", "wall_s=%e user_s=%U sys_s=%S rss_kib=%M", "taskset", "-c", cpus, extract,
      ]
      args.append(grid_extract_args(input, output, workers))
      let result = @process.run(
        "time",
        args[:],
        extra_env={
          "MOONROUTE_NATIVE_CAR_PROFILE": "1",
          "MOONROUTE_PBF_TIMING": diagnostic,
          "MOONROUTE_PBF_WRAPPED_NODES": if replay == "wrapped" {
            "1"
          } else {
            "0"
          },
          "OSRM_EXTRACT_STAGE_TIMING": diagnostic,
        },
        stdout=Collect,
        stderr=Collect,
      )
      let log = result.stdout_text()
      assert_eq(result.exit_code, 0, msg=log + result.stderr_text())
      println(
        "Grid benchmark round=\{round} arm=\{arm} replay=\{replay} diagnostic=\{diagnostic} workers=\{workers}",
      )
      println(result.stderr_text())
      for line in log.split("\n") {
        if line.contains("PBF") || line.contains("Stage timing:") {
          println(line)
        }
      }
      assert_eq(log.contains("PBF fused profile stats blobs="), workers > 1)
      assert_eq(log.contains("PBF parent timing"), diagnostic == "1")
      assert_eq(
        result.stderr_text().contains("PBF batch timing"),
        diagnostic == "1",
      )
      assert_eq(
        result.stderr_text().contains("PBF worker timing"),
        diagnostic == "1",
      )
      if workers > 1 {
        assert_fused_stats_consistent(log)
        assert_eq(log_count_after(log, "worker_results="), 127)
        assert_eq(log_count_after(log, "batches="), 5)
      }
      if diagnostic == "1" {
        assert_eq(
          log_count_after(log, "node_wrappers_skipped="),
          if replay == "direct" {
            16384
          } else {
            0
          },
        )
        assert_eq(log_count_after(log, "query_nodes_submitted="), 16384)
        assert_true(log_count_after(log, "way_wrappers=") > 0)
        assert_true(log_count_after(log, "way_refs=") > 0)
        assert_true(log.contains("way_tail_copy_us="))
        assert_true(log.contains("way_wrapper_us="))
        assert_true(log.contains("way_ref_rebuild_us="))
        assert_true(log.contains("way_rebuild_us="))
      }
      let files = @fs.readdir(output, sort=true)
      assert_eq(files.length(), 21)
      let hashes = @process.run(
        "sha256sum",
        files.map(file => output + "/" + file)[:],
        stdout=Collect,
        stderr=Collect,
      )
      assert_eq(hashes.exit_code, 0, msg=hashes.stderr_text())
      let manifest = StringBuilder()
      let mut index = 0
      for line in hashes.stdout_text().split("\n") {
        if !line.is_empty() {
          manifest.write_string(
            line[:64].to_owned() + "  " + files[index] + "\n",
          )
          index += 1
        }
      }
      assert_eq(index, files.length())
      match expected {
        None => {
          expected = Some(manifest.to_string())
          println(manifest.to_string())
        }
        Some(expected) => assert_eq(manifest.to_string(), expected)
      }
    }
  }
}
