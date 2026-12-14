// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
const INIT_OK_START_ENGINE : UInt32 = 0U

///|
const INIT_OK_DO_NOT_START_ENGINE : UInt32 = 1U

///|
const INIT_FAILED : UInt32 = 4294967295U

///|
struct RoutedObserver {
  ready : (String) -> Unit
  worker_reaped : (Int32, Int32) -> Unit
}

///|
let routed_no_observer : RoutedObserver = {
  ready: _ => (),
  worker_reaped: (_, _) => (),
}

///|
struct RoutedOptions {
  trial : Bool
  ip_address : String
  ip_port : Int32
  requested_threads : Int32
  keepalive_timeout : Int16
  max_header_size : UInt32
  max_body_size : UInt64
  base_path : String
  config : @osrm_api.EngineConfig
  observer : RoutedObserver
}

///|
fn default_verbosity() -> String {
  let mut verbosity = "INFO"
  debug_assert(() => {
    verbosity = "DEBUG"
    true
  })
  verbosity
}

///|
fn routed_option_groups(
  executable : String,
) -> (@cli.OptionsDescription, @cli.OptionsDescription) {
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
      @cli.ValueSpec::string().default_value(@cli.Str(default_verbosity())),
      "Log verbosity level: " + @base.get_levels(),
    )
    .add_option(
      "trial",
      @cli.ValueSpec::bool().implicit_value(@cli.Bool(true)),
      "Quit after initialization",
    )
  let toggle = @cli.ValueSpec::bool()
    .default_value(@cli.Bool(false))
    .implicit_value(@cli.Bool(true))
  let configuration = @cli.OptionsDescription::new(caption="Configuration")
    .add_option(
      "ip,i",
      @cli.ValueSpec::string().default_value(@cli.Str("0.0.0.0")),
      "IP address",
    )
    .add_option(
      "port,p",
      @cli.ValueSpec::int().default_value(@cli.Int(5000L)),
      "TCP/IP port",
    )
    .add_option(
      "threads,t",
      @cli.ValueSpec::int().default_value(
        @cli.Int(@platform.hardware_concurrency().max(1U).to_int64()),
      ),
      "Number of routing worker processes to use",
    )
    .add_option(
      "keepalive-timeout,k",
      @cli.ValueSpec::short().default_value(@cli.Int(5L)),
      "Default keepalive-timeout. Default: 5 seconds.",
    )
    .add_option("shared-memory,s", toggle, "Load data from shared memory")
    .add_option(
      "memory_file",
      @cli.ValueSpec::path(),
      "DEPRECATED: Will behave the same as --mmap.",
    )
    .add_option(
      "mmap,m", toggle, "Map datafiles directly, do not use any additional memory.",
    )
    .add_option(
      "dataset-name",
      @cli.ValueSpec::string().default_value(@cli.Str("")),
      "Name of the shared memory dataset to connect to.",
    )
    .add_option(
      "algorithm,a",
      @cli.ValueSpec::custom(algorithm_value).default_value(
        @cli.Str("CH"),
        display="CH",
      ),
      "Algorithm to use for the data. Can be CH, MLD.",
    )
    .add_option(
      "disable-feature-dataset",
      @cli.ValueSpec::list_of(
        @cli.ValueSpec::custom(text => routed_feature_value(text)),
      ).multitoken(),
      "Disables a feature dataset from being loaded into memory if not needed. Options: ROUTE_STEPS, ROUTE_GEOMETRY",
    )
    .add_option(
      "max-viaroute-size",
      @cli.ValueSpec::int().default_value(@cli.Int(500L)),
      "Max. locations supported in viaroute query",
    )
    .add_option(
      "max-trip-size",
      @cli.ValueSpec::int().default_value(@cli.Int(100L)),
      "Max. locations supported in trip query",
    )
    .add_option(
      "max-table-size",
      @cli.ValueSpec::int().default_value(@cli.Int(100L)),
      "Max. locations supported in distance table query",
    )
    .add_option(
      "max-matching-size",
      @cli.ValueSpec::int().default_value(@cli.Int(100L)),
      "Max. locations supported in map matching query",
    )
    .add_option(
      "max-nearest-size",
      @cli.ValueSpec::int().default_value(@cli.Int(100L)),
      "Max. results supported in nearest query",
    )
    .add_option(
      "max-nearest-locations",
      @cli.ValueSpec::int().default_value(@cli.Int(10L)),
      "Max. locations supported in nearest query",
    )
    .add_option(
      "max-alternatives",
      @cli.ValueSpec::int().default_value(@cli.Int(3L)),
      "Max. number of alternatives supported in the MLD route query",
    )
    .add_option(
      "max-matching-radius",
      @cli.ValueSpec::custom(text => @cli.Double(validate_double(text))).default_value(
        @cli.Double(-1.0),
      ),
      "Max. radius size supported in map matching query. Default: unlimited.",
    )
    .add_option(
      "default-radius",
      @cli.ValueSpec::custom(text => @cli.Double(validate_double(text))).default_value(
        @cli.Double(-1.0),
      ),
      "Default radius size for queries. Default: unlimited.",
    )
    .add_option(
      "max-header-size",
      @cli.ValueSpec::uint().default_value(@cli.UInt(0UL)),
      "Maximum size of the HTTP headers (including GET request line). Default: auto (based on maximum coordinates).",
    )
    .add_option(
      "max-request-body-size",
      @cli.ValueSpec::uint64().default_value(@cli.UInt(0UL)),
      "Maximum size in bytes of the HTTP request body (JSON POST requests). Default: auto (based on maximum coordinates).",
    )
  let hidden = @cli.OptionsDescription::new(caption="Hidden options").add_option(
    "base,b",
    @cli.ValueSpec::path(),
    "base path to .osrm file",
  )
  let visible = @cli.OptionsDescription::new(
      caption=program + " <base.osrm> [<options>]",
    )
    .add_group(generic)
    .add_group(configuration)
  let options = @cli.OptionsDescription::new()
    .add_group(generic)
    .add_group(configuration)
    .add_group(hidden)
  (visible, options)
}

