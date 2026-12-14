// MoonRoute infrastructure, no OSRM source.

///|
fn prepare_routing_test_dataset(directory : String) -> Unit raise {
  let input = directory + "/map.osm.pbf"
  let extraction = @extractor_main.ExtractorConfig::new()
  extraction.input_path = "src/osrm_extract/testdata/monaco.osm.pbf"
  extraction.profile_path = "profiles/car.lua"
  extraction.use_default_output_names(input)
  @osrm_extract.extract(extraction)
  let contraction = @contract.ContractorConfig::new()
  contraction.use_default_output_names(input)
  contraction.requested_num_threads = 1U
  @osrm_contract.contract(contraction)
}

///|
test "routing process selection keeps trial and datastore runs single-process" {
  let (_, defaults) = generate_server_program_options([
    "osrm-routed", "map.osrm",
  ])
  guard defaults is Some(defaults) else { fail("Expected routing options") }
  assert_eq(
    defaults.requested_threads,
    @platform.hardware_concurrency().max(1U).reinterpret_as_int(),
  )
  for
    args in [
      ["osrm-routed", "map.osrm", "-t", "1"],
      ["osrm-routed", "map.osrm", "--trial", "--threads", "4"],
      ["osrm-routed", "-s", "--threads", "4"],
    ] {
    let (_, options) = generate_server_program_options(args)
    guard options is Some(options) else { fail("Expected routing options") }
    assert_eq(routing_worker_count(options), 1)
  }
}

///|
fn start_routed_test_process(
  base : String,
  trace : String,
  workers : Int32,
) -> Int32 raise {
  let pid = @sys.fork_routing_worker()
  if pid == 0 {
    let status = run_routed_test_process(base, trace, workers) catch {
      error => {
        log_error(error.to_string())
        1
      }
    }
    @env.exit(status)
  }
  pid
}

///|
fn run_routed_test_process(
  base : String,
  trace : String,
  workers : Int32,
) -> Int32 raise {
  @env.unset_env_var("SIGNAL_PARENT_WHEN_READY")
  let fd = @sys.fileio_open(trace, true, true, true, true, false)
  defer (@sys.fileio_close(fd) catch { error => log_error(error.to_string()) })
  let record = (line : String) => {
    let bytes = @utf8.encode(line)
    let length = bytes.length().to_int64()
    assert_eq(@sys.fileio_write(fd, bytes, length), length) catch {
      error => log_error(error.to_string())
    }
  }
  routed_exit_status(
    [
      "osrm-routed",
      base,
      "--ip",
      "127.0.0.1",
      "--port",
      "0",
      "--threads",
      workers.to_string(),
    ],
    observer={
      ready: address => record("ready \{address}\n"),
      worker_reaped: (pid, status) => record("reaped \{pid} \{status}\n"),
    },
  )
}

///|
async fn routing_test_address(trace : String) -> @socket.Addr {
  for ;; {
    if @fs.exists(trace) &&
      @fs.read_text(trace).split_once("\n") is Some((line, _)) {
      guard line.strip_prefix("ready ") is Some(address) else {
        fail("Expected listener readiness as the first event")
      }
      return @socket.Addr::parse(address.to_owned())
    }
    @async.sleep(10)
  }
}

///|
async fn test_route_request(address : @socket.Addr) -> String {
  let client = @socket.Tcp::connect(address)
  defer client.close()
  client.write(
    b"GET /route/v1/driving/7.411475,43.743141;7.435074,43.737775?overview=false HTTP/1.0\r\nConnection: close\r\n\r\n",
  )
  let response = client.read_all().text()
  assert_true(response.has_prefix("HTTP/1.1 200 OK\r\n"))
  guard response.split_once("\r\n\r\n") is Some((_, body)) else {
    fail("Expected a route response body")
  }
  body.to_owned()
}

///|
async fn routing_test_children(pid : Int32) -> Array[Int32] {
  let text = @fs.read_text("/proc/\{pid}/task/\{pid}/children")
  let children : Array[Int32] = []
  for child in text.trim().split(" ") {
    if !child.is_empty() {
      children.push(@string.parse_int(child))
    }
  }
  children
}

///|
async fn routing_test_wait(pid : Int32) -> Int32 {
  for ;; {
    if @sys.wait_routing_worker(pid) is Some(status) {
      return status
    }
    @async.sleep(25)
  }
}

///|
fn cleanup_routed_test_process(pid : Int32, reaped : Ref[Bool]) -> Unit {
  if !reaped.val {
    ignore(@sys.signal_routing_worker(pid, force=true))
    ignore(@sys.wait_routing_worker(pid, block=true)) catch {
      _ => ()
    }
  }
}

///|
const TEST_SIGSTOP = 19

///|
const TEST_SIGCONT = 18

///|
async fn wait_routing_test_stopped(pid : Int32) -> Unit {
  while !@fs.read_text("/proc/\{pid}/status").contains("State:\tT") {
    @async.sleep(10)
  }
}

