// MoonRoute infrastructure, no OSRM source.

///|
fn usage(command : String) -> String {
  let synopsis = match command {
    "gen" =>
      "gen --bbox WEST,SOUTH,EAST,NORTH --seed SEED --count COUNT --out FILE [--services LIST] [--profile NAME]"
    "run" => "run --data PATH --algorithm ch|mld --queries FILE --out FILE"
    "compare" =>
      "compare --queries FILE --reference FILE --candidate FILE --out-dir DIR [--abs-tol N] [--rel-tol N] [--coordinate-tol N] [--confidence-tol N]"
    _ => "<gen|run|compare> [options]"
  }
  "Usage: osrm-difftest " + synopsis
}

///|
fn report_error(
  command : String,
  message : String,
  write_error : (String) -> Unit,
  status~ : Int32 = 2,
) -> Int32 {
  let message = message
    .replace_all(old="\r", new=" ")
    .replace_all(old="\n", new=" ")
  write_error("Error: " + message)
  write_error(usage(command))
  status
}

///|
fn parse_run_options(args : Array[String]) -> @cli.VariablesMap raise {
  let options = @cli.OptionsDescription::new(caption="run options")
    .add_option(
      "data",
      @cli.ValueSpec::path().required(),
      "Prepared data base path",
    )
    .add_option(
      "algorithm",
      @cli.ValueSpec::string().required(),
      "Routing algorithm",
    )
    .add_option(
      "queries",
      @cli.ValueSpec::path().required(),
      "Input query JSONL",
    )
    .add_option("out", @cli.ValueSpec::path().required(), "Output JSONL")
  let values = @cli.VariablesMap::new()
  @cli.parse_command_line(args, options, values)
  @cli.notify(values, options)
  values
}

///|
async fn run_queries(
  data : String,
  algorithm : @osrm_api.Algorithm,
  query_path : String,
  output_path : String,
) -> Unit {
  let config = @osrm_api.EngineConfig::new()
  config.algorithm = algorithm
  config.use_shared_memory = false
  config.storage_config = @osrm_api.StorageConfig::from_path(data)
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
}

///|
async fn run_python_command(
  command : String,
  options : ArrayView[String],
  tool_path : String,
  write_error : (String) -> Unit,
) -> Int32 {
  if !@fs.exists(tool_path) {
    return report_error(
      command,
      "cannot find Python helper '\{tool_path}'. Run from the project root.",
      write_error,
      status=1,
    )
  }
  let python_args = [tool_path, command]
  // argparse needs an attached value for a comma-separated bbox starting with '-'.
  for index = 0; index < options.length(); {
    match options[index:] {
      ["--bbox", value, ..] if command == "gen" &&
        value.has_prefix("-") &&
        !value.has_prefix("--") &&
        value.contains(",") => {
        python_args.push("--bbox=" + value)
        continue index + 2
      }
      [option, ..] => python_args.push(option)
      [] => break
    }
    continue index + 1
  }
  let result = @process.run("python3", python_args[:], stderr=Collect)
  let stderr = @utf8.decode_lossy(result.stderr_binary()).trim().to_owned()
  if result.exit_code == 0 {
    if stderr != "" {
      write_error(stderr)
    }
    return 0
  }
  // argparse includes its own usage block before the error reason.
  let message = match stderr {
    "" => "Python helper exited with status \{result.exit_code}"
    _ if stderr.has_prefix("usage: ") =>
      match stderr.split_once(": error: ") {
        Some((_, reason)) => reason.to_owned()
        None => stderr
      }
    _ => stderr
  }
  report_error(command, message, write_error, status=result.exit_code)
}

///|
async fn run_difftest(
  args : ArrayView[String],
  write_error : (String) -> Unit,
  tool_path~ : String = "scripts/difftest/tool.py",
) -> Int32 {
  guard args is [command, .. options] else {
    return report_error("", "a subcommand is required", write_error)
  }
  try {
    match command {
      "gen" | "compare" =>
        run_python_command(command, options, tool_path, write_error)
      "run" => {
        let values = parse_run_options(options.to_owned())
        let algorithm : @osrm_api.Algorithm = match
          values.get("algorithm").unwrap().as_string() {
          "ch" => CH
          "mld" => MLD
          value =>
            return report_error(
              command,
              "invalid value '\{value}' for '--algorithm' (expected ch or mld)",
              write_error,
            )
        }
        run_queries(
          values.get("data").unwrap().as_string(),
          algorithm,
          values.get("queries").unwrap().as_string(),
          values.get("out").unwrap().as_string(),
        )
        0
      }
      _ => report_error(command, "unknown subcommand '\{command}'", write_error)
    }
  } catch {
    @cli.CliError(_, _, _, message) =>
      report_error(command, message, write_error)
    @base.Exception(message) =>
      report_error(command, message, write_error, status=1)
    error => report_error(command, "\{error}", write_error, status=1)
  }
}

///|
async fn main {
  let args = @env.args()
  @env.exit(run_difftest(args[1:], message => eprintln(message)))
}