///|
fn parse_algorithm(
  input : @ref.Ref[String],
) -> @osrm_api.Algorithm raise @base.RuntimeError {
  let token = StringBuilder()
  let mut consumed = 0
  let mut reading = false
  for character in input.val {
    if !reading && character.is_ascii_whitespace() {
      consumed += character.utf16_len()
    } else if character.is_ascii_whitespace() {
      break
    } else {
      reading = true
      token.write_char(character.to_ascii_lowercase())
      consumed += character.utf16_len()
    }
  }
  input.val = input.val[consumed:].to_owned()
  match token.to_string() {
    "ch" => @osrm_api.Algorithm::CH
    "mld" => @osrm_api.Algorithm::MLD
    name =>
      raise @base.runtime_error(
        name,
        @base.UnknownAlgorithm,
        "parse_algorithm",
        None,
      )
  }
}

///|
fn algorithm_value(text : String) -> @cli.Value raise {
  let input = @ref.Ref(text)
  let algorithm = parse_algorithm(input)
  if input.val != "" {
    @cli.invalid_argument()
  }
  @cli.Str(
    match algorithm {
      CH => "CH"
      MLD => "MLD"
    },
  )
}

///|
let radius_prefix : @string.Regex = re"^[[:space:]]*(?<number>[+\-]?(?<hex>0x(?:[0-9a-f]+(?:\.[0-9a-f]*)?|\.[0-9a-f]+)(?:p[+\-]?[0-9]+)?)|[+\-]?(?:(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:e[+\-]?[0-9]+)?|infinity|inf|nan))"

