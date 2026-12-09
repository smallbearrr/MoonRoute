// MoonRoute infrastructure, no OSRM source.

///|
fn error_text(
  options : OptionsDescription,
  args : Array[String],
  positional? : PositionalOptions,
) -> String {
  let vm = VariablesMap::new()
  try {
    match positional {
      Some(value) => parse_command_line(args, options, vm, positional=value)
      None => parse_command_line(args, options, vm)
    }
    ""
  } catch {
    CliError::_ as cli_error => cli_error.to_string()
    _ => "unexpected conversion error"
  }
}

///|
fn common_options(verbosity : String) -> OptionsDescription {
  OptionsDescription::new(caption="Options")
  .add_flag("version,v", "Show version")
  .add_flag("help,h", "Show this help message")
  .add_flag("list-inputs", "List required and optional input file extensions")
  .add_option(
    "verbosity,l",
    ValueSpec::string().default_value(Str(verbosity)),
    "Log verbosity level: NONE, ERROR, WARNING, INFO, DEBUG",
  )
}

///|
fn sample_extractor_options(
  hardware_threads~ : UInt64 = 4UL,
) -> (OptionsDescription, OptionsDescription, PositionalOptions) {
  let common = common_options("INFO")
  let config = OptionsDescription::new(caption="Configuration")
    .add_option(
      "profile,p",
      ValueSpec::path().default_value(Str("profiles/car.lua")),
      "Path to LUA routing profile",
    )
    .add_option(
      "data_version,d",
      ValueSpec::string().default_value(Str("")),
      "Data version. Leave blank to avoid. osmosis - to get timestamp from file",
    )
    .add_option(
      "threads,t",
      ValueSpec::uint().default_value(UInt(hardware_threads)),
      "Number of threads to use",
    )
    .add_option(
      "small-component-size",
      ValueSpec::uint().default_value(UInt(1000UL)),
      "Number of nodes required before a strongly-connected-componennt is considered big (affects nearest neighbor snapping)",
    )
    .add_option(
      "with-osm-metadata",
      ValueSpec::bool_switch().implicit_value(Bool(true)),
      "Use metadata during osm parsing (This can affect the extraction performance).",
    )
    .add_option(
      "parse-conditional-restrictions",
      ValueSpec::bool_switch(),
      "Save conditional restrictions found during extraction to disk for use during contraction",
    )
    .add_option(
      "location-dependent-data",
      ValueSpec::list_of(ValueSpec::path()).composing(),
      "GeoJSON files with location-dependent data",
    )
    .add_option(
      "disable-location-cache",
      ValueSpec::bool_switch()
      .implicit_value(Bool(false))
      .default_value(Bool(true)),
      "Use internal nodes locations cache for location-dependent data lookups",
    )
    .add_option(
      "driving-side-index",
      ValueSpec::string().default_value(Str("on")),
      "Resolve driving side from way coordinates where the OSM tags and the profile do not answer: on (classify each way), auto (measure the extract's extent from its nodes and settle every way at once if it lies on one side, else classify each way), off",
    )
    .add_option(
      "dump-nbg-graph",
      ValueSpec::bool_switch().implicit_value(Bool(true)),
      "Dump raw node-based graph to *.osrm file for debug purposes.",
    )
    .add_option(
      "output,o",
      ValueSpec::path(),
      "Output base path for generated files (default: derived from input file name)",
    )
  let hidden = OptionsDescription::new(caption="Hidden options")
    .add_option(
      "input,i",
      ValueSpec::path(),
      "Input file in .osm, .osm.bz2 or .osm.pbf format",
    )
    .add_option(
      "generate-edge-lookup",
      ValueSpec::bool_switch(),
      "Not used anymore",
    )
  let parser = OptionsDescription::new()
    .add_group(common)
    .add_group(config)
    .add_group(hidden)
  let positional = PositionalOptions::new().add("input", 1)
  (
    parser,
    OptionsDescription::new(
      caption="extract <input.osm/.osm.bz2/.osm.pbf> [options]",
    )
    .add_group(common)
    .add_group(config),
    positional,
  )
}

