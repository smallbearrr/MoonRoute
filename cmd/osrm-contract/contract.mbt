// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/contract.cpp

///|
pub(all) enum ReturnCode {
  Ok
  Fail
  Exit
}

///|
fn log_error(message : String) -> Unit {
  @base.Log::new(LogError).write(message).flush()
}

///|
fn write_stdout(contents : String) -> Unit {
  println(contents[:].strip_suffix("\n").unwrap_or(contents[:]))
}

///|
fn parse_threads(text : String) -> @cli.Value raise @cli.InvalidArgument {
  let (negative, digits) = match text[:] {
    ['-', .. digits] => (true, digits)
    ['+', .. digits] => (false, digits)
    digits => (false, digits)
  }
  guard !digits.contains("_") else { raise @cli.InvalidArgument }
  let count = @string.parse_uint(digits, radix=10) catch {
    _ => raise @cli.InvalidArgument
  }
  let count = if negative { 0U - count } else { count }
  @cli.UInt(count.to_uint64())
}

///|
fn parse_timestamp(text : String) -> @cli.Value raise @cli.InvalidArgument {
  guard !text.contains("_") else { raise @cli.InvalidArgument }
  @cli.Int(@string.parse_int64(text, radix=10)) catch {
    _ => raise @cli.InvalidArgument
  }
}

///|
fn parse_update_factor(text : String) -> @cli.Value raise @cli.InvalidArgument {
  guard !text.contains("_") else { raise @cli.InvalidArgument }
  @cli.Double(@string.parse_double(text)) catch {
    _ => raise @cli.InvalidArgument
  }
}

///|
fn normalize_numeric_arguments(args : Array[String]) -> Array[String] {
  let normalized = []
  for index = 0; index < args.length(); {
    let option = args[index]
    if option == "--" {
      normalized.append(args[index:])
      break
    }
    // Keep separate negative numbers attached to their options in the parser.
    if args.get(index + 1) is Some(value) &&
      value[:] is ['-', '0'..<='9' | '.', ..] &&
      (
        (
          option[:] is ['-', .. flags, 't'] &&
          flags.iter().all(flag => flag == 'h' || flag == 'v')
        ) ||
        (
          option.strip_prefix("--") is Some(name) &&
          name != "" &&
          (
            "threads".has_prefix(name) ||
            "edge-weight-updates-over-factor".has_prefix(name) ||
            "parse-conditionals-from-now".has_prefix(name)
          )
        )
      ) {
      normalized.push(option + "=" + value)
      continue index + 2
    }
    normalized.push(option)
    continue index + 1
  }
  normalized
}