///|
/// Converts a radius, accepting the unlimited sentinel and a numeric prefix.
fn validate_double(text : String) -> Double raise @cli.InvalidArgument {
  if text == "unlimited" {
    return -1.0
  }
  guard radius_prefix.execute(text.to_lower()) is Some(matched) &&
    matched.named_group("number") is Some(number) else {
    raise @cli.InvalidArgument
  }
  if matched.named_group("hex") is Some(_) {
    // An exponent selects floating point conversion for an integer mantissa.
    let source = if number.contains("p") {
      number.to_owned()
    } else {
      number.to_owned() + "p0"
    }
    guard @syntax.parse_number(@utf8.encode(source)) is Some(Float(value)) else {
      raise @cli.InvalidArgument
    }
    return value
  }
  @string.parse_double(number) catch {
    _ => raise @cli.InvalidArgument
  }
}

///|
fn routed_feature_value(text : String) -> @cli.Value raise {
  let input = @ref.Ref(text)
  let feature = @storage.parse_feature_dataset(input)
  if input.val != "" {
    @cli.invalid_argument()
  }
  match feature {
    @base.ROUTE_STEPS => @cli.Str("ROUTE_STEPS")
    @base.ROUTE_GEOMETRY => @cli.Str("ROUTE_GEOMETRY")
  }
}

///|
fn normalize_routed_arguments(args : ArrayView[String]) -> Array[String] {
  let normalized = []
  let numeric = [
    "port", "threads", "keepalive-timeout", "max-viaroute-size", "max-trip-size",
    "max-table-size", "max-matching-size", "max-nearest-size", "max-nearest-locations",
    "max-alternatives", "max-matching-radius", "default-radius", "max-header-size",
    "max-request-body-size",
  ]
  let toggles = ["trial", "shared-memory", "mmap"]
  for index = 0; index < args.length(); {
    let option = args[index]
    if option == "--" {
      normalized.append(args[index:])
      break
    }
    if args.get(index + 1) is Some(value) {
      let long_name = option.strip_prefix("--").unwrap_or("")
      let short = if option[:] is ['-', .. flags, last] &&
        flags.iter().all(flag => flag == 'h' || flag == 'v') {
        Some(last)
      } else {
        None
      }
      // The parser treats detached values starting with a dash as options.
      if value[:] is ['-', '0'..<='9' | '.', ..] &&
        (
          short is Some('t' | 'p' | 'k') ||
          (
            long_name != "" &&
            numeric.iter().any(name => name.has_prefix(long_name))
          )
        ) {
        normalized.push(option + "=" + value)
        continue index + 2
      }
      // Preserve a positional path after an option with an implicit value.
      if !value.has_prefix("-") &&
        (
          short is Some('m' | 's') ||
          (
            long_name != "" &&
            toggles.iter().any(name => name.has_prefix(long_name))
          )
        ) {
        match value.to_lower() {
          "true" | "yes" | "on" | "1" | "false" | "no" | "off" | "0" => ()
          _ => {
            normalized.push(option + "=true")
            continue index + 1
          }
        }
      }
    }
    normalized.push(option)
    continue index + 1
  }
  normalized
}

///|
fn make_routed_config(values : @cli.VariablesMap) -> @osrm_api.EngineConfig {
  let config = @osrm_api.EngineConfig::new()
  config.max_locations_viaroute = values
    .get("max-viaroute-size")
    .unwrap()
    .as_int()
    .to_int()
  config.max_locations_trip = values
    .get("max-trip-size")
    .unwrap()
    .as_int()
    .to_int()
  config.max_locations_distance_table = values
    .get("max-table-size")
    .unwrap()
    .as_int()
    .to_int()
  config.max_locations_map_matching = values
    .get("max-matching-size")
    .unwrap()
    .as_int()
    .to_int()
  config.max_results_nearest = values
    .get("max-nearest-size")
    .unwrap()
    .as_int()
    .to_int()
  config.max_locations_nearest = values
    .get("max-nearest-locations")
    .unwrap()
    .as_int()
    .to_int()
  config.max_alternatives = values
    .get("max-alternatives")
    .unwrap()
    .as_int()
    .to_int()
  config.max_radius_map_matching = values
    .get("max-matching-radius")
    .unwrap()
    .as_double()
  config.default_radius = values.get("default-radius").unwrap().as_double()
  config.dataset_name = values.get("dataset-name").unwrap().as_string()
  config.algorithm = if values.get("algorithm").unwrap().as_string() == "MLD" {
    @osrm_api.Algorithm::MLD
  } else {
    @osrm_api.Algorithm::CH
  }
  config.disable_feature_dataset = values
    .get("disable-feature-dataset")
    .map(value => {
      value
      .as_list()
      .map(feature => {
        if feature.as_string() == "ROUTE_STEPS" {
          @base.ROUTE_STEPS
        } else {
          @base.ROUTE_GEOMETRY
        }
      })
    })
    .unwrap_or([])
  config
}