///|
fn disabled_feature_datasets() -> ValueSpec {
  ValueSpec::list_of(ValueSpec::enum_value(["ROUTE_STEPS", "ROUTE_GEOMETRY"])).multitoken()
}

///|
fn sample_server_options(
  hardware_threads~ : Int64 = 4L,
  verbosity~ : String = "INFO",
) -> (OptionsDescription, PositionalOptions) {
  let threads = if hardware_threads < 1L { 1L } else { hardware_threads }
  let common = common_options(verbosity).add_option(
    "trial",
    ValueSpec::bool().implicit_value(Bool(true)),
    "Quit after initialization",
  )
  let config = OptionsDescription::new(caption="Configuration")
    .add_option(
      "ip,i",
      ValueSpec::string().default_value(Str("0.0.0.0")),
      "IP address",
    )
    .add_option(
      "port,p",
      ValueSpec::int().default_value(Int(5000L)),
      "TCP/IP port",
    )
    .add_option(
      "threads,t",
      ValueSpec::int().default_value(Int(threads)),
      "Number of threads to use",
    )
    .add_option(
      "keepalive-timeout,k",
      ValueSpec::short().default_value(Int(5L)),
      "Default keepalive-timeout. Default: 5 seconds.",
    )
    .add_option(
      "shared-memory,s",
      ValueSpec::bool().implicit_value(Bool(true)).default_value(Bool(false)),
      "Load data from shared memory",
    )
    .add_option(
      "memory_file",
      ValueSpec::path(),
      "DEPRECATED: Will behave the same as --mmap.",
    )
    .add_option(
      "mmap,m",
      ValueSpec::bool().implicit_value(Bool(true)).default_value(Bool(false)),
      "Map datafiles directly, do not use any additional memory.",
    )
    .add_option(
      "dataset-name",
      ValueSpec::string(),
      "Name of the shared memory dataset to connect to.",
    )
    .add_option(
      "algorithm,a",
      ValueSpec::enum_value(["CH", "MLD"]).default_value(Str("CH")),
      "Algorithm to use for the data. Can be CH, MLD.",
    )
    .add_option(
      "disable-feature-dataset",
      disabled_feature_datasets(),
      "Disables a feature dataset from being loaded into memory if not needed. Options: ROUTE_STEPS, ROUTE_GEOMETRY",
    )
    .add_option(
      "max-viaroute-size",
      ValueSpec::int().default_value(Int(500L)),
      "Max. locations supported in viaroute query",
    )
    .add_option(
      "max-trip-size",
      ValueSpec::int().default_value(Int(100L)),
      "Max. locations supported in trip query",
    )
    .add_option(
      "max-table-size",
      ValueSpec::int().default_value(Int(100L)),
      "Max. locations supported in distance table query",
    )
    .add_option(
      "max-matching-size",
      ValueSpec::int().default_value(Int(100L)),
      "Max. locations supported in map matching query",
    )
    .add_option(
      "max-nearest-size",
      ValueSpec::int().default_value(Int(100L)),
      "Max. results supported in nearest query",
    )
    .add_option(
      "max-nearest-locations",
      ValueSpec::int().default_value(Int(10L)),
      "Max. locations supported in nearest query",
    )
    .add_option(
      "max-alternatives",
      ValueSpec::int().default_value(Int(3L)),
      "Max. number of alternatives supported in the MLD route query",
    )
    .add_option(
      "max-matching-radius",
      ValueSpec::double_with_unlimited(-1.0).default_value(Double(-1.0)),
      "Max. radius size supported in map matching query. Default: unlimited.",
    )
    .add_option(
      "default-radius",
      ValueSpec::double_with_unlimited(-1.0).default_value(Double(-1.0)),
      "Default radius size for queries. Default: unlimited.",
    )
    .add_option(
      "max-header-size",
      ValueSpec::uint().default_value(UInt(0UL)),
      "Maximum size of the HTTP headers (including GET request line). Default: auto (based on maximum coordinates).",
    )
    .add_option(
      "max-request-body-size",
      ValueSpec::uint64().default_value(UInt(0UL)),
      "Maximum size in bytes of the HTTP request body (JSON POST requests). Default: auto (based on maximum coordinates).",
    )
  let hidden = OptionsDescription::new(caption="Hidden options").add_option(
    "base,b",
    ValueSpec::path(),
    "base path to .osrm file",
  )
  let options = OptionsDescription::new()
    .add_group(common)
    .add_group(config)
    .add_group(hidden)
  (options, PositionalOptions::new().add("base", 1))
}

