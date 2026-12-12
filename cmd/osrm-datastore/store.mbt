// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/store.cpp
// Original copyright notice retained below.

///|
fn remove_locks() -> Unit {
  let monitor : @storage.SharedMonitorName[@io.SharedRegionRegister] = @storage.SharedMonitor::named()
  monitor.remove()
}

///|
fn delete_region(project : @storage.ProjID) -> Unit raise {
  if @storage.region_exists(project) && !@storage.remove(project) {
    @base.Log::new(@base.LogWarning)
    .write("could not delete shared memory region \{project}")
    .flush()
  }
}

///|
fn list_regions(show_blocks : Bool) -> Unit raise {
  log_info("name\tshm key\ttimestamp\tsize")
  let name : @storage.SharedMonitorName[@io.SharedRegionRegister] = @storage.SharedMonitor::named()
  if !name.exists() {
    return
  }
  let monitor : @storage.SharedMonitor[@io.SharedRegionRegister] = @storage.SharedMonitor::open()
  defer (monitor.close() catch { _ => () })
  let register = monitor.read_data()
  for name in register.list() {
    let region = register.get_region(register.find_bytes(name))
    let memory = @storage.make_shared_memory(region.proj_id)
    defer (memory.close() catch { _ => () })
    log_info(
      "\{@utf8.decode_lossy(name)}\t\{region.proj_id}\t\{region.timestamp}\t\{memory.size()}",
    )
    if show_blocks {
      let layout = @storage.read_storage_region(memory).layout
      for block in layout.list("") {
        log_info("  \{block} \{layout.get_block_size(block)}")
      }
    }
  }
}

///|
fn spring_clean() -> Unit raise {
  log_info("Releasing all locks")
  log_info("ATTENTION! BE CAREFUL!")
  log_info("----------------------")
  log_info("This tool may put osrm-routed into an undefined state!")
  log_info("Type 'Y' to acknowledge that you know what your are doing.")
  log_info(
    "\n\nDo you want to purge all shared memory allocated by osrm-datastore? [type 'Y' to confirm]",
  )
  let answer = Bytes::make(1, 0)
  @sys.flush_stdout()
  let count = @sys.fileio_read(0, answer, 1L) catch { _ => 0L }
  if count != 1L || answer[0] != b'Y' {
    log_info("aborted.")
    return
  }
  for key in 0..<@io.MAX_SHM_KEYS {
    delete_region(key.to_uint16())
  }
  remove_locks()
}

///|
fn log_info(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}

///|
fn log_error(message : String) -> Unit {
  @base.Log::new(@base.LogError).write(message).flush()
}

///|
priv struct DataStoreOptions {
  verbosity : String
  base_path : String
  max_wait : Int32
  dataset_name : String
  list_datasets : Bool
  list_blocks : Bool
  only_metric : Bool
  disabled_feature_datasets : Array[@base.FeatureDataset]
}

