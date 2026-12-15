// MoonRoute infrastructure, no OSRM source.

///|
async fn build_guidance_extract(build_dir : String) -> String {
  let moon = @env.get_env_var("MOON_HOME")
    .map(home => home + "/bin/moon")
    .unwrap_or("moon")
  let build = @process.run(
    moon,
    [
      "build", "--target", "native", "--debug", "-j", "1", "--target-dir", build_dir,
      "cmd/osrm-extract",
    ],
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(build.exit_code, 0, msg=build.stdout_text() + build.stderr_text())
  build_dir + "/native/debug/build/cmd/osrm-extract/osrm-extract.exe"
}

///|
async test "guidance extraction writes identical files with one, two and four workers" {
  let test_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let process_id = @sys.shm_process_id().to_string()
  let dir = test_dir + "/guidance-parallel-" + process_id
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true, allow_missing=true)
  let build_dir = test_dir + "/guidance-extract-build-" + process_id
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let extract = build_guidance_extract(build_dir)
  let mut expected_files = []
  for workers in [1, 2, 4] {
    let output_dir = dir + "/" + workers.to_string()
    @fs.mkdir(output_dir)
    let result = @process.run(
      extract,
      [
        "src/osrm_extract/testdata/monaco.osm.pbf",
        "--profile",
        "profiles/car.lua",
        "--output",
        output_dir + "/map",
        "-t",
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
    assert_eq(result.exit_code, 0, msg=result.stderr_text())
    let files = @fs.readdir(output_dir, sort=true)
    if workers == 1 {
      assert_true(files.contains("map.osrm.ebg"))
      assert_true(files.contains("map.osrm.nbg"))
      assert_true(files.contains("map.osrm.turn_weight_penalties"))
      assert_true(files.contains("map.osrm.turn_duration_penalties"))
      expected_files = files
    } else {
      assert_eq(files, expected_files)
      for file in files {
        let expected = @fs.read_binary(dir + "/1/" + file)
        let actual = @fs.read_binary(output_dir + "/" + file)
        assert_true(
          actual == expected,
          msg=workers.to_string() + " workers changed " + file,
        )
      }
    }
  }
}