///|
fn sample_partition_options(
  hardware_threads~ : UInt64 = 4UL,
) -> (OptionsDescription, PositionalOptions) {
  let sizes = ValueSpec::custom(fn(text) raise {
    let values : Array[Value] = []
    for item in text.split(",") {
      let number = @string.parse_uint64(item) catch {
        _ => raise @cli.InvalidArgument::InvalidArgument
      }
      values.push(UInt(number))
    }
    List(values)
  }).default_value(
    List([UInt(128UL), UInt(4096UL), UInt(65536UL), UInt(2097152UL)]),
    display="128,4096,65536,2097152",
  )
  let config = OptionsDescription::new(caption="Configuration")
    .add_option(
      "threads,t",
      ValueSpec::uint().default_value(UInt(hardware_threads)),
      "Number of threads to use",
    )
    .add_option(
      "balance",
      ValueSpec::double().default_value(Double(1.2)),
      "Balance for left and right side in single bisection",
    )
    .add_option(
      "boundary",
      ValueSpec::double().default_value(Double(0.25)),
      "Percentage of embedded nodes to contract as sources and sinks",
    )
    .add_option(
      "optimizing-cuts",
      ValueSpec::uint64().default_value(UInt(10UL)),
      "Number of cuts to use for optimizing a single bisection",
    )
    .add_option(
      "small-component-size",
      ValueSpec::uint64().default_value(UInt(1000UL)),
      "Size threshold for small components.",
    )
    .add_option(
      "max-cell-sizes", sizes, "Maximum cell sizes starting from the level 1. The first cell size value is a bisection termination criterion",
    )
    .add_option(
      "output,o",
      ValueSpec::path(),
      "Output base path for generated files (default: same as input)",
    )
  let hidden = OptionsDescription::new(caption="Hidden options").add_option(
    "input,i",
    ValueSpec::path(),
    "Input base file path",
  )
  (
    OptionsDescription::new()
    .add_group(common_options("INFO"))
    .add_group(config)
    .add_group(hidden),
    PositionalOptions::new().add("input", 1),
  )
}

///|
fn sample_store_options() -> (OptionsDescription, PositionalOptions) {
  let common = common_options("INFO")
    .add_flag("remove-locks,r", "Remove locks")
    .add_flag("spring-clean,s", "Spring-cleaning all shared memory regions")
  let config = OptionsDescription::new(caption="Configuration")
    .add_option(
      "max-wait",
      ValueSpec::int().default_value(Int(-1L)),
      "Maximum number of seconds to wait on a running data update before aquiring the lock by force.",
    )
    .add_option(
      "dataset-name",
      ValueSpec::string().default_value(Str("")),
      "Name of the dataset to load into memory. This allows having multiple datasets in memory at the same time.",
    )
    .add_option(
      "disable-feature-dataset",
      disabled_feature_datasets(),
      "Disables a feature dataset from being loaded into memory if not needed. Options: ROUTE_STEPS, ROUTE_GEOMETRY",
    )
    .add_option(
      "list",
      ValueSpec::bool().default_value(Bool(false)).implicit_value(Bool(true)),
      "List all datasets currently in memory",
    )
    .add_option(
      "list-blocks",
      ValueSpec::bool().default_value(Bool(false)).implicit_value(Bool(true)),
      "List all datasets currently in memory",
    )
    .add_option(
      "only-metric",
      ValueSpec::bool().default_value(Bool(false)).implicit_value(Bool(true)),
      "Only reload the metric data without updating the full dataset. This is an optimization for traffic updates.",
    )
  let hidden = OptionsDescription::new(caption="Hidden options").add_option(
    "base,b",
    ValueSpec::path(),
    "base path to .osrm file",
  )
  (
    OptionsDescription::new()
    .add_group(common)
    .add_group(config)
    .add_group(hidden),
    PositionalOptions::new().add("base", 1),
  )
}

