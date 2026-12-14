// MoonRoute infrastructure, no OSRM source.

///|
pub fn[T] with_routing_worker_signals(
  _run : (() -> Int32) -> T raise?,
) -> T raise {
  raise @base.exception(
    "Routing worker processes are unavailable on this target",
  )
}

///|
pub fn prepare_routing_worker_async() -> Unit {
  ()
}

///|
pub fn fork_routing_worker() -> Int32 raise {
  raise @base.exception(
    "Routing worker processes are unavailable on this target",
  )
}

///|
pub fn signal_routing_worker(
  _pid : Int32,
  signal~ : Int32 = 0,
  force~ : Bool = false,
) -> Bool {
  ignore(signal)
  ignore(force)
  false
}

///|
pub fn wait_routing_worker(_pid : Int32, block~ : Bool = false) -> Int32? raise {
  ignore(block)
  raise @base.exception(
    "Routing worker processes are unavailable on this target",
  )
}

///|
pub fn RoutingWorkerStartup::new() -> RoutingWorkerStartup raise {
  raise @base.exception(
    "Routing worker processes are unavailable on this target",
  )
}

///|
pub fn RoutingWorkerStartup::close(_self : RoutingWorkerStartup) -> Unit {
  ()
}

///|
pub fn RoutingWorkerStartup::port(_self : RoutingWorkerStartup) -> Int32 {
  0
}

///|
pub fn RoutingWorkerStartup::ready_count(_self : RoutingWorkerStartup) -> Int32 {
  0
}

///|
pub fn RoutingWorkerStartup::publish(
  _self : RoutingWorkerStartup,
  _port : Int32,
) -> Unit {
  ()
}
