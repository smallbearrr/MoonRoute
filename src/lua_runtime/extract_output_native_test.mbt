// MoonRoute infrastructure, no OSRM source.

///|
async fn build_lua_extract(build_dir : String) -> String {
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
async test "bundled profiles produce the same extraction files as the baseline" {
  // The baseline contains one gzip-compressed file per profile and output name.
  let expected : Map[String, String] = {}
  for
    row in @fs.read_lines(
      "src/lua_runtime/testdata/extract_output_baseline.txt",
    ) {
    guard row.split(" ").collect() is [name, encoded] else {
      fail("Invalid extraction baseline row")
    }
    expected[name.to_owned()] = encoded.to_owned()
  }
  assert_eq(expected.length(), 84)
  let temp_root = @path.Path(@env.args()[0]).dirname().to_string()
  let suffix = @sys.shm_process_id().to_string()
  let dir = "\{temp_root}/lua-extract-output-\{suffix}"
  let build_dir = "\{temp_root}/lua-extract-build-\{suffix}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let executable = build_lua_extract(build_dir)
  let input = dir + "/input.osm"
  @fs.write_text(
    input, "<osm version=\"0.6\" generator=\"moonroute-test\"><node id=\"1\" lat=\"0.1\" lon=\"0.1\"/><node id=\"2\" lat=\"0.05\" lon=\"0.1\"/><way id=\"3\"><nd ref=\"1\"/><nd ref=\"2\"/><tag k=\"highway\" v=\"residential\"/></way></osm>",
  )
  for profile in ["car", "bicycle", "foot", "foot_area"] {
    let output_dir = dir + "/" + profile
    @fs.mkdir(output_dir)
    let result = @process.run(
      executable,
      [
        input,
        "--profile",
        "profiles/" + profile + ".lua",
        "--output",
        output_dir + "/output",
        "--threads",
        "1",
      ],
      stdout=Collect,
      stderr=Collect,
    )
    assert_eq(
      result.exit_code,
      0,
      msg=result.stdout_text() + result.stderr_text(),
    )
    let files = @fs.readdir(output_dir, sort=true)
    assert_eq(files.length(), 21)
    for name in files {
      let key = profile + "/" + name
      guard expected.get(key) is Some(encoded) else {
        fail("Unexpected extraction output file " + key)
      }
      let compressed = Bytes::from_array(@engine_types.decode_base64(encoded))
      let baseline = @inflate.gzip_decompress(compressed[:])
      assert_true(@fs.read_binary(output_dir + "/" + name) == baseline, msg=key)
    }
  }
}