///|
test "extract options and defaults" {
  let (options, _, positional) = sample_extractor_options()
  let vm = VariablesMap::new()
  parse_command_line(
    [
      "map.osm", "--profile", "car.lua", "--location-dependent-data", "one.geojson",
      "--location-dependent-data", "two.geojson",
    ],
    options,
    vm,
    positional~,
  )
  assert_true(vm.contains("version") == false)
  assert_true(vm.contains("profile"))
  assert_true(vm.defaulted("verbosity"))
  assert_eq(vm.get("profile").unwrap().as_string(), "car.lua")
  assert_eq(vm.count("profile"), 1)
  assert_eq(vm.count("input"), 1)
  assert_eq(vm.get("input").unwrap().as_string(), "map.osm")
  assert_eq(vm.get("location-dependent-data").unwrap().as_list().length(), 2)
  assert_eq(vm.get("disable-location-cache").unwrap().as_bool(), true)
  assert_true(vm.contains("disable-location-cache"))
  assert_true(vm.defaulted("disable-location-cache"))
  assert_eq(vm.get("verbosity").unwrap().as_string(), "INFO")
  assert_eq(vm.get("threads").unwrap().as_uint(), 4UL)
  assert_eq(vm.get("generate-edge-lookup").unwrap().as_bool(), false)
}

///|
test "extract positional and option order" {
  let (options, _, positional) = sample_extractor_options()
  let vm = VariablesMap::new()
  parse_command_line(
    ["--profile=car.lua", "input.osm", "-o=result file"],
    options,
    vm,
    positional~,
  )
  assert_eq(vm.get("input").unwrap().as_string(), "input.osm")
  assert_eq(vm.get("output").unwrap().as_string(), "result file")
  let after_separator = VariablesMap::new()
  parse_command_line(["--", "after.osm"], options, after_separator, positional~)
  assert_eq(after_separator.get("input").unwrap().as_string(), "after.osm")
}

///|
test "extract verbosity overrides the default and version needs no input" {
  let (options, _, positional) = sample_extractor_options()
  let values = VariablesMap::new()
  parse_command_line(
    ["--profile", "car.lua", "map.osm", "--verbosity", "NONE"],
    options,
    values,
    positional~,
  )
  assert_eq(values.get("verbosity").unwrap().as_string(), "NONE")
  assert_false(values.defaulted("verbosity"))
  assert_eq(values.get("profile").unwrap().as_string(), "car.lua")
  assert_eq(values.get("input").unwrap().as_string(), "map.osm")
  for version in ["-v", "--version"] {
    let flags = VariablesMap::new()
    parse_command_line([version], options, flags, positional~)
    assert_true(flags.contains("version"))
    assert_false(flags.defaulted("version"))
    assert_eq(flags.count("input"), 0)
  }
}

///|
test "short option forms and clustered flags" {
  let options = OptionsDescription::new()
    .add_flag("version,v", "version")
    .add_flag("help,h", "help")
    .add_option("profile,p", ValueSpec::string(), "profile")
  let vm = VariablesMap::new()
  parse_command_line(["-vh", "-pcar"], options, vm)
  assert_true(vm.contains("version"))
  assert_true(vm.contains("help"))
  assert_eq(vm.get("profile").unwrap().as_string(), "car")
  let equal_vm = VariablesMap::new()
  parse_command_line(["-p=bus"], options, equal_vm)
  assert_eq(equal_vm.get("profile").unwrap().as_string(), "bus")
  let long_vm = VariablesMap::new()
  parse_command_line(["--profile=truck"], options, long_vm)
  assert_eq(long_vm.get("profile").unwrap().as_string(), "truck")
}