///|
async fn assert_routed_child_serves(
  parent : Int32,
  address : @socket.Addr,
  expected : String,
) -> Unit {
  assert_true(@sys.signal_routing_worker(parent, signal=TEST_SIGSTOP))
  defer ignore(@sys.signal_routing_worker(parent, signal=TEST_SIGCONT))
  wait_routing_test_stopped(parent)
  @async.with_task_group(group => {
    let child_answered = Ref(false)
    for _ in 0..<64 {
      group.spawn_bg(() => {
        assert_eq(test_route_request(address), expected)
        child_answered.val = true
      })
    }
    // A complete response while the supervisor is stopped came from a child.
    // Resume the supervisor so its connections can also finish.
    while !child_answered.val {
      @async.sleep(10)
    }
    assert_true(@sys.signal_routing_worker(parent, signal=TEST_SIGCONT))
  })
}

///|
async fn assert_routed_term_pending(child : Int32) -> Unit {
  // A stopped worker cannot handle TERM yet. Check that it arrived while
  // its parent is still waiting, before allowing the worker to exit.
  for ;; {
    let pending = @fs.read_lines("/proc/\{child}/status")
      .iter()
      .any(line => {
        guard line.strip_prefix("ShdPnd:\t") is Some(bits) else { return false }
        let mask = @string.parse_uint64(bits.trim(), radix=16) catch {
          _ => 0UL
        }
        (mask & 0x4000UL) != 0UL
      })
    if pending {
      return
    }
    @async.sleep(10)
  }
}

///|
async fn assert_routed_forwards_term(
  parent : Int32,
  children : Array[Int32],
) -> Unit {
  defer (for child in children {
    ignore(@sys.signal_routing_worker(child, signal=TEST_SIGCONT))
  })
  for child in children {
    assert_true(@sys.signal_routing_worker(child, signal=TEST_SIGSTOP))
    wait_routing_test_stopped(child)
  }
  assert_true(@sys.signal_routing_worker(parent))
  for child in children {
    assert_routed_term_pending(child)
  }
  assert_false(@fs.read_text("/proc/\{parent}/status").contains("State:\tZ"))
}

///|
test "routed workers match single-process queries and forward SIGTERM before reaping" {
  guard @sys.operating_system() == 1 else { return }
  let directory = "cmd/osrm-routed/.test-workers-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let base = directory + "/map.osrm"
  let single_trace = directory + "/single"
  let multi_trace = directory + "/multi"
  let crash_trace = directory + "/crash"
  defer {
    for trace in [single_trace, multi_trace, crash_trace] {
      @sys.fileio_remove(trace) catch {
        _ => ()
      }
    }
    remove_snapping_test_files(base)
    ignore(@sys.fs_rmdir(directory))
  }
  prepare_routing_test_dataset(directory)

  let expected = Ref("")
  let single = start_routed_test_process(base, single_trace, 1)
  let single_reaped = Ref(false)
  defer cleanup_routed_test_process(single, single_reaped)
  ignore(
    run_routed_io(() => {
      @async.with_timeout(10000, () => {
        let address = routing_test_address(single_trace)
        expected.val = test_route_request(address)
        assert_true(expected.val.contains("\"code\":\"Ok\""))
        assert_eq(routing_test_children(single), [])
        assert_true(@sys.signal_routing_worker(single))
        let status = routing_test_wait(single)
        single_reaped.val = true
        assert_eq(status, 0)
        0
      })
    }),
  )

  let multi = start_routed_test_process(base, multi_trace, 3)
  let multi_reaped = Ref(false)
  defer cleanup_routed_test_process(multi, multi_reaped)
  ignore(
    run_routed_io(() => {
      @async.with_timeout(10000, () => {
        let address = routing_test_address(multi_trace)
        let children = routing_test_children(multi)
        assert_eq(children.length(), 2)
        assert_routed_child_serves(multi, address, expected.val)
        assert_routed_forwards_term(multi, children)
        let status = routing_test_wait(multi)
        multi_reaped.val = true
        for pid in children {
          assert_eq(@sys.fs_path_status("/proc/\{pid}"), -2)
        }
        assert_eq(status, 0)
        // The supervisor records waitpid results. An adopted or SIGKILLed
        // worker cannot produce a successful reap entry here.
        let events = @fs.read_lines(multi_trace)
        assert_eq(events.length(), children.length() + 1)
        for pid in children {
          assert_true(events.contains("reaped \{pid} 0"))
        }
        0
      })
    }),
  )

  let crash_run = start_routed_test_process(base, crash_trace, 3)
  let crash_run_reaped = Ref(false)
  defer cleanup_routed_test_process(crash_run, crash_run_reaped)
  ignore(
    run_routed_io(() => {
      @async.with_timeout(10000, () => {
        let address = routing_test_address(crash_trace)
        assert_eq(test_route_request(address), expected.val)
        let children = routing_test_children(crash_run)
        assert_eq(children.length(), 2)
        assert_true(@sys.signal_routing_worker(children[0], force=true))
        let status = routing_test_wait(crash_run)
        crash_run_reaped.val = true
        assert_eq(status, 1)
        for pid in children {
          assert_false(@fs.exists("/proc/\{pid}/status"))
        }
        0
      })
    }),
  )
}
