// MoonRoute infrastructure, no OSRM source.

///|
async test "PBF extraction writes identical files with one, two and four workers" {
  @sys.fs_setenv("OSRM_EXTRACT_STAGE_TIMING", Some("1"))
  defer @sys.fs_setenv("OSRM_EXTRACT_STAGE_TIMING", None)
  let dir = "src/osrm_extract/testdata/.parallel-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let test_build_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let build_dir = "\{test_build_dir}/extract-parallel-\{@sys.shm_process_id()}"
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let extract = build_extract(build_dir)
  let original_profile = "profiles/car.lua"
  let renamed_profile = dir + "/car-local.lua"
  @fs.write_binary(renamed_profile, @fs.read_binary(original_profile))
  @fs.symlink(target=@fs.realpath("profiles/lib"), dir + "/lib")
  let mut expected_files = []
  let differences : Array[String] = []
  for
    (workers, profile, name) in [
      (1, original_profile, "1"),
      (2, original_profile, "2"),
      (4, original_profile, "4"),
      (8, original_profile, "8"),
      (4, renamed_profile, "renamed"),
    ] {
    let output_dir = dir + "/" + name
    @fs.mkdir(output_dir)
    let result = @process.run(
      extract,
      [
        "src/osrm_extract/testdata/monaco.osm.pbf",
        "--profile",
        profile,
        "--output",
        output_dir + "/map",
        "--threads",
        workers.to_string(),
        "--verbosity",
        "DEBUG",
        "--dump-nbg-graph",
        "--with-osm-metadata",
        "--parse-conditional-restrictions",
      ],
      stdout=Collect,
      stderr=Collect,
    )
    if workers == 1 || workers == 8 {
      let output = result.stdout_text() + result.stderr_text()
      for line in output.split("\n") {
        if line.contains("Stage timing:") {
          println(line)
        }
      }
      for
        stage in [
          "PBF reading", "Lua evaluation", "Node location updates", "Extraction callbacks",
          "Extraction data preparation", "Relation and area processing", "Raw node-based graph output",
          "Node-based graph construction", "Graph compression", "Geometry compression",
          "Annotation compression", "Node-based graph output", "edge expansion",
          "Turn annotation and turn-data output", "Geometry and edge-based node weight output",
          "Component labeling and spatial index", "Edge-based graph output",
        ] {
        assert_true(
          output.contains("Stage timing: " + stage),
          msg="workers={workers} missing stage timing for {stage}",
        )
      }
    }
    assert_eq(result.exit_code, 0, msg=result.stderr_text())
    let output = result.stdout_text() + result.stderr_text()
    assert_true(
      output.contains("Using native standard car profile"),
      msg="\{name}: expected native standard car profile",
    )
    let used_child_results = output.contains(
      "PBF blocks with Lua results from child processes",
    )
    assert_eq(
      used_child_results,
      false,
      msg="\{name}: native location-aware extraction must stay in the parent",
    )
    let files = @fs.readdir(output_dir, sort=true)
    if workers == 1 {
      assert_true(files.contains("map.osrm.ebg"))
      assert_true(files.contains("map.osrm.nbg"))
      expected_files = files
    } else {
      assert_eq(files, expected_files)
      for name in files {
        let expected = @fs.read_binary(dir + "/1/" + name)
        let actual = @fs.read_binary(output_dir + "/" + name)
        if actual != expected {
          differences.push("\{output_dir} produced different bytes in \{name}")
        }
      }
    }
  }
  assert_true(differences.is_empty(), msg=differences.join("\n"))
}

///|
async test "default-on Lua driving-side extraction remains parallel" {
  let dir = "src/osrm_extract/testdata/.lua-parallel-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let test_build_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let build_dir = "\{test_build_dir}/extract-lua-parallel-\{@sys.shm_process_id()}"
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let extract = build_extract(build_dir)
  let output = dir + "/map"
  let result = @process.run(
    extract,
    [
      "src/osrm_extract/testdata/monaco.osm.pbf", "--profile", "profiles/car.lua",
      "--output", output, "--threads", "2", "--verbosity", "DEBUG",
    ],
    extra_env={ "MOONROUTE_NATIVE_CAR_PROFILE": "0" },
    stdout=Collect,
    stderr=Collect,
  )
  let logs = result.stdout_text() + result.stderr_text()
  assert_eq(result.exit_code, 0, msg=logs)
  assert_true(logs.contains("Using script profiles/car.lua"), msg=logs)
  assert_true(
    logs.contains("PBF blocks with Lua results from child processes"),
    msg=logs,
  )
}