///|
test "boolean options and unlimited doubles" {
  let (options, _) = sample_server_options()
  let vm = VariablesMap::new()
  parse_command_line(
    [
      "--shared-memory", "--dataset-name", "x", "-a", "MLD", "--mmap", "--disable-feature-dataset",
      "route_steps", "ROUTE_GEOMETRY", "--max-matching-radius", "unlimited",
    ],
    options,
    vm,
  )
  assert_eq(vm.get("shared-memory").unwrap().as_bool(), true)
  assert_eq(vm.get("dataset-name").unwrap().as_string(), "x")
  assert_eq(vm.get("algorithm").unwrap().as_string(), "MLD")
  assert_eq(
    vm.get("disable-feature-dataset").unwrap(),
    List([Str("ROUTE_STEPS"), Str("ROUTE_GEOMETRY")]),
  )
  assert_eq(vm.get("max-matching-radius").unwrap().as_double(), -1.0)
  let (false_switch, _, _) = sample_extractor_options()
  let switch_values = VariablesMap::new()
  parse_command_line(["--disable-location-cache"], false_switch, switch_values)
  assert_eq(
    switch_values.get("disable-location-cache").unwrap().as_bool(),
    false,
  )
  assert_true(!switch_values.defaulted("disable-location-cache"))
  let mmap_at_end = VariablesMap::new()
  parse_command_line(["--mmap"], options, mmap_at_end)
  assert_eq(mmap_at_end.get("mmap").unwrap().as_bool(), true)
}

///|
test "server option declarations cover routed values" {
  let (options, positional) = sample_server_options()
  let vm = VariablesMap::new()
  parse_command_line(
    ["base.osrm", "-p", "5001", "-i", "127.0.0.1", "-a", "ch", "--mmap"],
    options,
    vm,
    positional~,
  )
  assert_eq(vm.get("base").unwrap().as_string(), "base.osrm")
  assert_eq(vm.get("port").unwrap().as_int(), 5001L)
  assert_eq(vm.get("ip").unwrap().as_string(), "127.0.0.1")
  assert_eq(vm.get("algorithm").unwrap().as_string(), "CH")
  assert_eq(vm.get("keepalive-timeout").unwrap().as_int(), 5L)
  assert_eq(vm.get("mmap").unwrap().as_bool(), true)
  assert_eq(vm.get("threads").unwrap().as_int(), 4L)
}

///|
test "server routes accept shared and file datasets" {
  let (options, positional) = sample_server_options(
    hardware_threads=0L,
    verbosity="DEBUG",
  )
  let shared = VariablesMap::new()
  parse_command_line(
    [
      "--shared-memory", "--dataset-name", "x", "-p", "5001", "-i", "127.0.0.1",
      "-a", "MLD",
    ],
    options,
    shared,
    positional~,
  )
  assert_true(shared.get("shared-memory").unwrap().as_bool())
  assert_eq(shared.get("dataset-name").unwrap().as_string(), "x")
  assert_eq(shared.get("port").unwrap().as_int(), 5001L)
  assert_eq(shared.get("ip").unwrap().as_string(), "127.0.0.1")
  assert_eq(shared.get("algorithm").unwrap().as_string(), "MLD")
  assert_eq(shared.get("threads").unwrap().as_int(), 1L)
  assert_eq(shared.get("verbosity").unwrap().as_string(), "DEBUG")
  assert_eq(shared.get("max-table-size").unwrap().as_int(), 100L)
  assert_false(shared.contains("base"))
  let file = VariablesMap::new()
  parse_command_line(
    [
      "--dataset-name", "x", "base.osrm", "--disable-feature-dataset", "ROUTE_GEOMETRY",
    ],
    options,
    file,
    positional~,
  )
  assert_eq(file.get("dataset-name").unwrap().as_string(), "x")
  assert_eq(file.get("base").unwrap().as_string(), "base.osrm")
  assert_eq(
    file.get("disable-feature-dataset").unwrap(),
    List([Str("ROUTE_GEOMETRY")]),
  )
}

