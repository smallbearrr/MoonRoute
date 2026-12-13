// MoonRoute infrastructure, no OSRM source.

///|
async fn make_test_directory(name : String) -> String {
  let directory = "cmd/osrm-difftest/.test-\{name}-\{@sys.shm_process_id()}"
  @fs.mkdir(directory)
  directory
}

///|
async test "gen creates the requested query rows" {
  let directory = make_test_directory("gen")
  defer @fs.remove(directory, recursive=true)
  let output = directory + "/queries.jsonl"
  let errors : Array[String] = []
  let status = run_difftest(
    [
      "gen", "--bbox", "-122.5,37.7,-122.4,37.8", "--seed", "1", "--count", "2",
      "--services", "route", "--out", output,
    ],
    message => errors.push(message),
  )
  assert_eq(errors, [])
  assert_eq(status, 0)
  let rows = @fs.read_text(output).trim_end(chars="\n").split("\n").collect()
  assert_eq(rows.length(), 2)
  for index, row in rows {
    guard @core_json.parse(row) is Object(fields) else {
      fail("expected a query object")
    }
    assert_eq(fields.get("id"), Some(Json::string("route-00000\{index + 1}")))
    guard fields.get("url") is Some(String(url)) else {
      fail("expected a query URL")
    }
    assert_true(url.has_prefix("/route/v1/driving/-122."))
  }
}

///|
async test "run reads queries against the prepared dataset" {
  let directory = make_test_directory("run")
  defer @fs.remove(directory, recursive=true)
  let input = directory + "/map.osm"
  let map =
    #|<osm version="0.6">
    #|  <node id="1" lat="43.748" lon="7.437"/>
    #|  <node id="2" lat="43.748" lon="7.438"/>
    #|  <node id="3" lat="43.749" lon="7.438"/>
    #|  <way id="10">
    #|    <nd ref="1"/><nd ref="2"/><nd ref="3"/>
    #|    <tag k="highway" v="residential"/>
    #|  </way>
    #|</osm>
  @fs.write_text(input, map)
  let extraction = @extractor_main.ExtractorConfig::new()
  extraction.input_path = input
  extraction.profile_path = "profiles/car.lua"
  extraction.use_default_output_names(input)
  @osrm_extract.extract(extraction)
  let contraction = @contract.ContractorConfig::new()
  contraction.use_default_output_names(input)
  contraction.requested_num_threads = 1U
  @osrm_contract.contract(contraction)
  let queries = directory + "/queries.jsonl"
  @fs.write_text(
    queries,
    (
      #|{"id":"nearest-1","url":"/nearest/v1/driving/7.437,43.748"}
    ),
  )
  let output = directory + "/results.jsonl"
  let errors : Array[String] = []
  let status = run_difftest(
    [
      "run",
      "--dat",
      directory + "/map.osrm",
      "--algorithm=ch",
      "--queries",
      queries,
      "--out=" + output,
    ],
    message => errors.push(message),
  )
  assert_eq(errors, [])
  assert_eq(status, 0)
  guard @core_json.parse(@fs.read_text(output)) is Object(fields) else {
    fail("expected a result object")
  }
  assert_eq(fields.get("id"), Some(Json::string("nearest-1")))
  assert_true(fields.get("status") is Some(Number(200.0, ..)))
  guard fields.get("body") is Some(Object(body)) else {
    fail("expected a response body")
  }
  assert_eq(body.get("code"), Some(Json::string("Ok")))
}

///|
async test "compare produces report files" {
  let directory = make_test_directory("compare")
  defer @fs.remove(directory, recursive=true)
  let queries = directory + "/queries.jsonl"
  let responses = directory + "/responses.jsonl"
  let output = directory + "/report"
  @fs.write_text(queries, "")
  @fs.write_text(responses, "")
  let errors : Array[String] = []
  let status = run_difftest(
    [
      "compare", "--queries", queries, "--reference", responses, "--candidate", responses,
      "--out-dir", output,
    ],
    message => errors.push(message),
  )
  assert_eq(errors, [])
  assert_eq(status, 0)
  assert_true(@fs.exists(output + "/report.json"))
  assert_true(@fs.exists(output + "/report.html"))
}

///|
async test "a missing or unknown subcommand reports an error and usage" {
  for
    (args, reason) in [
      ([], "a subcommand is required"),
      (["unknown"], "unknown subcommand 'unknown'"),
    ] {
    let errors : Array[String] = []
    assert_eq(run_difftest(args[:], message => errors.push(message)), 2)
    assert_eq(errors, [
      "Error: " + reason,
      "Usage: osrm-difftest <gen|run|compare> [options]",
    ])
  }
}

///|
async test "run reports missing required options and unknown options" {
  for
    (args, reason) in [
      (["run"], "the option '--data' is required but missing"),
      (["run", "--bogus"], "unrecognised option '--bogus'"),
      (
        [
          "run", "--data", "map.osrm", "--algorithm", "bad", "--queries", "in", "--out",
          "out",
        ],
        "invalid value 'bad' for '--algorithm' (expected ch or mld)",
      ),
    ] {
    let errors : Array[String] = []
    assert_eq(run_difftest(args[:], message => errors.push(message)), 2)
    assert_eq(errors, [
      "Error: " + reason,
      "Usage: osrm-difftest run --data PATH --algorithm ch|mld --queries FILE --out FILE",
    ])
  }
}

///|
async test "gen reports Python argument errors with command usage" {
  let directory = make_test_directory("gen-errors")
  defer @fs.remove(directory, recursive=true)
  let errors : Array[String] = []
  assert_eq(
    run_difftest(["gen", "--bbox", "0,0,1,1", "--seed", "1", "--count", "2"], message => {
      errors.push(message)
    }),
    2,
  )
  assert_eq(errors.length(), 2)
  assert_eq(errors[0], "Error: the following arguments are required: --out")
  assert_true(errors[1].has_prefix("Usage: osrm-difftest gen "))

  errors.clear()
  assert_eq(
    run_difftest(
      [
        "gen",
        "--bbox",
        "0,0,1,1",
        "--seed",
        "1",
        "--count",
        "-2",
        "--out",
        directory + "/queries.jsonl",
      ],
      message => errors.push(message),
    ),
    2,
  )
  assert_eq(errors.length(), 2)
  assert_eq(errors[0], "Error: count must be non-negative")
  assert_true(errors[1].has_prefix("Usage: osrm-difftest gen "))
}

///|
async test "gen and compare report a missing Python helper" {
  let directory = make_test_directory("helper")
  defer @fs.remove(directory, recursive=true)
  let tool_path = directory + "/tool.py"
  for command in ["gen", "compare"] {
    let errors : Array[String] = []
    assert_eq(
      run_difftest([command], message => errors.push(message), tool_path~),
      1,
    )
    assert_eq(errors.length(), 2)
    assert_eq(
      errors[0],
      "Error: cannot find Python helper '\{tool_path}'. Run from the project root.",
    )
    assert_true(errors[1].has_prefix("Usage: osrm-difftest \{command} "))
  }
}
