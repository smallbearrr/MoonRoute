// MoonRoute infrastructure, no OSRM source.

///|
// Only the parent records elapsed wall time, including waits for the slowest
// participant. Each mark ends one phase and starts the next one.
priv struct ContractTimings {
  enabled : Bool
  worker_samples : Bool
  mut start : @bench.Timestamp
  elapsed : Map[String, Double]
  work : Map[String, Int64]
  mut rounds : Int32
  mut parallel_rounds : Int32
  sample : @ref.Ref[((String, Int32, Int32, Int64, Int64) -> Unit)?]
  mut label : String
}

///|
fn ContractTimings::new() -> ContractTimings {
  let enabled = @base.get_instance().get_level() == LogDebug
  {
    enabled,
    worker_samples: enabled &&
    @sys.fs_getenv("MOONROUTE_CONTRACT_WORKER_TIMINGS") == Some("1"),
    start: @bench.monotonic_clock_start(),
    elapsed: {},
    work: {},
    rounds: 0,
    parallel_rounds: 0,
    sample: @ref.Ref(None),
    label: "shared",
  }
}

///|
fn ContractTimings::record_worker(
  self : ContractTimings,
  stage : String,
  worker : Int32,
  nodes : Int32,
  arcs : Int64,
  us : Int64,
) -> Unit {
  if self.sample.val is Some(sample) {
    sample(stage, worker, nodes, arcs, us)
  }
  if self.worker_samples {
    @base.Log::new(LogDebug)
    .write(
      "contract worker \{self.label} round=\{self.rounds} stage=\{stage} worker=\{worker} nodes=\{nodes} arcs=\{arcs} wall_us=\{us}",
    )
    .flush()
  }
}

///|
fn ContractTimings::begin(self : ContractTimings) -> Unit {
  if self.enabled {
    self.start = @bench.monotonic_clock_start()
  }
}

///|
fn ContractTimings::mark(self : ContractTimings, stage : String) -> Unit {
  if self.enabled {
    self.add_elapsed(stage, @bench.monotonic_clock_end(self.start) / 1000.0)
    self.begin()
  }
}

///|
fn ContractTimings::add_elapsed(
  self : ContractTimings,
  stage : String,
  elapsed_ms : Double,
) -> Unit {
  if self.enabled {
    self.elapsed[stage] = self.elapsed.get(stage).unwrap_or(0.0) + elapsed_ms
  }
}

///|
fn ContractTimings::add_work(
  self : ContractTimings,
  stage : String,
  amount : Int64,
) -> Unit {
  if self.enabled {
    self.work[stage] = self.work.get(stage).unwrap_or(0L) + amount
  }
}

///|
// A worker accumulates locally and publishes one count per completed range.
fn ContractTimings::arc_counter(self : ContractTimings) -> @ref.Ref[Int64]? {
  if self.enabled {
    Some(@ref.Ref(0L))
  } else {
    None
  }
}

///|
fn ContractTimings::report(self : ContractTimings) -> Unit {
  if self.enabled {
    let log = @base.Log::new(LogDebug)
    log.write(
      "contract timing (ms) \{self.label} rounds=\{self.rounds} parallel=\{self.parallel_rounds}",
    )
    |> ignore
    for stage, ms in self.elapsed {
      log.write(" \{stage}=\{ms}") |> ignore
    }
    for stage, amount in self.work {
      log.write(" work_\{stage}=\{amount}") |> ignore
    }
    log.flush()
  }
}
