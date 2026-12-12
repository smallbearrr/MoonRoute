// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/extract.cpp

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
  if contents != "" {
    println(contents[:].strip_suffix("\n").unwrap_or(contents[:]))
  }
}

///|
fn parse_unsigned(text : String) -> @cli.Value raise @cli.InvalidArgument {
  let (negative, digits) = match text[:] {
    ['-', .. digits] => (true, digits)
    ['+', .. digits] => (false, digits)
    digits => (false, digits)
  }
  guard digits is ['0'..<='9', ..] && !digits.contains("_") else {
    raise @cli.InvalidArgument
  }
  let magnitude = @string.parse_uint(digits, radix=10) catch {
    _ => raise @cli.InvalidArgument
  }
  let value = if negative { 0U - magnitude } else { magnitude }
  @cli.UInt(value.to_uint64())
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
    let separate_value = match option[:] {
      ['-', '-', .. name] if name != "" =>
        "threads".has_prefix(name) || "small-component-size".has_prefix(name)
      ['-', .. flags, 't'] =>
        flags.iter().all(flag => flag == 'h' || flag == 'v')
      _ => false
    }
    // A separate signed number belongs to the numeric option.
    if separate_value &&
      args.get(index + 1) is Some(value) &&
      value[:] is ['-', '0'..<='9', ..] {
      normalized.push(option + "=" + value)
      continue index + 2
    }
    // Preserve an equals sign that belongs to a short option's value.
    if option.split_once("=") is Some((option_name, value)) &&
      option_name.has_prefix("-") &&
      !option_name.has_prefix("--") {
      normalized.push(option_name.to_owned() + "==" + value.to_owned())
    } else {
      normalized.push(option)
    }
    continue index + 1
  }
  normalized
}

///|
fn visible_options(executable : String) -> @cli.OptionsDescription {
  let path = if @sys.operating_system() == 2 {
    executable.replace_all(old="\\", new="/")
  } else {
    executable
  }
  let program = match path.rev_find("/") {
    Some(separator) => path[separator + 1:].to_owned()
    None => path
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
      "profile,p",
      @cli.ValueSpec::string().default_value(@cli.Str("profiles/car.lua")),
      "Path to LUA routing profile",
    )
    .add_option(
      "data_version,d",
      @cli.ValueSpec::string().default_value(@cli.Str("")),
      "Data version. Leave blank to avoid. osmosis - to get timestamp from file",
    )
    .add_option(
      "threads,t",
      @cli.ValueSpec::custom(value => parse_unsigned(value)).default_value(
        @cli.UInt(@platform.hardware_concurrency().to_uint64()),
      ),
      "Number of threads to use",
    )
    .add_option(
      "small-component-size",
      @cli.ValueSpec::custom(value => parse_unsigned(value)).default_value(
        @cli.UInt(1000UL),
      ),
      "Number of nodes required before a strongly-connected-componennt is considered big (affects nearest neighbor snapping)",
    )
    .add_option(
      "with-osm-metadata",
      @cli.ValueSpec::bool_switch(),
      "Use metadata during osm parsing (This can affect the extraction performance).",
    )
    .add_option(
      "parse-conditional-restrictions",
      @cli.ValueSpec::bool_switch(),
      "Save conditional restrictions found during extraction to disk for use during contraction",
    )
    .add_option(
      "location-dependent-data",
      @cli.ValueSpec::list_of(@cli.ValueSpec::string()).composing(),
      "GeoJSON files with location-dependent data",
    )
    .add_option(
      "disable-location-cache",
      @cli.ValueSpec::bool_switch()
      .implicit_value(@cli.Bool(false))
      .default_value(@cli.Bool(true)),
      "Use internal nodes locations cache for location-dependent data lookups",
    )
    .add_option(
      "driving-side-index",
      @cli.ValueSpec::string().default_value(@cli.Str("on")),
      "Resolve driving side from way coordinates where the OSM tags and the profile do not answer: on (classify each way), auto (measure the extract's extent from its nodes and settle every way at once if it lies on one side, else classify each way), off",
    )
    .add_option(
      "dump-nbg-graph",
      @cli.ValueSpec::bool_switch(),
      "Dump raw node-based graph to *.osrm file for debug purposes.",
    )
    .add_option(
      "output,o",
      @cli.ValueSpec::string(),
      "Output base path for generated files (default: derived from input file name)",
    )
  @cli.OptionsDescription::new(
    caption=program + " <input.osm/.osm.bz2/.osm.pbf> [options]",
  )
  .add_group(generic)
  .add_group(configuration)
}

