// MoonRoute infrastructure, no OSRM source.

///|
let location_profile : String =
  #|api_version = 2
  #|return {
  #|  setup = function() return {} end,
  #|  process_way = function(_, way, result)
  #|    print('driving_side', way:get_location_tag('driving_side'))
  #|    result.forward_mode = mode.driving
  #|    result.forward_speed = 15
  #|  end,
  #|}

///|
let regions_json : String =
  #|{"type":"FeatureCollection","features":[{
  #|  "type":"Feature","properties":{"driving_side":"left"},
  #|  "geometry":{"type":"MultiPolygon","coordinates":[
  #|    [[[1,1],[1,2],[2,2],[2,1],[1,1]]],
  #|    [[[0,0],[0,1],[1,1],[1,0],[0,0]]]
  #|  ]}
  #|}]}

///|
let raster_profile : String =
  #|api_version = 2
  #|print('loading profile')
  #|return {
  #|  setup = function()
  #|    return {
  #|      properties = {force_split_edges = true},
  #|      source = raster:load(os.getenv('MOONROUTE_EXTRACT_TEST_RASTER'), 0, 0.1, 0.05, 0.1, 2, 2),
  #|    }
  #|  end,
  #|  process_way = function(_, _, result)
  #|    result.forward_mode = mode.cycling
  #|    result.backward_mode = mode.cycling
  #|    result.forward_speed = 15
  #|    result.backward_speed = 15
  #|  end,
  #|  process_segment = function(profile, segment)
  #|    local from = raster:query(profile.source, segment.source.lon, segment.source.lat)
  #|    local to = raster:query(profile.source, segment.target.lon, segment.target.lat)
  #|    local slope = (to.datum - from.datum) / segment.distance
  #|    print('slope: ' .. slope)
  #|    local next_step = slope > 0 and 'forward' or 'backward'
  #|    local release = os.getenv('MOONROUTE_EXTRACT_TEST_SYNC') .. '/' .. next_step .. '.lua'
  #|    while not loadfile(release) do end
  #|  end,
  #|}

