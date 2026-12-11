// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp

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
fn log_info(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}

///|
fn write_stdout(contents : String) -> Unit {
  if contents.has_suffix("\n") {
    println(contents[:contents.length() - 1])
  } else {
    println(contents)
  }
}

///|
fn parse_size(value : StringView) -> @cli.Value raise {
  let digits = value.strip_prefix("+").unwrap_or(value)
  if digits.contains("_") {
    raise @cli.InvalidArgument::InvalidArgument
  }
  let size = @string.parse_uint64(digits, radix=10) catch {
    _ => raise @cli.InvalidArgument::InvalidArgument
  }
  if size > 2147483647UL {
    raise @cli.InvalidArgument::InvalidArgument
  }
  @cli.UInt(size)
}

///|
fn parse_max_cell_sizes(value : String) -> @cli.Value raise {
  // A final delimiter does not produce another cell size.
  let sizes = value[:].strip_suffix(",").unwrap_or(value[:])
  let values = []
  for size in sizes.split(",") {
    values.push(parse_size(size))
  }
  @cli.List(values)
}

///|
fn visible_options(
  executable : String,
  config : @partition.PartitionerConfig,
) -> @cli.OptionsDescription {
  let program = match executable.rev_find("/") {
    Some(separator) => executable[separator + 1:].to_owned()
    None => executable
  }
  let common = @cli.OptionsDescription::new(caption="Options")
    .add_flag("version,v", "Show version")
    .add_flag("help,h", "Show this help message")
    .add_flag("list-inputs", "List required and optional input file extensions")
    .add_option(
      "verbosity,l",
      @cli.ValueSpec::string().default_value(@cli.Str("INFO")),
      "Log verbosity level: " + @base.get_levels(),
    )
  let cell_sizes = config.max_cell_sizes
  let configuration = @cli.OptionsDescription::new(caption="Configuration")
    .add_option(
      "threads,t",
      @cli.ValueSpec::uint().default_value(
        @cli.UInt(@platform.hardware_concurrency().to_uint64()),
      ),
      "Number of threads to use",
    )
    .add_option(
      "balance",
      @cli.ValueSpec::double().default_value(@cli.Double(config.balance)),
      "Balance for left and right side in single bisection",
    )
    .add_option(
      "boundary",
      @cli.ValueSpec::double().default_value(
        @cli.Double(config.boundary_factor),
      ),
      "Percentage of embedded nodes to contract as sources and sinks",
    )
    .add_option(
      "optimizing-cuts",
      @cli.ValueSpec::custom(value => parse_size(value)).default_value(
        @cli.UInt(config.num_optimizing_cuts.to_uint64()),
      ),
      "Number of cuts to use for optimizing a single bisection",
    )
    .add_option(
      "small-component-size",
      @cli.ValueSpec::custom(value => parse_size(value)).default_value(
        @cli.UInt(config.small_component_size.to_uint64()),
      ),
      "Size threshold for small components.",
    )
    .add_option(
      "max-cell-sizes",
      @cli.ValueSpec::custom(parse_max_cell_sizes).default_value(
        @cli.List(cell_sizes.map(size => @cli.UInt(size.to_uint64()))),
        display=cell_sizes.map(size => size.to_string()).join(","),
      ),
      "Maximum cell sizes starting from the level 1. The first cell size value is a bisection termination criterion",
    )
    .add_option(
      "output,o",
      @cli.ValueSpec::path(),
      "Output base path for generated files (default: same as input)",
    )
  @cli.OptionsDescription::new(caption=program + " <input.osrm> [options]")
  .add_group(common)
  .add_group(configuration)
}

///|
fn parse_arguments(
  args : Array[String],
  config : @partition.PartitionerConfig,
) -> ParseResult raise {
  let visible = visible_options(args.get(0).unwrap_or("osrm-partition"), config)
  let hidden = @cli.OptionsDescription::new().add_option(
    "input,i",
    @cli.ValueSpec::path(),
    "Input base file path",
  )
  let options = @cli.OptionsDescription::new()
    .add_group(visible)
    .add_group(hidden)
  let positional = @cli.PositionalOptions::new().add("input", 1)
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(args[1:].to_owned(), options, values, positional~)
  if values.contains("version") {
    println(@base.VERSION)
    return Exit
  }
  if values.contains("help") {
    write_stdout(visible.format_help())
    return Exit
  }
  if values.contains("list-inputs") {
    write_stdout(config.list_input_files())
    return Exit
  }
  @cli.notify(values, options)
  guard values.get("input") is Some(input) else {
    write_stdout(visible.format_help())
    return Failed
  }
  let cell_sizes = values
    .get("max-cell-sizes")
    .unwrap()
    .as_list()
    .map(size => size.as_uint().to_int())
  if !cell_sizes.is_sorted() {
    log_error(
      "The maximum cell sizes array must be sorted in non-descending order.",
    )
    return Failed
  }
  config.base_path = input.as_string()
  config.output_path = values
    .get("output")
    .map(value => value.as_string())
    .unwrap_or("")
  config.requested_num_threads = values
    .get("threads")
    .unwrap()
    .as_uint()
    .to_uint()
  config.balance = values.get("balance").unwrap().as_double()
  config.boundary_factor = values.get("boundary").unwrap().as_double()
  config.num_optimizing_cuts = values
    .get("optimizing-cuts")
    .unwrap()
    .as_uint()
    .to_int()
  config.small_component_size = values
    .get("small-component-size")
    .unwrap()
    .as_uint()
    .to_int()
  config.max_cell_sizes = cell_sizes
  Proceed(values.get("verbosity").unwrap().as_string())
}

///|
fn run_partition(args : Array[String]) -> Int32 raise {
  let config = @partition.PartitionerConfig::new()
  let result = parse_arguments(args, config) catch {
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      return 1
    }
    error => raise error
  }
  match result {
    Failed => return 1
    Exit => return 0
    Proceed(verbosity) => @base.get_instance().set_level_name(verbosity)
  }
  config.use_default_output_names(config.base_path)
  if config.output_path != "" {
    for
      extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
      if config.output_path.find(extension) is Some(position) {
        config.output_path = config.output_path[:position].to_owned() +
          config.output_path[position + extension.length():].to_owned()
        break
      }
    }
  }
  if config.requested_num_threads < 1U {
    log_error("Number of threads must be 1 or larger")
    return 1
  }
  for extension in [".osrm.ebg", ".osrm.cnbg_to_ebg", ".osrm.cnbg"] {
    let path = config.base_path + extension
    if !@sys.is_regular_file(path) {
      log_error("Input file \{path} not found!")
      return 1
    }
  }
  log_info("Computing recursive bisection")
  let timer = @platform.Timer::start()
  let exit_code = @partition.Partitioner::new().run(config)
  log_info("Bisection took \{timer.stop().sec()} seconds.")
  @platform.dump_memory_stats()
  exit_code
}

///|
fn run(args : Array[String]) -> Int32 {
  run_partition(args) catch {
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
  let exit_code = run(@env.args())
  if exit_code != 0 {
    @env.exit(exit_code)
  }
}