///|
/// Parses process arguments, including the executable name. Returns the parse
/// outcome and the verbosity when the configuration has been applied.
pub fn parse_arguments(
  args : Array[String],
  config : @osrm_extract.ExtractorConfig,
) -> (ReturnCode, String?) raise {
  let (executable, arguments) = match args[:] {
    [executable, .. arguments] => (executable, arguments.to_owned())
    [] => ("osrm-extract", [])
  }
  let visible = visible_options(executable)
  let hidden = @cli.OptionsDescription::new()
    .add_option(
      "input,i",
      @cli.ValueSpec::string(),
      "Input file in .osm, .osm.bz2 or .osm.pbf format",
    )
    .add_option(
      "generate-edge-lookup",
      @cli.ValueSpec::bool_switch(),
      "Not used anymore",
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
    write_stdout(@osrm_extract.ExtractorConfig::new().list_input_files())
    return (Exit, None)
  }

  @cli.notify(values, options)
  let verbosity = values.get("verbosity").unwrap().as_string()
  config.profile_path = values.get("profile").unwrap().as_string()
  config.data_version = values.get("data_version").unwrap().as_string()
  config.requested_num_threads = values
    .get("threads")
    .unwrap()
    .as_uint()
    .to_uint()
  config.small_component_size = values
    .get("small-component-size")
    .unwrap()
    .as_uint()
    .to_uint()
  config.use_metadata = values.get("with-osm-metadata").unwrap().as_bool()
  config.parse_conditionals = values
    .get("parse-conditional-restrictions")
    .unwrap()
    .as_bool()
  if values.get("location-dependent-data") is Some(paths) {
    config.location_dependent_data_paths = paths
      .as_list()
      .map(path => path.as_string())
  }
  config.use_locations_cache = values
    .get("disable-location-cache")
    .unwrap()
    .as_bool()
  config.driving_side_index = values
    .get("driving-side-index")
    .unwrap()
    .as_string()
  config.dump_nbg_graph = values.get("dump-nbg-graph").unwrap().as_bool()
  if values.get("output") is Some(output) {
    config.output_path = output.as_string()
  }

  guard values.get("input") is Some(input) else {
    write_stdout(visible.format_help())
    return (Exit, Some(verbosity))
  }
  config.input_path = input.as_string()
  let mode = config.driving_side_index
  if @extractor_main.parse_mode(mode) is None {
    log_error(
      "Invalid --driving-side-index \"\{mode}\", expected one of auto, on, off",
    )
    return (Fail, Some(verbosity))
  }
  (Ok, Some(verbosity))
}

///|
fn run_extract(args : Array[String]) -> Int32 raise {
  let config = @osrm_extract.ExtractorConfig::new()
  let (result, verbosity) = parse_arguments(args, config)
  match result {
    Fail => return 1
    Exit => return 0
    Ok => @base.get_instance().set_level_name(verbosity.unwrap())
  }

  let output_base = if config.output_path != "" {
    config.output_path
  } else {
    config.input_path
  }
  config.use_default_output_names(output_base)

  if config.requested_num_threads < 1U {
    log_error("Number of threads must be 1 or larger")
    return 1
  }
  let input_status = check_regular_file(config.input_path, "Input file")
  guard input_status == 0 else { return input_status }
  let profile_status = check_regular_file(config.profile_path, "Profile")
  guard profile_status == 0 else { return profile_status }

  @osrm_extract.extract(config)
  @platform.dump_memory_stats()
  0
}

///|
fn check_regular_file(path : String, label : String) -> Int32 raise {
  let regular = @sys.is_regular_file(path) catch {
    @base.Exception::Exception(message) => {
      // The filesystem binding includes the native code in its diagnostic.
      if message.strip_prefix("stat failed with errno ") is Some(errno) {
        let code = @string.parse_int(errno, radix=10) catch { _ => 1 }
        @platform.dump_memory_stats()
        log_error("\{message} [\{path}]")
        return code
      }
      raise @base.exception(message)
    }
    error => raise error
  }
  if regular {
    0
  } else {
    log_error("\{label} \{path} not found!")
    1
  }
}

///|
fn system_error_code(message : String) -> Int32? {
  let errno_text = match message {
    text if text.has_prefix("open failed with errno ") =>
      Some(text.strip_prefix("open failed with errno ").unwrap())
    text if text.has_prefix("read failed with errno ") =>
      Some(text.strip_prefix("read failed with errno ").unwrap())
    text if text.has_prefix("write failed with errno ") =>
      Some(text.strip_prefix("write failed with errno ").unwrap())
    text if text.has_prefix("seek failed with errno ") =>
      Some(text.strip_prefix("seek failed with errno ").unwrap())
    text if text.has_prefix("close failed with errno ") =>
      Some(text.strip_prefix("close failed with errno ").unwrap())
    _ => None
  }
  errno_text.map(text => @string.parse_int(text, radix=10) catch { _ => 1 })
}

///|
fn run(args : Array[String]) -> Int32 raise {
  @base.get_instance().unmute()
  run_extract(args) catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      @platform.dump_memory_stats()
      log_error(message)
      code.value()
    }
    @base.Exception::Exception(message) => {
      @platform.dump_memory_stats()
      log_error(message)
      system_error_code(message).unwrap_or(1)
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