///|
fn feature_dataset_value(text : String) -> @cli.Value raise {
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
fn datastore_options(
  executable : String,
) -> (@cli.OptionsDescription, @cli.OptionsDescription) {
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
    .add_flag("remove-locks,r", "Remove locks")
    .add_flag("spring-clean,s", "Spring-cleaning all shared memory regions")
  let toggle = @cli.ValueSpec::bool()
    .default_value(@cli.Bool(false))
    .implicit_value(@cli.Bool(true))
  let configuration = @cli.OptionsDescription::new(caption="Configuration")
    .add_option(
      "max-wait",
      @cli.ValueSpec::int().default_value(@cli.Int(-1L)),
      "Maximum number of seconds to wait on a running data update before aquiring the lock by force.",
    )
    .add_option(
      "dataset-name",
      @cli.ValueSpec::string().default_value(@cli.Str("")),
      "Name of the dataset to load into memory. This allows having multiple datasets in memory at the same time.",
    )
    .add_option(
      "disable-feature-dataset",
      @cli.ValueSpec::list_of(@cli.ValueSpec::custom(feature_dataset_value)).multitoken(),
      "Disables a feature dataset from being loaded into memory if not needed. Options: ROUTE_STEPS, ROUTE_GEOMETRY",
    )
    .add_option("list", toggle, "List all datasets currently in memory")
    .add_option("list-blocks", toggle, "List all datasets currently in memory")
    .add_option(
      "only-metric", toggle, "Only reload the metric data without updating the full dataset. This is an optimization for traffic updates.",
    )
  let visible = @cli.OptionsDescription::new(
      caption=program + " [<options>] <configuration>",
    )
    .add_group(common)
    .add_group(configuration)
  let hidden = @cli.OptionsDescription::new(caption="Hidden options").add_option(
    "base,b",
    @cli.ValueSpec::path(),
    "base path to .osrm file",
  )
  let options = @cli.OptionsDescription::new()
    .add_group(common)
    .add_group(configuration)
    .add_group(hidden)
  (visible, options)
}

///|
fn datastore_arguments(args : ArrayView[String]) -> Array[String] {
  let normalized = []
  for index = 0; index < args.length(); {
    let argument = args[index]
    if argument == "--" {
      normalized.append(args[index:])
      break
    }
    // A detached negative wait time would otherwise be parsed as an option.
    if argument.has_prefix("--") &&
      argument.length() > 2 &&
      "--max-wait".has_prefix(argument) &&
      args.get(index + 1) is Some(['-', '0'..<='9', ..] as value) {
      normalized.push(argument + "=" + value)
      continue index + 2
    } else {
      normalized.push(argument)
      continue index + 1
    }
  }
  normalized
}

///|
fn generate_data_store_options(args : Array[String]) -> DataStoreOptions? raise {
  let (visible, options) = datastore_options(
    args.get(0).unwrap_or("osrm-datastore"),
  )
  if args.length() < 2 {
    log_info(visible.format_help().trim_end(chars="\n").to_owned())
    return None
  }
  let positional = @cli.PositionalOptions::new().add("base", 1)
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(
    datastore_arguments(args[1:]),
    options,
    values,
    positional~,
  ) catch {
    @cli.CliError::_ as error => {
      log_error(error.to_string())
      return None
    }
    error => raise error
  }
  if values.contains("version") {
    log_info(@base.VERSION)
    return None
  }
  if values.contains("help") {
    log_info(visible.format_help().trim_end(chars="\n").to_owned())
    return None
  }
  if values.contains("list-inputs") {
    println(
      @storage.StorageConfig::new().list_input_files().trim_end(chars="\n"),
    )
    return None
  }
  if values.contains("remove-locks") {
    remove_locks()
    return None
  }
  if values.contains("spring-clean") {
    spring_clean()
    return None
  }
  @cli.notify(values, options)
  let disabled_feature_datasets = match values.get("disable-feature-dataset") {
    None => []
    Some(value) =>
      value
      .as_list()
      .map(fn(feature) {
        if feature.as_string() == "ROUTE_STEPS" {
          @base.ROUTE_STEPS
        } else {
          @base.ROUTE_GEOMETRY
        }
      })
  }
  Some({
    verbosity: values.get("verbosity").unwrap().as_string(),
    base_path: values.get("base").map(value => value.as_string()).unwrap_or(""),
    max_wait: values.get("max-wait").unwrap().as_int().to_int(),
    dataset_name: values.get("dataset-name").unwrap().as_string(),
    list_datasets: values.get("list").unwrap().as_bool(),
    list_blocks: values.get("list-blocks").unwrap().as_bool(),
    only_metric: values.get("only-metric").unwrap().as_bool(),
    disabled_feature_datasets,
  })
}

///|
fn run_datastore(args : Array[String]) -> Int32 raise {
  @sys.install_cleanup_signal_handlers(
    @storage.shared_region_register_shm_names(),
  )
  @base.get_instance().unmute()
  guard generate_data_store_options(args) is Some(options) else { return 0 }
  @base.get_instance().set_level_name(options.verbosity)
  if options.list_datasets || options.list_blocks {
    list_regions(options.list_blocks)
    return 0
  }
  let config = @storage.StorageConfig::from_path(
    options.base_path,
    disabled_feature_datasets=options.disabled_feature_datasets,
  )
  if !config.is_valid() {
    log_error("Config contains invalid file paths. Exiting!")
    return 1
  }
  @storage.Storage::new(config).run(
    options.max_wait,
    options.dataset_name,
    options.only_metric,
  )
}

///|
fn main {
  let status = run_datastore(@env.args()) catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      log_error(message)
      code.value()
    }
    @base.Exception::Exception(message) => {
      log_error(message)
      1
    }
    // Native runtime allocation failure terminates before a catch can run.
    error => {
      log_error(error.to_string())
      1
    }
  }
  if status != 0 {
    @env.exit(status)
  }
}