///|
async fn build_extract(build_dir : String, release~ : Bool = false) -> String {
  let moon = @env.get_env_var("MOON_HOME")
    .map(home => home + "/bin/moon")
    .unwrap_or("moon")
  let build = @process.run(
    moon,
    [
      "build",
      "--target",
      "native",
      if release {
        "--release"
      } else {
        "--debug"
      },
      "-j",
      "1",
      "--target-dir",
      build_dir,
      "cmd/osrm-extract",
    ],
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(build.exit_code, 0, msg=build.stdout_text() + build.stderr_text())
  let mode = if release { "release" } else { "debug" }
  build_dir + "/native/" + mode + "/build/cmd/osrm-extract/osrm-extract.exe"
}

///|
async fn write_extraction_inputs(
  dir : String,
  profile : String,
  way_locations~ : Bool,
  regions? : String,
) -> Array[String] {
  let refs = if way_locations {
    "<nd ref=\"1\" lat=\"0.1\" lon=\"0.1\"/><nd ref=\"2\" lat=\"0.05\" lon=\"0.1\"/>"
  } else {
    "<nd ref=\"1\"/><nd ref=\"2\"/>"
  }
  let osm =
    $|<osm version="0.6" generator="fixture">
    $|<node id="1" lat="0.1" lon="0.1"/>
    $|<node id="2" lat="0.05" lon="0.1"/>
    $|<way id="3">
    $|\{refs}<tag k="highway" v="residential"/>
    $|</way></osm>
  @fs.write_text(dir + "/input.osm", osm)
  @fs.write_text(dir + "/profile.lua", profile)
  let args = [
    dir + "/input.osm",
    "--profile",
    dir + "/profile.lua",
    "--output",
    dir + "/output",
    "--threads",
    "1",
    "--driving-side-index",
    "off",
    "--disable-location-cache",
  ]
  if regions is Some(json) {
    let path = dir + "/regions.geojson"
    @fs.write_text(path, json)
    args.push("--location-dependent-data")
    args.push(path)
  }
  args
}

///|
fn assert_output_order(output : String, messages : Array[String]) -> Unit raise {
  let mut remaining = output[:]
  for message in messages {
    guard remaining.split_once(message) is Some((_, rest)) else {
      fail("Expected \{message} in order in stdout:\n\{output}")
    }
    remaining = rest
  }
}

///|
async fn check_invalid_location(extract : String, dir : String) -> Unit {
  let args = write_extraction_inputs(
    dir,
    location_profile,
    way_locations=false,
    regions=regions_json,
  )
  let result = @process.run(extract, args[:], stdout=Collect, stderr=Collect)
  let stderr = result.stderr_text()
  assert_eq(result.exit_code, 1, msg=stderr)
  assert_true(
    stderr.contains("invalid location\nstack traceback:\n"),
    msg=stderr,
  )
  assert_true(stderr.contains("get_location_tag"), msg=stderr)
  assert_true(
    stderr.contains("Lua error (see stderr for traceback)"),
    msg=stderr,
  )
  assert_false(result.stdout_text().contains("invalid location"))
}

///|
async fn check_multipolygon(extract : String, dir : String) -> Unit {
  let args = write_extraction_inputs(
    dir,
    location_profile,
    way_locations=true,
    regions=regions_json,
  )
  let result = @process.run(extract, args[:], stdout=Collect, stderr=Collect)
  assert_eq(result.exit_code, 0, msg=result.stderr_text())
  assert_output_order(result.stdout_text(), [
    "Parsed 1 location-dependent features with 2 GeoJSON polygons", "driving_side\tleft\n",
  ])
  assert_false(result.stderr_text().contains("GeoJSON polygons"))
}

///|
async fn check_raster_output(extract : String, dir : String) -> Unit {
  let args = write_extraction_inputs(dir, raster_profile, way_locations=false)
  let raster = dir + "/raster.asc"
  @fs.write_text(raster, "0 0\n0 500\n")
  let release_forward = dir + "/release-forward.lua"
  let release_backward = dir + "/release-backward.lua"
  @fs.write_text(release_forward, "return true\n")
  @fs.write_text(release_backward, "return true\n")
  let timeout = @base.exception("Timed out waiting for live raster output")
  @async.with_timeout(10000, error=timeout, () => {
    @async.with_task_group(group => {
      let child = @process.spawn(
        group,
        extract,
        args[:],
        extra_env={
          "MOONROUTE_EXTRACT_TEST_RASTER": raster,
          "MOONROUTE_EXTRACT_TEST_SYNC": dir,
        },
        stdout=Collect,
        stderr=Collect,
      )
      let stderr = group.spawn(() => child.stderr.read_all())
      // Each callback waits for a file created only after its line reaches the pipe.
      let stdout = child.stdout
      let before_forward = stdout.read_until(
        b"slope: 0.0904",
        include_delimiter=true,
      )
      guard before_forward is Some(bytes) else {
        fail("Expected the forward slope on stdout")
      }
      assert_output_order(@utf8.decode(bytes), [
        "Using script ", "loading profile\n", "Using profile api version 2", "[source loader] Loading from ",
        "[source loader] ok, after ", "slope: 0.0904",
      ])
      guard stdout.read_until(b"\n", include_delimiter=true) is Some(forward) else {
        fail("Expected a complete forward slope line on stdout")
      }
      assert_true(@utf8.decode(forward).has_suffix("\n"))
      assert_eq(child.try_wait(), None)
      @fs.rename(release_forward, dir + "/forward.lua")
      guard stdout.read_until(b"slope: ") is Some(_) else {
        fail("Expected the reverse slope on stdout")
      }
      guard stdout.read_until(b"\n", include_delimiter=true) is Some(reverse) else {
        fail("Expected a complete reverse slope line on stdout")
      }
      let reverse = @utf8.decode(reverse)
      assert_true(reverse.has_prefix("-0.0904") && reverse.has_suffix("\n"))
      assert_eq(child.try_wait(), None)
      @fs.rename(release_backward, dir + "/backward.lua")
      ignore(stdout.read_all())
      let diagnostics = @utf8.decode(stderr.wait())
      assert_eq(child.wait(), 0, msg=diagnostics)
      assert_eq(diagnostics, "")
    })
  })
}

///|
async test "extract command reports location errors and logs multipolygon and raster output" {
  let dir = @sys.fs_absolute(
    "src/osrm_extract/testdata/.output-\{@sys.shm_process_id()}",
  )
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  // Build once beside the test executable, in an independent build directory.
  let test_build_dir = @path.Path(@env.args()[0]).dirname().to_string()
  let build_dir = "\{test_build_dir}/extract-command-\{@sys.shm_process_id()}"
  defer @fs.remove(build_dir, recursive=true, allow_missing=true)
  let extract = build_extract(build_dir)
  let invalid = dir + "/invalid-location"
  let multipolygon = dir + "/multipolygon"
  let raster = dir + "/raster"
  @fs.mkdir(invalid)
  @fs.mkdir(multipolygon)
  @fs.mkdir(raster)
  check_invalid_location(extract, invalid)
  check_multipolygon(extract, multipolygon)
  check_raster_output(extract, raster)
  let car = dir + "/car"
  @fs.mkdir(car)
  check_car_extraction_selection(extract, car)
  check_multi_batch_car_extraction(extract, dir)
}
