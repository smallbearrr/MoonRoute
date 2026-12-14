// MoonRoute infrastructure, no OSRM source.

///|
/// Installs termination handlers before forking. Each resulting process can
/// poll the supplied function for the signal it received.
pub fn[T] with_routing_worker_signals(
  run : (() -> Int32) -> T raise?,
) -> T raise {
  guard install_termination_handlers() else {
    raise @base.exception("Could not install termination signal handlers")
  }
  defer restore_termination_handlers()
  run(pending_termination_signal)
}

///|
/// Before starting an event loop, reserve SIGINT and SIGTERM for the
/// handlers installed by with_routing_worker_signals.
pub fn prepare_routing_worker_async() -> Unit {
  @signal.set_global_cancellation_signals([SIGHUP])
}

///|
extern "c" fn fork_routing_worker_ffi() -> Int32 = "moonroute_fork_routing_worker"

///|
/// Forks from a single-threaded caller on Linux. Returns zero in the child
/// and its PID in the parent. The kernel kills the child if the parent dies.
pub fn fork_routing_worker() -> Int32 raise {
  let pid = fork_routing_worker_ffi()
  guard pid >= 0 else { raise @base.exception("Could not fork routing worker") }
  pid
}

///|
extern "c" fn signal_routing_worker_ffi(
  pid : Int32,
  signal : Int32,
  force : Bool,
) -> Bool = "moonroute_signal_routing_worker"

///|
/// Signals an unreaped routing worker. Use the default for SIGTERM or
/// force to send SIGKILL.
pub fn signal_routing_worker(
  pid : Int32,
  signal~ : Int32 = routing_worker_term_signal(),
  force~ : Bool = false,
) -> Bool {
  signal_routing_worker_ffi(pid, signal, force)
}

///|
extern "c" fn routing_worker_term_signal() -> Int32 = "moonroute_routing_worker_term_signal"

///|
extern "c" fn wait_routing_worker_ffi(pid : Int32, block : Bool) -> Int32 = "moonroute_wait_routing_worker"

///|
/// Reaps a routing worker and reports its exit code or negative signal
/// number. With block=false, None means the worker is still running.
pub fn wait_routing_worker(pid : Int32, block~ : Bool = false) -> Int32? raise {
  match wait_routing_worker_ffi(pid, block) {
    2147483647 => None
    -2147483648 =>
      raise @base.exception("Could not reap routing worker \\{pid}")
    status => Some(status)
  }
}

///|
extern "c" fn routing_startup_map() -> Int64 = "moonroute_routing_startup_map"

///|
extern "c" fn routing_startup_unmap(address : Int64) = "moonroute_routing_startup_unmap"

///|
extern "c" fn routing_startup_read(address : Int64, count : Bool) -> Int32 = "moonroute_routing_startup_read"

///|
extern "c" fn routing_startup_publish(address : Int64, port : Int32) = "moonroute_routing_startup_publish"

///|
pub fn RoutingWorkerStartup::new() -> RoutingWorkerStartup raise {
  let address = routing_startup_map()
  guard address != 0L else {
    raise @base.exception("Could not allocate routing worker startup state")
  }
  { address, }
}

///|
pub fn RoutingWorkerStartup::close(self : RoutingWorkerStartup) -> Unit {
  if self.address != 0L {
    routing_startup_unmap(self.address)
    self.address = 0L
  }
}

///|
/// Zero until the parent has bound its listener.
pub fn RoutingWorkerStartup::port(self : RoutingWorkerStartup) -> Int32 {
  guard self.address != 0L else { return 0 }
  routing_startup_read(self.address, false)
}

///|
/// Number of children that have bound their own listeners.
pub fn RoutingWorkerStartup::ready_count(self : RoutingWorkerStartup) -> Int32 {
  guard self.address != 0L else { return 0 }
  routing_startup_read(self.address, true)
}

///|
/// Publish the actual bound port in the parent. Each child calls this with
/// zero after binding its own listener to increment the ready count.
pub fn RoutingWorkerStartup::publish(
  self : RoutingWorkerStartup,
  port : Int32,
) -> Unit {
  if self.address != 0L {
    routing_startup_publish(self.address, port)
  }
}