///|
test "partition and store descriptions parse path arguments" {
  let (partition_options, partition_positionals) = sample_partition_options()
  let partition_values = VariablesMap::new()
  parse_command_line(
    ["--max-cell-sizes", "4,64,16", "input.osrm"],
    partition_options,
    partition_values,
    positional=partition_positionals,
  )
  assert_eq(
    partition_values.get("max-cell-sizes").unwrap(),
    List([UInt(4UL), UInt(64UL), UInt(16UL)]),
  )
  assert_eq(partition_values.get("balance").unwrap().as_double(), 1.2)
  assert_eq(
    partition_values.get("small-component-size").unwrap().as_uint(),
    1000UL,
  )
  assert_eq(partition_values.get("verbosity").unwrap().as_string(), "INFO")
  assert_eq(
    error_text(
      partition_options,
      ["--max-cell-sizes", "4,6@4,16", "x.osrm"],
      positional=partition_positionals,
    ),
    "the argument ('4,6@4,16') for option '--max-cell-sizes' is invalid",
  )
  let (store_options, store_positionals) = sample_store_options()
  let store_values = VariablesMap::new()
  parse_command_line(
    ["base.osrm", "--list", "-rs", "--disable-feature-dataset", "route_steps"],
    store_options,
    store_values,
    positional=store_positionals,
  )
  assert_eq(store_values.get("base").unwrap().as_string(), "base.osrm")
  assert_eq(store_values.get("list").unwrap().as_bool(), true)
  assert_eq(store_values.get("max-wait").unwrap().as_int(), -1L)
  assert_true(store_values.contains("remove-locks"))
  assert_true(store_values.contains("spring-clean"))
  assert_eq(
    store_values.get("disable-feature-dataset").unwrap(),
    List([Str("ROUTE_STEPS")]),
  )
}

///|
test "invalid path value for empty positional argument" {
  let (options, positional) = sample_store_options()
  assert_eq(
    error_text(options, [""], positional~),
    "the argument for option '--base' is invalid",
  )
}

///|
test "unknown option text preserves spelling" {
  let (options, _, _) = sample_extractor_options()
  assert_eq(
    error_text(options, ["--fly-me-to-the-moon"]),
    "unrecognised option '--fly-me-to-the-moon'",
  )
}

///|
test "short aliases do not bypass long abbreviation rules" {
  let version = OptionsDescription::new().add_flag("version,v", "Show version")
  assert_eq(
    error_text(version, ["--v=extra"]),
    "the abbreviated option '--version' does not take any arguments",
  )
  let (extract, _, _) = sample_extractor_options()
  assert_eq(
    error_text(extract, ["--v"]),
    "option '--v' is ambiguous and matches '--version', '--verbosity'",
  )
  let short_only = OptionsDescription::new().add_flag("x", "Short flag")
  assert_eq(error_text(short_only, ["--x"]), "unrecognised option '--x'")
}

///|
test "implicit options consume empty arguments" {
  let (options, positional) = sample_server_options()
  assert_eq(
    error_text(options, ["--shared-memory", ""], positional~),
    "the argument for option '--shared-memory' is invalid. Valid choices are 'on|off', 'yes|no', '1|0' and 'true|false'",
  )
  let text_options = OptionsDescription::new().add_option(
    "label,l",
    ValueSpec::string().implicit_value(Str("implicit")),
    "Label",
  )
  let values = VariablesMap::new()
  parse_command_line(["-l", ""], text_options, values)
  assert_eq(values.get("label").unwrap().as_string(), "")
}

///|
test "composing scalar remains a single occurrence" {
  let options = OptionsDescription::new().add_option(
    "tag",
    ValueSpec::string().composing(),
    "Tag",
  )
  assert_eq(
    error_text(options, ["--tag", "a", "--tag", "b"]),
    "option '--tag' cannot be specified more than once",
  )
}

///|
test "short multitoken options consume their full argument list" {
  let options = OptionsDescription::new()
    .add_flag("version,v", "Show version")
    .add_option(
      "include,I",
      ValueSpec::list_of(ValueSpec::path()).multitoken(),
      "Paths",
    )
  for args in [["-I", "one", "two", "-v"], ["-vIone", "two"]] {
    let values = VariablesMap::new()
    parse_command_line(args, options, values)
    assert_true(values.contains("version"))
    assert_eq(values.get("include").unwrap(), List([Str("one"), Str("two")]))
  }
}

///|
test "ambiguous long option reports declaration order" {
  let options = OptionsDescription::new()
    .add_flag("alpha", "a")
    .add_flag("alpine", "b")
  assert_eq(
    error_text(options, ["--al"]),
    "option '--al' is ambiguous and matches '--alpha', '--alpine'",
  )
}