///|
fn generate_server_program_options(
  args : Array[String],
) -> (UInt32, RoutedOptions?) raise {
  let (visible, options) = routed_option_groups(
    args.get(0).unwrap_or("osrm-routed"),
  )
  let positional = @cli.PositionalOptions::new().add("base", 1)
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(
    normalize_routed_arguments(args[1:]),
    options,
    positional~,
    values,
  ) catch {
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      return (INIT_FAILED, None)
    }
    error => raise error
  }
  if values.contains("version") {
    println(@base.VERSION)
    return (INIT_OK_DO_NOT_START_ENGINE, None)
  }
  if values.contains("help") {
    println(visible.format_help().trim_end(chars="\n"))
    return (INIT_OK_DO_NOT_START_ENGINE, None)
  }
  if values.contains("list-inputs") {
    println(
      @storage.StorageConfig::new().list_input_files().trim_end(chars="\n"),
    )
    return (INIT_OK_DO_NOT_START_ENGINE, None)
  }
  @cli.notify(values, options)
  let engine_config = make_routed_config(values)
  let use_shared_memory = values.get("shared-memory").unwrap().as_bool()
  let memory_file = values
    .get("memory_file")
    .map(value => value.as_string())
    .unwrap_or("")
  let use_mmap = values.get("mmap").unwrap().as_bool()
  engine_config.use_shared_memory = use_shared_memory
  engine_config.use_mmap = use_mmap
  engine_config.memory_file = memory_file
  engine_config.verbosity = values.get("verbosity").unwrap().as_string()
  let base_path = values
    .get("base")
    .map(value => value.as_string())
    .unwrap_or("")
  let requested_threads = values.get("threads").unwrap().as_int().to_int()
  let header_size = values.get("max-header-size").unwrap().as_uint().to_uint()
  let body_size = values.get("max-request-body-size").unwrap().as_uint()
  let header_size = if header_size == 0U {
    @server.deriveMaxHeaderSize(engine_config)
  } else {
    header_size
  }
  let body_size = if body_size == 0UL {
    @server.deriveMaxBodySize(engine_config)
  } else {
    body_size
  }
  if values.contains("base") != use_shared_memory {
    return (
      INIT_OK_START_ENGINE,
      Some({
        trial: values
        .get("trial")
        .map(value => value.as_bool())
        .unwrap_or(false),
        ip_address: values.get("ip").unwrap().as_string(),
        ip_port: values.get("port").unwrap().as_int().to_int(),
        requested_threads,
        keepalive_timeout: Int16::from_int(
          values.get("keepalive-timeout").unwrap().as_int().to_int(),
        ),
        max_header_size: header_size,
        max_body_size: body_size,
        base_path,
        config: engine_config,
        observer: routed_no_observer,
      }),
    )
  }
  if use_shared_memory && values.contains("base") {
    log_warning("Shared memory settings conflict with path settings.")
  }
  println(visible.format_help().trim_end(chars="\n"))
  (INIT_OK_DO_NOT_START_ENGINE, None)
}

///|
fn log_info(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}

///|
fn log_warning(message : String) -> Unit {
  @base.Log::new(@base.LogWarning).write(message).flush()
}

///|
fn log_error(message : String) -> Unit {
  @base.Log::new(@base.LogError).write(message).flush()
}

