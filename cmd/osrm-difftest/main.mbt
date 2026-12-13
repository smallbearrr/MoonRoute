// MoonRoute infrastructure, no OSRM source.

///|
fn argument_value(args : Array[String], option : String) -> String? {
  for index, item in args {
    if item == option && index + 1 < args.length() {
      return Some(args[index + 1])
    }
    if item.has_prefix(option + "=") {
      return Some(item[option.length() + 1:].to_owned())
    }
  }
  None
}

///|
fn validate_command_options(
  command : String,
  args : Array[String],
) -> Unit raise {
  let mut options = @cli.OptionsDescription::new(caption=command + " options")
  if command == "gen" {
    options = options.add_option(
      "bbox",
      @cli.ValueSpec::string().required(),
      "Coordinate bounds",
    )
    options = options.add_option(
      "seed",
      @cli.ValueSpec::int64().required(),
      "Deterministic seed",
    )
    options = options.add_option(
      "count",
      @cli.ValueSpec::int().required(),
      "Query count",
    )
    options = options.add_option(
      "services",
      @cli.ValueSpec::string(),
      "Services",
    )
    options = options.add_option("profile", @cli.ValueSpec::string(), "Profile")
    options = options.add_option(
      "out",
      @cli.ValueSpec::path().required(),
      "Output JSONL",
    )
  } else if command == "run" {
    options = options.add_option(
      "data",
      @cli.ValueSpec::path().required(),
      "Prepared data base path",
    )
    options = options.add_option(
      "algorithm",
      @cli.ValueSpec::string().required(),
      "Routing algorithm",
    )
    options = options.add_option(
      "queries",
      @cli.ValueSpec::path().required(),
      "Input query JSONL",
    )
    options = options.add_option(
      "out",
      @cli.ValueSpec::path().required(),
      "Output JSONL",
    )
  } else {
    options = options.add_option(
      "queries",
      @cli.ValueSpec::path().required(),
      "Input query JSONL",
    )
    options = options.add_option(
      "reference",
      @cli.ValueSpec::path().required(),
      "Reference JSONL",
    )
    options = options.add_option(
      "candidate",
      @cli.ValueSpec::path().required(),
      "Candidate JSONL",
    )
    options = options.add_option(
      "out-dir",
      @cli.ValueSpec::path().required(),
      "Report directory",
    )
    options = options.add_option(
      "abs-tol",
      @cli.ValueSpec::double(),
      "Absolute tolerance",
    )
    options = options.add_option(
      "rel-tol",
      @cli.ValueSpec::double(),
      "Relative tolerance",
    )
    options = options.add_option(
      "coordinate-tol",
      @cli.ValueSpec::double(),
      "Coordinate tolerance",
    )
    options = options.add_option(
      "confidence-tol",
      @cli.ValueSpec::double(),
      "Confidence tolerance",
    )
  }
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(
    args,
    options,
    positional=@cli.PositionalOptions::new(),
    values,
  )
}

///|
async fn run_queries(args : Array[String]) -> Int32 {
  let data = argument_value(args, "--data").unwrap_or("")
  let algorithm = argument_value(args, "--algorithm").unwrap_or("ch")
  let query_path = argument_value(args, "--queries").unwrap_or("")
  let output_path = argument_value(args, "--out").unwrap_or("")
  if data == "" ||
    query_path == "" ||
    output_path == "" ||
    (algorithm != "ch" && algorithm != "mld") {
    return 2
  }
  let config = @osrm_api.EngineConfig::new()
  config.algorithm = if algorithm == "mld" {
    @osrm_api.Algorithm::MLD
  } else {
    @osrm_api.Algorithm::CH
  }
  config.storage_config = @osrm_api.StorageConfig::from_path(data)
  if !config.is_valid() {
    return 2
  }
  let handler = @server.ServiceHandler::new(config)
  defer (handler.close() catch { _ => () })
  let input = @fs.read_text(query_path)
  let output = StringBuilder()
  for line in input.split("\n") {
    if line.trim().is_empty() {
      continue
    }
    let query = @core_json.parse(line) catch { _ => continue }
    guard query is Object(fields) else { continue }
    let identity = match fields.get("id") {
      Some(String(value)) => value
      _ => continue
    }
    let url_text = match fields.get("url") {
      Some(String(value)) => value
      _ => continue
    }
    let response = @ref.Ref(@engine_api.JsonObject({ values: {}, }))
    let status = match @server.parseURL(url_text) {
      Some(url) => handler.run_query(url, response)
      None => @base.Status::Error
    }
    let (response_body, raw) : (@json.Value, Bool) = match response.val {
      @engine_api.JsonObject(object) => (Object(object), false)
      @engine_api.String(bytes) =>
        (String({ value: @utf8.decode_lossy(bytes), }), true)
      @engine_api.FlatBufferBuilder(builder) =>
        (String({ value: @utf8.decode_lossy(builder.finished_bytes()), }), true)
    }
    let values = Map([
      ("id", @json.String({ value: identity, })),
      (
        "status",
        @json.Number({
          value: if status is @base.Status::Ok {
            200.0
          } else {
            400.0
          },
        }),
      ),
      ("body", response_body),
    ])
    if raw {
      values["raw"] = True(@json.True::{ })
    }
    let row : @json.Object = { values, }
    let rendered = @buffer.Buffer()
    @json.render_bytes(rendered, row)
    output.write_string(@utf8.decode_lossy(rendered.to_bytes()))
    output.write_char('\n')
  }
  @fs.write_text(output_path, output.to_string())
  0
}

///|
async fn main {
  let args = @env.args()
  if args.length() < 2 {
    @env.exit(2)
  }
  let options = @cli.OptionsDescription::new()
  let positional = @cli.PositionalOptions::new().add("command", 1)
  let variables = @cli.VariablesMap::new()
  @cli.parse_command_line([args[1]], options, positional~, variables) catch {
    _ => @env.exit(2)
  }
  let command = match variables.get("command") {
    Some(value) => value.as_string()
    None => @env.exit(2)
  }
  if command == "run" {
    validate_command_options(command, args[2:].to_owned()) catch {
      _ => @env.exit(2)
    }
    let status = run_queries(args[2:].to_owned()) catch { _ => 1 }
    if status != 0 {
      @env.exit(status)
    }
  } else if command == "gen" || command == "compare" {
    validate_command_options(command, args[2:].to_owned()) catch {
      _ => @env.exit(2)
    }
    let python_args = ["scripts/difftest/tool.py", ..args[1:]]
    let result = @process.run("python3", python_args)
    if result.exit_code != 0 {
      @env.exit(result.exit_code)
    }
  } else {
    @env.exit(2)
  }
}