///|
test "long option exact spelling beats an abbreviation" {
  let options = OptionsDescription::new()
    .add_flag("alpha", "a")
    .add_flag("al", "short")
  let vm = VariablesMap::new()
  parse_command_line(["--al"], options, vm)
  assert_true(vm.contains("al"))
  let prefix_vm = VariablesMap::new()
  parse_command_line(["--alph"], options, prefix_vm)
  assert_true(prefix_vm.contains("alpha"))
}

///|
test "required and forbidden argument messages" {
  let value_option = OptionsDescription::new().add_option(
    "profile,p",
    ValueSpec::string(),
    "profile",
  )
  assert_eq(
    error_text(value_option, ["--profile"]),
    "the required argument for option '--profile' is missing",
  )
  let flag = OptionsDescription::new().add_flag("help,h", "help")
  assert_eq(
    error_text(flag, ["--help=yes"]),
    "the unabbreviated option '--help' does not take any arguments",
  )
  assert_eq(
    error_text(flag, ["--help="]),
    "the argument for option '--help' should follow immediately after the equal sign",
  )
}

///|
test "invalid values and duplicate scalar options" {
  let options = OptionsDescription::new().add_option(
    "port,p",
    ValueSpec::int(),
    "port",
  )
  assert_eq(
    error_text(options, ["--port", "bad"]),
    "the argument ('bad') for option '--port' is invalid",
  )
  assert_eq(
    error_text(options, ["--port=1", "--port=2"]),
    "option '--port' cannot be specified more than once",
  )
  let bool_option = OptionsDescription::new().add_option(
    "trial",
    ValueSpec::bool(),
    "trial",
  )
  assert_eq(
    error_text(bool_option, ["--trial", "perhaps"]),
    "the argument ('perhaps') for option '--trial' is invalid. Valid choices are 'on|off', 'yes|no', '1|0' and 'true|false'",
  )
}

///|
test "custom conversion maps its invalid marker" {
  let sizes = ValueSpec::custom(fn(text) raise {
    if text.contains("@") {
      invalid_argument()
    }
    Str(text)
  })
  let options = OptionsDescription::new().add_option(
    "max-cell-sizes", sizes, "sizes",
  )
  assert_eq(
    error_text(options, ["--max-cell-sizes", "4,6@4,16"]),
    "the argument ('4,6@4,16') for option '--max-cell-sizes' is invalid",
  )
}

///|
test "required option and too many positional messages" {
  let required_options = OptionsDescription::new().add_option(
    "config",
    ValueSpec::path().required(),
    "config",
  )
  let vm = VariablesMap::new()
  let required_message = try {
    notify(vm, required_options)
    ""
  } catch {
    CliError::_ as cli_error => cli_error.to_string()
    _ => "unexpected"
  }
  assert_eq(required_message, "the option '--config' is required but missing")
  let position_options = OptionsDescription::new().add_option(
    "input",
    ValueSpec::path(),
    "input",
  )
  let positionals = PositionalOptions::new().add("input", 1)
  assert_eq(
    error_text(position_options, ["one", "two"], positional=positionals),
    "too many positional options have been specified on the command line",
  )
}

///|
test "multitoken option errors" {
  let options = OptionsDescription::new().add_option(
    "disable-feature-dataset",
    ValueSpec::enum_value(["ROUTE_STEPS"]).multitoken(),
    "features",
  )
  assert_eq(
    error_text(options, ["--disable-feature-dataset"]),
    "option '--disable-feature-dataset' requires at least one argument",
  )
  let scalar = OptionsDescription::new().add_option(
    "profile",
    ValueSpec::string().multitoken(),
    "profile",
  )
  assert_eq(
    error_text(scalar, ["--profile", "one", "two"]),
    "option '--profile' only takes a single argument",
  )
}

///|
test "multitoken option accepts an attached first value" {
  let options = OptionsDescription::new().add_option(
    "disable-feature-dataset",
    ValueSpec::enum_value(["ROUTE_STEPS", "ROUTE_GEOMETRY"]).multitoken(),
    "features",
  )
  let vm = VariablesMap::new()
  parse_command_line(
    ["--disable-feature-dataset=route_steps", "ROUTE_GEOMETRY"],
    options,
    vm,
  )
  assert_eq(vm.get("disable-feature-dataset").unwrap().as_list().length(), 2)
}

