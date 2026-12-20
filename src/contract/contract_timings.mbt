// MoonRoute infrastructure, no OSRM source.

///|
// Only the parent records elapsed wall time, including waits for the slowest
// participant. Each mark ends one phase and starts the next one.
priv struct ContractTimings {
  enabled : Bool
  mut start : @bench.Timestamp
  elapsed : Map[String, Double]
  mut rounds : Int32
  mut parallel_rounds : Int32
}

///|
fn ContractTimings::new() -> ContractTimings {
  {
    enabled: @base.get_instance().get_level() == LogDebug,
    start: @bench.monotonic_clock_start(),
    elapsed: {},
    rounds: 0,
    parallel_rounds: 0,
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
fn ContractTimings::report(self : ContractTimings) -> Unit {
  if self.enabled {
    let log = @base.Log::new(LogDebug)
    log.write(
      "contract timing (ms) rounds=\{self.rounds} parallel=\{self.parallel_rounds}",
    )
    |> ignore
    for stage, ms in self.elapsed {
      log.write(" \{stage}=\{ms}") |> ignore
    }
    log.flush()
  }
}