///|
fn run_routed(
  args : Array[String],
  observer~ : RoutedObserver = routed_no_observer,
) -> Int32 raise {
  @base.get_instance().unmute()
  let (init_result, options) = generate_server_program_options(args)
  if init_result == INIT_OK_DO_NOT_START_ENGINE {
    return 0
  }
  if init_result == INIT_FAILED {
    return 1
  }
  let options = { ..options.unwrap(), observer, }
  @base.get_instance().set_level_name(options.config.verbosity)
  if options.base_path != "" {
    options.config.storage_config = @osrm_api.StorageConfig::from_path(
      options.base_path,
      disabled_feature_datasets=options.config.disable_feature_dataset[:],
    )
  }
  if !options.config.use_shared_memory &&
    !options.config.storage_config.is_valid() {
    log_error("Required files are missing, cannot continue")
    return 1
  }
  if !options.config.is_valid() {
    if options.base_path.is_empty() != options.config.use_shared_memory {
      log_warning("Path settings and shared memory conflicts.")
    }
    return 1
  }
  log_info("starting up engines, " + @base.VERSION)
  if options.config.use_shared_memory {
    log_info("Loading from shared memory")
  }
  log_info("Threads: \{options.requested_threads}")
  log_info("IP address: \{options.ip_address}")
  log_info("IP port: \{options.ip_port}")
  log_info("Keepalive timeout: \{options.keepalive_timeout}")
  log_info("Maximum header size: \{options.max_header_size}")
  log_info("Maximum request body size: \{options.max_body_size}")
  let workers = routing_worker_count(options)
  if workers > 1 {
    run_routed_workers(options, workers)
  } else {
    run_routed_io(() => {
      @sys.with_termination_signals(wait => run_server(options, wait))
    })
  }
}

///|
async fn run_server(options : RoutedOptions, wait : async () -> Int32) -> Int32 {
  let service_handler = @server.ServiceHandler::new(options.config)
  let mut closed = false
  defer (if !closed {
    service_handler.close() catch {
      cleanup => log_error(cleanup.to_string())
    }
  })
  start_server(options, service_handler, wait)
  log_info("freeing objects")
  service_handler.close()
  closed = true
  log_info("shutdown completed")
  0
}

///|
async fn start_server(
  options : RoutedOptions,
  service_handler : @server.ServiceHandler,
  wait : async () -> Int32,
  on_listening~ : async (String) -> Bool = _ => true,
  on_shutdown_timeout~ : () -> Unit = () => (),
  child~ : Bool = false,
) -> Unit {
  let routing_server = @server.Server::create_server(
    options.ip_address,
    options.ip_port,
    options.requested_threads.reinterpret_as_uint(),
    options.keepalive_timeout,
    options.max_header_size,
    options.max_body_size,
  )
  defer routing_server.stop()
  routing_server.register_service_handler(Some(service_handler))
  if options.trial {
    log_info("trial run, quitting after successful initialization")
    return
  }
  @async.with_task_group(group => {
    let serving = group.spawn(() => routing_server.run())
    let address = routing_server.local_address()
    let ready = on_listening(address)
    if ready && !child {
      (options.observer.ready)(address)
      log_info("running and waiting for requests")
      @sys.flush_stdout()
      if @sys.fs_getenv("SIGNAL_PARENT_WHEN_READY") is Some(_) {
        @sys.notify_parent_ready()
      }
    }
    let signal = wait()
    log_info("received signal \{signal}")
    log_info("initiating shutdown")
    routing_server.stop()
    log_info("stopping threads")
    if @async.with_timeout_opt(2000, () => serving.wait()) is None {
      log_warning("Didn't exit within 2 seconds. Hard abort!")
      on_shutdown_timeout()
      @env.exit(1)
    }
  })
}

///|
fn routed_exit_status(
  args : Array[String],
  observer~ : RoutedObserver = routed_no_observer,
) -> Int32 {
  run_routed(args, observer~) catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      log_error(message)
      code.value()
    }
    @base.Exception::Exception(message) => {
      log_error(message)
      1
    }
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      1
    }
    error => {
      log_error(error.to_string())
      1
    }
  }
}

///|
fn main {
  let status = routed_exit_status(@env.args())
  if status != 0 {
    @env.exit(status)
  }
}