///|
fn visible_options(executable : String) -> @cli.OptionsDescription {
  let program_path = if @sys.operating_system() == 2 {
    executable.replace_all(old="\\", new="/")
  } else {
    executable
  }
  let program = match program_path.rev_find("/") {
    Some(separator) => program_path[separator + 1:].to_owned()
    None => program_path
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
      @cli.ValueSpec::custom(text => parse_threads(text)).default_value(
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
      @cli.ValueSpec::custom(text => parse_update_factor(text)).default_value(
        @cli.Double(0.0),
        display="0",
      ),
      "Use with `--segment-speed-file`. Provide an `x` factor, by which Extractor will log edge weights updated by more than this factor",
    )
    .add_option(
      "parse-conditionals-from-now",
      @cli.ValueSpec::custom(text => parse_timestamp(text)).default_value(
        @cli.Int(0L),
      ),
      "Optional for conditional turn restriction parsing, provide a UTC time stamp from which to evaluate the validity of conditional turn restrictions",
    )
    .add_option(
      "time-zone-file",
      @cli.ValueSpec::string(),
      "Required for conditional turn restriction parsing, provide a geojson file containing time zone boundaries",
    )
    .add_option(
      "output,o",
      @cli.ValueSpec::string(),
      "Output base path for generated files (default: same as input)",
    )
  @cli.OptionsDescription::new(
    caption="Usage: " + program + " <input.osrm> [options]",
  )
  .add_group(generic)
  .add_group(configuration)
}

///|
fn list_input_files() -> String {
  let config = @osrm_contract.ContractorConfig::new()
  let seen = Map([])
  config.list_input_files_with_seen(seen) +
  config.updater_config.list_input_files_with_seen(seen)
}

///|
/// Parses the process arguments, including the executable name, and returns
/// the outcome and the verbosity assigned during parsing.
pub fn parse_arguments(
  args : Array[String],
  config : @osrm_contract.ContractorConfig,
) -> (ReturnCode, String?) raise {
  let (executable, arguments) = match args[:] {
    [executable, .. arguments] => (executable, arguments.to_owned())
    [] => ("osrm-contract", [])
  }
  let visible = visible_options(executable)
  let hidden = @cli.OptionsDescription::new().add_option(
    "input,i",
    @cli.ValueSpec::string(),
    "Input file in .osm, .osm.bz2 or .osm.pbf format",
  )
  let options = @cli.OptionsDescription::new()
    .add_group(visible)
    .add_group(hidden)
  let positional = @cli.PositionalOptions::new().add("input", 1)
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(
    normalize_numeric_arguments(arguments),
    options,
    values,
    positional~,
  ) catch {
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      return (Fail, None)
    }
    error => raise error
  }
  if values.contains("version") {
    println(@base.VERSION)
    return (Exit, None)
  }
  if values.contains("help") {
    write_stdout(visible.format_help())
    return (Exit, None)
  }
  if values.contains("list-inputs") {
    write_stdout(list_input_files())
    return (Exit, None)
  }

  @cli.notify(values, options)
  let verbosity = values.get("verbosity").unwrap().as_string()
  config.requested_num_threads = values
    .get("threads")
    .unwrap()
    .as_uint()
    .to_uint()
  let updater = config.updater_config
  updater.log_edge_updates_factor = values
    .get("edge-weight-updates-over-factor")
    .unwrap()
    .as_double()
  updater.valid_now = values
    .get("parse-conditionals-from-now")
    .unwrap()
    .as_int()
  if values.get("segment-speed-file") is Some(speeds) {
    updater.segment_speed_lookup_paths = speeds
      .as_list()
      .map(value => value.as_string())
  }
  if values.get("turn-penalty-file") is Some(penalties) {
    updater.turn_penalty_lookup_paths = penalties
      .as_list()
      .map(value => value.as_string())
  }
  if values.get("time-zone-file") is Some(time_zone) {
    updater.tz_file_path = time_zone.as_string()
  }
  if values.get("output") is Some(output) {
    config.output_path = output.as_string()
  }
  guard values.get("input") is Some(input) else {
    write_stdout(visible.format_help())
    return (Fail, Some(verbosity))
  }
  config.base_path = input.as_string()
  (Ok, Some(verbosity))
}

///|
fn output_base_path(path : String) -> String {
  for extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
    if path.find(extension) is Some(position) {
      return path[:position].to_owned() +
        path[position + extension.length():].to_owned()
    }
  }
  path
}

///|
fn run_contract(args : Array[String]) -> Int32 raise {
  let config = @osrm_contract.ContractorConfig::new()
  let (result, verbosity) = parse_arguments(args, config)
  match result {
    Fail => return 1
    Exit => return 0
    Ok => @base.get_instance().set_level_name(verbosity.unwrap())
  }

  config.use_default_output_names(config.base_path)
  if config.output_path != "" {
    config.output_path = output_base_path(config.output_path)
  }
  if config.requested_num_threads < 1U {
    log_error("Number of threads must be 1 or larger")
    return 1
  }
  let recommended = @platform.hardware_concurrency()
  if recommended != config.requested_num_threads {
    @base.Log::new(LogWarning)
    .write(
      "The recommended number of threads is \{recommended}! This setting may have performance side-effects.",
    )
    .flush()
  }
  if !config.is_valid() {
    return 1
  }
  @base.Log::new(LogInfo).write("Input file: \{config.base_path}.osrm").flush()
  @base.Log::new(LogInfo)
  .write("Threads: \{config.requested_num_threads}")
  .flush()
  @osrm_contract.contract(config)
  @platform.dump_memory_stats()
  0
}

///|
fn run(args : Array[String]) -> Int32 raise {
  @base.get_instance().unmute()
  run_contract(args) catch {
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
    error if @sys.operating_system() == 2 => {
      log_error("[exception] \{error}")
      1
    }
    error => raise error
  }
}

///|
fn main raise {
  let exit_code = run(@env.args())
  if exit_code != 0 {
    @env.exit(exit_code)
  }
}