///|
test "extract help follows fixed columns" {
  let (_, visible, _) = sample_extractor_options()
  let actual = visible.format_help()
  // The longest name is the 40-character profile entry, including leading spaces.
  // The 80-column width caps names at 39. Descriptions start after 40 spaces
  // and wrap within the remaining 40 characters. Thread defaults use four.
  let expected = [
    "extract <input.osm/.osm.bz2/.osm.pbf> [options]:", "Options:", "  -v [ --version ]                      Show version",
    "  -h [ --help ]                         Show this help message", "  --list-inputs                         List required and optional input file",
    "                                        extensions", "  -l [ --verbosity ] arg (=INFO)        Log verbosity level: NONE, ERROR,",
    "                                        WARNING, INFO, DEBUG", "", "Configuration:",
    "  -p [ --profile ] arg (=profiles/car.lua)", "                                        Path to LUA routing profile",
    "  -d [ --data_version ] arg (=)         Data version. Leave blank to avoid.",
    "                                        osmosis - to get timestamp from file",
    "  -t [ --threads ] arg (=4)             Number of threads to use", "  --small-component-size arg (=1000)    Number of nodes required before a",
    "                                        strongly-connected-componennt is", "                                        considered big (affects nearest neighbor",
    "                                        snapping)", "  --with-osm-metadata                   Use metadata during osm parsing (This",
    "                                        can affect the extraction performance).",
    "  --parse-conditional-restrictions      Save conditional restrictions found",
    "                                        during extraction to disk for use during",
    "                                        contraction", "  --location-dependent-data arg         GeoJSON files with location-dependent",
    "                                        data", "  --disable-location-cache              Use internal nodes locations cache for",
    "                                        location-dependent data lookups", "  --driving-side-index arg (=on)        Resolve driving side from way",
    "                                        coordinates where the OSM tags and the",
    "                                        profile do not answer: on (classify each",
    "                                        way), auto (measure the extract's extent",
    "                                        from its nodes and settle every way at",
    "                                        once if it lies on one side, else",
    "                                        classify each way), off", "  --dump-nbg-graph                      Dump raw node-based graph to *.osrm file",
    "                                        for debug purposes.", "  -o [ --output ] arg                   Output base path for generated files",
    "                                        (default: derived from input file name)",
    "",
  ].join("\n")
  assert_eq(actual, expected)
}

///|
test "help wraps descriptions at the shared description column" {
  let options = OptionsDescription::new(caption="Options").add_option(
    "a-name-that-is-intentionally-much-longer-than-the-normal-width",
    ValueSpec::string(),
    "A description with enough words to wrap after reaching the configured output width",
  )
  let help = options.format_help(width=60)
  // Width 60 caps the name column at 19, leaving 40 for the description.
  assert_eq(
    help,
    [
      "Options:", "  --a-name-that-is-intentionally-much-longer-than-the-normal-width arg",
      "                    A description with enough words to wrap", "                    after reaching the configured output",
      "                    width", "",
    ].join("\n"),
  )
}

///|
test "help preserves parent captions with direct entries and nested groups" {
  let options = OptionsDescription::new(caption="Usage")
    .add_flag("help,h", "Show help")
    .add_group(
      OptionsDescription::new(caption="Configuration").add_flag(
        "quiet,q", "Quiet mode",
      ),
    )
  assert_eq(
    options.format_help(),
    [
      "Usage:", "  -h [ --help ]         Show help", "", "Configuration:", "  -q [ --quiet ]        Quiet mode",
      "",
    ].join("\n"),
  )
  let nested = OptionsDescription::new(caption="Command").add_group(
    OptionsDescription::new(caption="Options").add_group(
      OptionsDescription::new(caption="Flags").add_flag("yes", "Confirm"),
    ),
  )
  assert_eq(
    nested.format_help(),
    "Command:\nOptions:\n\nFlags:\n  --yes                 Confirm\n",
  )
}
