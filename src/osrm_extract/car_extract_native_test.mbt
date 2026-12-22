// MoonRoute infrastructure, no OSRM source.

///|
async fn run_car_extract(
  extract : String,
  input : String,
  profile : String,
  output : String,
  opt_in~ : Bool,
  native~ : Bool,
  workers~ : Int32 = 1,
  regions? : String,
) -> String {
  @fs.mkdir(output)
  let args = [
    input,
    "--profile",
    profile,
    "--output",
    output + "/map",
    "--threads",
    workers.to_string(),
    "--driving-side-index",
    "off",
    "--verbosity",
    "DEBUG",
  ]
  if regions is Some(path) {
    args.push("--location-dependent-data")
    args.push(path)
  }
  let result = @process.run(
    extract,
    args[:],
    extra_env={ "MOONROUTE_NATIVE_CAR_PROFILE": if opt_in { "1" } else { "0" } },
    stdout=Collect,
    stderr=Collect,
  )
  let logs = result.stdout_text()
  assert_eq(result.exit_code, 0, msg=logs + result.stderr_text())
  assert_eq(
    logs.contains("Using native standard car profile"),
    native,
    msg=logs,
  )
  assert_eq(logs.contains("Using script " + profile), !native, msg=logs)
  assert_eq(logs.contains("Using profile api version 4"), !native, msg=logs)
  assert_eq(
    logs.contains("Native standard car profile unavailable, using Lua profile"),
    opt_in && !native,
    msg=logs,
  )
  logs
}

///|
async fn assert_car_archives(actual : String, expected : String) -> Unit {
  let files = @fs.readdir(expected, sort=true)
  assert_true(files.contains("map.osrm.ebg"))
  assert_eq(@fs.readdir(actual, sort=true), files)
  let differences : Array[String] = []
  for filename in files {
    if @fs.read_binary(actual + "/" + filename) !=
      @fs.read_binary(expected + "/" + filename) {
      differences.push(filename)
    }
  }
  assert_true(
    differences.is_empty(),
    msg=actual + ": " + differences.join(", "),
  )
}

///|
async fn check_car_extraction_selection(extract : String, dir : String) -> Unit {
  let pbf = "src/osrm_extract/testdata/monaco.osm.pbf"
  let standard = "profiles/car.lua"
  ignore(
    run_car_extract(
      extract,
      pbf,
      standard,
      dir + "/lua",
      opt_in=false,
      native=false,
    ),
  )
  ignore(
    run_car_extract(
      extract,
      pbf,
      standard,
      dir + "/native",
      opt_in=true,
      native=true,
    ),
  )
  let workers = run_car_extract(
    extract,
    pbf,
    standard,
    dir + "/workers",
    opt_in=true,
    native=true,
    workers=4,
  )
  assert_true(
    workers.contains("PBF blocks with Lua results from child processes"),
    msg=workers,
  )
  assert_car_archives(dir + "/native", dir + "/lua")
  assert_car_archives(dir + "/workers", dir + "/lua")

  let osm = dir + "/route.osm"
  @fs.write_text(
    osm,
    (
      #|<osm version="0.6" generator="fixture">
      #|<node id="1" lat="0.1" lon="0.1"/>
      #|<node id="2" lat="0.2" lon="0.1"/>
      #|<way id="3">
      #|  <nd ref="1" lat="0.1" lon="0.1"/><nd ref="2" lat="0.2" lon="0.1"/>
      #|  <tag k="highway" v="primary"/><tag k="ref" v="R1"/>
      #|</way>
      #|<relation id="4">
      #|  <member type="way" ref="3" role="forward"/>
      #|  <tag k="type" v="route"/><tag k="route" v="road"/>
      #|  <tag k="ref" v="R1"/><tag k="direction" v="north"/>
      #|</relation>
      #|</osm>
    ),
  )
  @fs.mkdir(dir + "/canonical")
  @fs.mkdir(dir + "/canonical/lib")
  @fs.mkdir(dir + "/alias")
  @fs.mkdir(dir + "/alias/lib")
  let target = dir + "/canonical/profile.lua"
  let alias = dir + "/alias/car.lua"
  let guidance = dir + "/canonical/lib/guidance.lua"
  let original_guidance = @fs.read_text("profiles/lib/guidance.lua")
  let original_profile = @fs.read_text(standard)
  @fs.write_text(target, original_profile)
  for filename in @fs.readdir("profiles/lib") {
    if filename != "guidance.lua" {
      @fs.symlink(
        target=@fs.realpath("profiles/lib/" + filename),
        dir + "/canonical/lib/" + filename,
      )
    }
  }
  @fs.write_text(guidance, original_guidance)
  @fs.symlink(target=@fs.realpath(target), alias)
  @fs.write_text(
    dir + "/alias/lib/guidance.lua",
    "error('loaded alias guidance')\n",
  )

  ignore(
    run_car_extract(
      extract,
      osm,
      alias,
      dir + "/alias-lua",
      opt_in=false,
      native=false,
    ),
  )
  ignore(
    run_car_extract(
      extract,
      osm,
      alias,
      dir + "/alias-native",
      opt_in=true,
      native=true,
    ),
  )
  assert_car_archives(dir + "/alias-native", dir + "/alias-lua")

  @fs.write_text(
    guidance,
    "print('loaded canonical guidance')\n" + original_guidance,
  )
  for (name, opt_in) in [("module-lua", false), ("module-fallback", true)] {
    let logs = run_car_extract(
      extract,
      osm,
      alias,
      dir + "/" + name,
      opt_in~,
      native=false,
    )
    assert_true(logs.contains("loaded canonical guidance"), msg=logs)
    assert_car_archives(dir + "/" + name, dir + "/alias-lua")
  }
  @fs.write_text(guidance, original_guidance)

  let modified = original_profile.replace_all(
    old="cardinal_directions       = false",
    new="cardinal_directions       = true",
  )
  assert_true(modified != original_profile)
  @fs.write_text(target, modified)
  ignore(
    run_car_extract(
      extract,
      osm,
      target,
      dir + "/custom-lua",
      opt_in=false,
      native=false,
    ),
  )
  ignore(
    run_car_extract(
      extract,
      osm,
      target,
      dir + "/custom-fallback",
      opt_in=true,
      native=false,
    ),
  )
  assert_car_archives(dir + "/custom-fallback", dir + "/custom-lua")
  let custom_names = @fs.read_binary(dir + "/custom-fallback/map.osrm.names")
  let standard_names = @fs.read_binary(dir + "/alias-lua/map.osrm.names")
  assert_true(@utf8.decode_lossy(custom_names[:]).contains("R1 $north"))
  assert_false(@utf8.decode_lossy(standard_names[:]).contains("R1 $north"))

  let regions = dir + "/regions.geojson"
  @fs.write_text(regions, regions_json)
  for (name, opt_in) in [("location-lua", false), ("location-fallback", true)] {
    let logs = run_car_extract(
      extract,
      osm,
      standard,
      dir + "/" + name,
      opt_in~,
      native=false,
      regions~,
    )
    assert_true(logs.contains("Parsed 1 location-dependent features"), msg=logs)
  }
  assert_car_archives(dir + "/location-fallback", dir + "/location-lua")
}
