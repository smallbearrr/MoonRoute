// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/customize.cpp

///|
priv enum ParseResult {
  Proceed(String)
  Failed
  Exit
}

///|
fn log_error(message : String) -> Unit {
  @base.Log::new(@base.LogError).write(message).flush()
}

///|
fn write_stdout(contents : String) -> Unit {
  println(contents[:].strip_suffix("\n").unwrap_or(contents[:]))
}

///|
fn visible_options(executable : String) -> @cli.OptionsDescription {
  let program = match executable.rev_find("/") {
    Some(separator) => executable[separator + 1:].to_owned()
    None => executable
  }
  let generic = @cli.OptionsDescription::new(caption="Options")
    .add_flag("version,v", "Show version")
    .add_flag("help,h", "Show this help message")
    .add_flag("list-inputs", "List required and optional input file extensions")
    .add_option(
      "verbosity,l",
      @cli.ValueSpec::string().default_value(@cli.Str("INFO")),
      "Log verbosity level: " + @base.get_levels(),
    )
  let configuration = @cli.OptionsDescription::new(caption="Configuration")
    .add_option(
      "threads,t",
      @cli.ValueSpec::uint().default_value(
        @cli.UInt(@platform.hardware_concurrency().to_uint64()),
      ),
      "Number of threads to use",
    )
    .add_option(
      "segment-speed-file",
      @cli.ValueSpec::list_of(@cli.ValueSpec::string()).composing(),
      "Lookup files containing nodeA, nodeB, speed data to adjust edge weights",
    )
    .add_option(
      "turn-penalty-file",
      @cli.ValueSpec::list_of(@cli.ValueSpec::string()).composing(),
      "Lookup files containing from_, to_, via_nodes, and turn penalties to adjust turn weights",
    )
    .add_option(
      "edge-weight-updates-over-factor",
      @cli.ValueSpec::double().default_value(@cli.Double(0.0), display="0"),
      "Use with `--segment-speed-file`. Provide an `x` factor, by which Extractor will log edge weights updated by more than this factor",
    )
    .add_option(
      "parse-conditionals-from-now",
      @cli.ValueSpec::int64().default_value(@cli.Int(0)),
      "Optional for conditional turn restriction parsing, provide a UTC time stamp from which to evaluate the validity of conditional turn restrictions",
    )
    .add_option(
      "time-zone-file",
      @cli.ValueSpec::string().default_value(@cli.Str("")),
      "Required for conditional turn restriction parsing, provide a geojson file containing time zone boundaries",
    )
    .add_option(
      "output,o",
      @cli.ValueSpec::string(),
      "Output base path for generated files (default: same as input)",
    )
  @cli.OptionsDescription::new(caption=program + " <input.osrm> [options]")
  .add_group(generic)
  .add_group(configuration)
}

///|
fn parse_arguments(
  args : Array[String],
  config : @customize.CustomizationConfig,
) -> ParseResult raise {
  let visible = visible_options(args.get(0).unwrap_or("osrm-customize"))
  let hidden = @cli.OptionsDescription::new().add_option(
    "input,i",
    @cli.ValueSpec::string(),
    "Input base file path",
  )
  let options = @cli.OptionsDescription::new()
    .add_group(visible)
    .add_group(hidden)
  let positional = @cli.PositionalOptions::new().add("input", 1)
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(
    args[if args.is_empty() { 0 } else { 1 }:].to_owned(),
    options,
    values,
    positional~,
  ) catch {
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      return Failed
    }
    error => raise error
  }
  if values.contains("version") {
    println(@base.VERSION)
    return Exit
  }
  if values.contains("help") {
    write_stdout(visible.format_help())
    return Exit
  }
  if values.contains("list-inputs") {
    let seen = Map([])
    let required_inputs = config.list_input_files_with_seen(seen)
    let updater_inputs = config.updater_config.list_input_files_with_seen(seen)
    write_stdout(required_inputs + updater_inputs)
    return Exit
  }
  @cli.notify(values, options)
  guard values.get("input") is Some(input) else {
    write_stdout(visible.format_help())
    return Failed
  }
  config.base_path = input.as_string()
  config.output_path = values
    .get("output")
    .map(@cli.Value::as_string)
    .unwrap_or("")
  config.requested_num_threads = values
    .get("threads")
    .unwrap()
    .as_uint()
    .to_uint()
  let updater = config.updater_config
  if values.get("segment-speed-file") is Some(files) {
    updater.segment_speed_lookup_paths = files
      .as_list()
      .map(@cli.Value::as_string)
  }
  if values.get("turn-penalty-file") is Some(files) {
    updater.turn_penalty_lookup_paths = files
      .as_list()
      .map(@cli.Value::as_string)
  }
  updater.log_edge_updates_factor = values
    .get("edge-weight-updates-over-factor")
    .unwrap()
    .as_double()
  updater.valid_now = values
    .get("parse-conditionals-from-now")
    .unwrap()
    .as_int()
  updater.tz_file_path = values.get("time-zone-file").unwrap().as_string()
  Proceed(values.get("verbosity").unwrap().as_string())
}

///|
fn strip_output_extension(path : String) -> String {
  for extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
    if path.find(extension) is Some(position) {
      return path[:position].to_owned() +
        path[position + extension.length():].to_owned()
    }
  }
  path
}

///|
fn run_customize(args : Array[String]) -> Int32 raise {
  let config = @customize.CustomizationConfig::new()
  match parse_arguments(args, config) {
    Failed => return 1
    Exit => return 0
    Proceed(verbosity) => @base.get_instance().set_level_name(verbosity)
  }
  config.use_default_output_names(config.base_path)
  config.output_path = strip_output_extension(config.output_path)
  if config.requested_num_threads < 1U {
    log_error("Number of threads must be 1 or larger")
    return 1
  }
  if !config.is_valid() {
    return 1
  }
  let exit_code = @customize.Customizer::new().run(config)
  @platform.dump_memory_stats()
  exit_code
}

///|
fn run(args : Array[String]) -> Int32 {
  run_customize(args) catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      @platform.dump_memory_stats()
      log_error(message)
      code.value()
    }
    @base.Exception::Exception(message) => {
      @platform.dump_memory_stats()
      log_error(message)
      1
    }
    error => {
      log_error("[exception] \{error}")
      1
    }
  }
}

///|
fn main {
  @base.get_instance().unmute()
  @sys.mimalloc_enable_large_os_pages()
  let exit_code = run(@env.args())
  if exit_code != 0 {
    @env.exit(exit_code)
  }
}
