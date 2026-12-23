// MoonRoute infrastructure, no OSRM source.

///|
async fn run_car_extract_with_env(
  extract : String,
  input : String,
  profile : String,
  output : String,
  native_env~ : String?,
  native~ : Bool,
  workers~ : Int32 = 1,
  driving_side~ : String = "off",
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
    driving_side,
    "--verbosity",
    "DEBUG",
  ]
  if regions is Some(path) {
    args.push("--location-dependent-data")
    args.push(path)
  }
  let extra_env : Map[String, String] = match native_env {
    Some(value) => { "MOONROUTE_NATIVE_CAR_PROFILE": value }
    None => {}
  }
  let command_args = match native_env {
    None => {
      let command_args = ["-u", "MOONROUTE_NATIVE_CAR_PROFILE", extract]
      command_args.append(args)
      command_args
    }
    Some(_) => args
  }
  let command = match native_env {
    None => "env"
    Some(_) => extract
  }
  let result = @process.run(
    command,
    command_args[:],
    extra_env~,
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
    native_env == Some("1") && !native,
    msg=logs,
  )
  logs
}

///|
async fn run_car_extract(
  extract : String,
  input : String,
  profile : String,
  output : String,
  opt_in~ : Bool,
  native~ : Bool,
  workers~ : Int32 = 1,
  driving_side~ : String = "off",
  regions? : String,
) -> String {
  run_car_extract_with_env(
    extract,
    input,
    profile,
    output,
    native_env=Some(if opt_in { "1" } else { "0" }),
    native~,
    workers~,
    driving_side~,
    regions?,
  )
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
fn log_count_after(log : String, marker : String) -> Int32 {
  let mut found = false
  let mut tail : StringView = ""
  for part in log.split(marker) {
    if found {
      tail = part
      break
    }
    found = true
  }
  if !found || tail.is_empty() {
    return -1
  }
  let mut value = 0
  let mut digits = 0
  for index in 0..<tail.length() {
    let c = tail[index]
    if c < '0' || c > '9' {
      break
    }
    value = value * 10 + (c - '0').to_int()
    digits += 1
  }
  if digits == 0 {
    -1
  } else {
    value
  }
}

///|
fn assert_fused_stats_consistent(log : String) -> Unit raise {
  let blobs = log_count_after(log, "PBF fused profile stats blobs=")
  let attempts = log_count_after(log, "worker_attempts=")
  let results = log_count_after(log, "worker_results=")
  let fallbacks = log_count_after(log, "parent_fallbacks=")
  let serial = log_count_after(log, "serial_blocks=")
  let empty = log_count_after(log, "empty_blocks=")
  let batches = log_count_after(log, "batches=")
  let capacity_failures = log_count_after(log, "capacity_failures=")
  assert_true(blobs > 0, msg=log)
  assert_true(batches > 0, msg=log)
  assert_true(attempts >= results, msg=log)
  assert_true(serial >= 0 && fallbacks >= 0 && empty >= 0, msg=log)
  assert_true(results >= 0 && capacity_failures >= 0, msg=log)
  assert_eq(results + serial + fallbacks + empty, blobs, msg=log)
  assert_true(results + capacity_failures <= attempts, msg=log)
  assert_true(attempts <= results + fallbacks, msg=log)
}

///|
fn @buffer.Buffer::write_single_blob_varint(
  self : Self,
  value : UInt64,
) -> Unit {
  let mut value = value
  while value >= 128UL {
    self.write_byte(((value & 127UL) | 128UL).to_byte())
    value = value >> 7
  }
  self.write_byte(value.to_byte())
}

///|
fn @buffer.Buffer::write_single_blob_message(
  self : Self,
  field : Int32,
  payload : BytesView,
) -> Unit {
  self.write_single_blob_varint((field * 8 + 2).to_uint64())
  self.write_single_blob_varint(payload.length().to_uint64())
  self.write_bytesview(payload)
}

///|
fn encode_single_blob_car_map(header_source : Bytes) -> Bytes {
  let mut data_offset = -1
  let end = header_source.length() - 9
  for index in 4..<end {
    if header_source[index:index + 9] == b"\x0a\x07OSMData"[:] {
      data_offset = index - 4
      break
    }
  }
  if data_offset < 4 {
    return b""[:].to_owned()
  }
  let table = @buffer.Buffer()
  table.write_single_blob_message(1, b""[:])
  table.write_single_blob_message(1, b"highway"[:])
  table.write_single_blob_message(1, b"primary"[:])
  table.write_single_blob_message(1, b"name"[:])
  table.write_single_blob_message(1, b"Single Road"[:])
  let group = @buffer.Buffer()
  for (id, lat) in [(1UL, 100_000_000UL), (2UL, 200_000_000UL)] {
    let node = @buffer.Buffer()
    node.write_byte(8)
    node.write_single_blob_varint(id << 1)
    node.write_byte(64)
    node.write_single_blob_varint(lat << 1)
    node.write_byte(72)
    node.write_single_blob_varint(100_000_000UL << 1)
    group.write_single_blob_message(1, node.to_bytes()[:])
  }
  let way = @buffer.Buffer()
  way.write_byte(8)
  way.write_single_blob_varint(3UL)
  way.write_single_blob_message(2, b"\x01\x03"[:])
  way.write_single_blob_message(3, b"\x02\x04"[:])
  way.write_single_blob_message(8, b"\x02\x02"[:])
  group.write_single_blob_message(3, way.to_bytes()[:])
  let block = @buffer.Buffer()
  block.write_single_blob_message(1, table.to_bytes()[:])
  block.write_single_blob_message(2, group.to_bytes()[:])
  let blob = @buffer.Buffer()
  blob.write_single_blob_message(1, block.to_bytes()[:])
  let blob_header = @buffer.Buffer()
  blob_header.write_single_blob_message(1, b"OSMData"[:])
  blob_header.write_byte(24)
  blob_header.write_single_blob_varint(blob.length().to_uint64())
  let frame = @buffer.Buffer()
  frame.write_uint_be(blob_header.length().reinterpret_as_uint())
  frame.write_bytesview(blob_header.to_bytes()[:])
  frame.write_bytesview(blob.to_bytes()[:])
  header_source[:data_offset].to_owned() + frame.to_bytes()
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
    run_car_extract_with_env(
      extract,
      pbf,
      standard,
      dir + "/unset",
      native_env=None,
      native=true,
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
  assert_true(workers.contains("PBF fused profile stats blobs="), msg=workers)
  assert_fused_stats_consistent(workers)
  assert_true(log_count_after(workers, "worker_results=") > 0, msg=workers)
  assert_true(log_count_after(workers, "worker_attempts=") > 0, msg=workers)
  assert_eq(log_count_after(workers, "worker_results="), 2, msg=workers)
  assert_eq(log_count_after(workers, "worker_attempts="), 3, msg=workers)
  assert_eq(log_count_after(workers, "blobs="), 3, msg=workers)
  assert_eq(log_count_after(workers, "batches="), 1, msg=workers)
  assert_eq(log_count_after(workers, "serial_blocks="), 0, msg=workers)
  assert_eq(log_count_after(workers, "empty_blocks="), 0, msg=workers)
  assert_eq(log_count_after(workers, "parent_fallbacks="), 1, msg=workers)
  assert_eq(log_count_after(workers, "capacity_failures="), 1, msg=workers)
  assert_car_archives(dir + "/native", dir + "/lua")
  assert_car_archives(dir + "/unset", dir + "/lua")
  assert_car_archives(dir + "/workers", dir + "/lua")

  let one_blob_path = dir + "/one-blob.osm.pbf"
  @fs.write_binary(
    one_blob_path,
    encode_single_blob_car_map(@fs.read_binary(pbf))[:],
  )
  ignore(
    run_car_extract(
      extract,
      one_blob_path,
      standard,
      dir + "/one-blob-lua",
      opt_in=false,
      native=false,
    ),
  )
  let one_blob_workers = run_car_extract(
    extract,
    one_blob_path,
    standard,
    dir + "/one-blob-native",
    opt_in=true,
    native=true,
    workers=4,
  )
  assert_fused_stats_consistent(one_blob_workers)
  assert_eq(log_count_after(one_blob_workers, "blobs="), 1)
  assert_eq(log_count_after(one_blob_workers, "batches="), 1)
  assert_eq(log_count_after(one_blob_workers, "worker_attempts="), 0)
  assert_eq(log_count_after(one_blob_workers, "worker_results="), 0)
  assert_eq(log_count_after(one_blob_workers, "parent_fallbacks="), 0)
  assert_eq(log_count_after(one_blob_workers, "serial_blocks="), 1)
  assert_eq(log_count_after(one_blob_workers, "empty_blocks="), 0)
  assert_eq(log_count_after(one_blob_workers, "capacity_failures="), 0)
  assert_car_archives(dir + "/one-blob-native", dir + "/one-blob-lua")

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
