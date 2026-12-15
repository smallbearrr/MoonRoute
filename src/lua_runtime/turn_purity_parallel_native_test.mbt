// MoonRoute infrastructure, no OSRM source.

///|
async test "Monaco extraction uses child turn results and writes identical files" {
  if @env.get_env_var("MOONROUTE_TEST_EDGE_EXPANSION_OUTPUT") is Some(output) &&
    @env.get_env_var("MOONROUTE_TEST_EDGE_EXPANSION_INPUT") is Some(input) &&
    @env.get_env_var("MOONROUTE_TEST_EDGE_EXPANSION_WORKERS") is Some(workers) {
    let config = @extractor_main.ExtractorConfig::new()
    config.input_path = input
    config.profile_path = "profiles/car.lua"
    config.use_default_output_names(output + "/map")
    config.requested_num_threads = if workers == "1" {
      1U
    } else if workers == "2" {
      2U
    } else {
      4U
    }
    config.dump_nbg_graph = true
    config.parse_conditionals = true
    config.use_metadata = true
    @base.get_instance().set_level(LogDebug)
    let profile = @lua_runtime.Sol2ScriptingEnvironment::new(
      config.profile_path,
      [],
    )
    let extractor = @extractor_main.Extractor::new(config)
    // Keep the PBF path identical so the worker assertion concerns expansion.
    assert_eq(extractor.run(profile), 0)
    return
  }

  let dir = "edge-expansion-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  check_expansion_outputs(dir, "src/osrm_extract/testdata/monaco.osm.pbf")
}

///|
async fn check_expansion_outputs(
  dir : String,
  input : String,
  dense~ : Bool = false,
) -> Unit {
  let mut expected_files = []
  for workers in [1, 2, 4] {
    let output = dir + "/\{workers}"
    @fs.mkdir(output)
    // Run this test alone in a fresh process to capture actual merge diagnostics.
    let result = @process.run(
      @env.args()[0],
      ["turn_purity_parallel_native_test.mbt:0-1"],
      extra_env=Map([
        ("MOONROUTE_TEST_EDGE_EXPANSION_OUTPUT", output),
        ("MOONROUTE_TEST_EDGE_EXPANSION_INPUT", input),
        ("MOONROUTE_TEST_EDGE_EXPANSION_WORKERS", workers.to_string()),
      ]),
      stdout=Collect,
      stderr=Collect,
    )
    let stdout = result.stdout_text()
    assert_eq(result.exit_code, 0, msg=stdout + result.stderr_text())
    let child_merge = "edge expansion chunks from child processes"
    assert_eq(
      stdout.contains(child_merge),
      workers > 1,
      msg="workers=\{workers}\n\{stdout}",
    )
    if dense && workers > 1 {
      guard stdout.split(child_merge).next() is Some(prefix) &&
        prefix.split("Merged ").last() is Some(counts) &&
        counts.trim().to_owned().split(" of ").collect() is [merged, total] else {
        fail("missing child merge counts\n\{stdout}")
      }
      assert_eq(merged, total, msg="workers=\{workers}\n\{stdout}")
      assert_true(merged != "1", msg="workers=\{workers}\n\{stdout}")
    }
    let files = @fs.readdir(output, sort=true)
    if workers == 1 {
      assert_true(files.contains("map.osrm.ebg"))
      assert_true(files.contains("map.osrm.nbg"))
      expected_files = files
    } else {
      assert_eq(files, expected_files)
      for name in files {
        let serial = @fs.read_binary(dir + "/1/" + name)
        let parallel = @fs.read_binary(output + "/" + name)
        assert_true(
          parallel == serial,
          msg="workers=\{workers} changed \{name}",
        )
      }
    }
  }
}

///|
async test "dense intersections fit their shared ranges and write identical files" {
  let dir = "dense-edge-expansion-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let input = dir + "/grid.osm"
  let side = 20
  let xml = StringBuilder()
  xml.write_string("<osm version=\"0.6\">\n")
  for row in 0..<side {
    for col in 0..<side {
      let id = row * side + col + 1
      let lat = 53.0 + row.to_double() / 10000.0
      let lon = 8.0 + col.to_double() / 10000.0
      xml.write_string("<node id=\"\{id}\" lat=\"\{lat}\" lon=\"\{lon}\"/>\n")
    }
  }
  // Horizontal, vertical and diagonal ways give interior nodes six arms.
  let mut way = 1
  for row in 0..<side {
    for col in 0..<side {
      let from = row * side + col + 1
      for (dy, dx) in [(0, 1), (1, 0), (1, 1)] {
        if row + dy < side && col + dx < side {
          let to = from + dy * side + dx
          xml.write_string(
            "<way id=\"\{way}\"><nd ref=\"\{from}\"/><nd ref=\"\{to}\"/><tag k=\"highway\" v=\"residential\"/></way>\n",
          )
          way += 1
        }
      }
    }
  }
  xml.write_string("</osm>\n")
  @fs.write_text(input, xml.to_string())
  check_expansion_outputs(dir, input, dense=true)
  let (_, edges, _) = @model.read_edge_based_graph(dir + "/1/map.osrm.ebg")
  // With the old slots, four 100-node ranges could store at most this many turns.
  assert_true(edges.length() > 4 * (65536 / 48))
}
