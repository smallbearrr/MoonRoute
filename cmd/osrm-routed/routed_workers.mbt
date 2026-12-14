// MoonRoute infrastructure, no OSRM source.

///|
fn routing_worker_count(options : RoutedOptions) -> Int32 {
  if options.trial || options.requested_threads <= 1 {
    return 1
  }
  if options.config.use_shared_memory {
    log_warning(
      "Using one routing process to preserve shared-memory dataset updates",
    )
    return 1
  }
  if !(@sys.fileio_platform() is Linux) {
    log_warning("Using one routing process on this platform")
    return 1
  }
  options.requested_threads
}

///|
fn run_routed_io(
  run : async () -> Int32,
  worker_signals~ : Bool = false,
) -> Int32 raise {
  let result : Ref[Result[Int32, Error]] = Ref(Ok(0))
  let entry = async fn() {
    result.val = Ok(run()) catch { error => Err(error) }
  }
  if worker_signals {
    @sys.prepare_routing_worker_async()
  }
  @async.run_async_main(entry)
  match result.val {
    Ok(status) => status
    Err(error) => raise error
  }
}

///|
fn run_routed_workers(options : RoutedOptions, count : Int32) -> Int32 raise {
  @sys.with_routing_worker_signals(pending_signal => {
    let service_handler = @server.ServiceHandler::new(options.config)
    let mut closed = false
    defer (if !closed {
      service_handler.close() catch {
        error => log_error(error.to_string())
      }
    })
    let status = fork_and_serve(options, service_handler, count, pending_signal)
    log_info("freeing objects")
    service_handler.close()
    closed = true
    log_info("shutdown completed")
    status
  })
}

///|
fn fork_and_serve(
  options : RoutedOptions,
  service_handler : @server.ServiceHandler,
  count : Int32,
  pending_signal : () -> Int32,
) -> Int32 raise {
  let startup = @sys.RoutingWorkerStartup::new()
  defer startup.close()
  let children : Array[Int32] = []
  let forwarded = Ref(false)
  // The child inherits the PID list, but only the parent owns those PIDs.
  let is_child = Ref(false)
  defer (if !is_child.val {
    stop_routing_workers(
      children,
      forwarded.val,
      options.observer.worker_reaped,
    )
  })
  log_info("Starting \{count} worker processes")
  for _ in 1..<count {
    let signal = pending_signal()
    if signal != 0 {
      forward_routing_signal(children, signal)
      forwarded.val = true
      return 0
    }
    let pid = @sys.fork_routing_worker()
    if pid == 0 {
      is_child.val = true
      return run_routed_io(
        () => {
          serve_routing_child(options, service_handler, startup, pending_signal)
        },
        worker_signals=true,
      )
    }
    children.push(pid)
  }
  run_routed_io(
    () => {
      serve_routing_parent(
        options, service_handler, startup, children, pending_signal, forwarded,
      )
    },
    worker_signals=true,
  )
}

///|
async fn serve_routing_child(
  options : RoutedOptions,
  service_handler : @server.ServiceHandler,
  startup : @sys.RoutingWorkerStartup,
  pending_signal : () -> Int32,
) -> Int32 {
  while startup.port() == 0 {
    if pending_signal() != 0 {
      return 0
    }
    @async.sleep(10)
  }
  let options = { ..options, ip_port: startup.port(), }
  start_server(
    options,
    service_handler,
    () => {
      while pending_signal() == 0 {
        @async.sleep(25)
      }
      pending_signal()
    },
    on_listening=_ => {
      startup.publish(0)
      true
    },
    child=true,
  )
  0
}

///|
async fn serve_routing_parent(
  options : RoutedOptions,
  service_handler : @server.ServiceHandler,
  startup : @sys.RoutingWorkerStartup,
  children : Array[Int32],
  pending_signal : () -> Int32,
  forwarded : Ref[Bool],
) -> Int32 {
  let check = () => {
    let signal = pending_signal()
    if signal != 0 {
      if !forwarded.val {
        forwarded.val = true
        forward_routing_signal(children, signal)
      }
    } else {
      reap_routing_workers(
        children,
        options.observer.worker_reaped,
        stopping=false,
      )
    }
    signal
  }
  if check() != 0 {
    return 0
  }
  start_server(
    options,
    service_handler,
    () => {
      for ;; {
        let signal = check()
        if signal != 0 {
          return signal
        }
        @async.sleep(25)
      }
    },
    on_listening=address => {
      guard address.rev_find(":") is Some(colon) else {
        raise @base.exception("Could not determine routing listener port")
      }
      startup.publish(@string.parse_int(address[colon + 1:]))
      while startup.ready_count() < children.length() {
        if check() != 0 {
          return false
        }
        @async.sleep(10)
      }
      check() == 0
    },
    on_shutdown_timeout=() => {
      stop_routing_workers(
        children,
        forwarded.val,
        options.observer.worker_reaped,
      )
    },
  )
  0
}

///|
fn forward_routing_signal(children : Array[Int32], signal : Int32) -> Unit {
  for pid in children {
    if !@sys.signal_routing_worker(pid, signal~) {
      log_warning("Could not forward signal \{signal} to routing worker \{pid}")
    }
  }
}

///|
fn reap_routing_workers(
  children : Array[Int32],
  on_reap : (Int32, Int32) -> Unit,
  stopping~ : Bool,
  block~ : Bool = false,
) -> Unit raise {
  for index = children.length() - 1; index >= 0; index = index - 1 {
    let pid = children[index]
    let result = @sys.wait_routing_worker(pid, block~) catch {
      error => {
        ignore(children.remove(index))
        if !stopping {
          raise error
        }
        log_warning(error.to_string())
        continue
      }
    }
    if result is Some(status) {
      ignore(children.remove(index))
      on_reap(pid, status)
      if !stopping {
        // The supervisor exits with an error. Its cleanup stops the rest of
        // the pool so the service manager can restart the whole instance.
        raise @base.exception(
          "Routing worker \{pid} exited unexpectedly with status \{status}",
        )
      }
      if status != 0 {
        log_warning("Routing worker \{pid} exited with status \{status}")
      }
    }
  }
}

///|
fn stop_routing_workers(
  children : Array[Int32],
  forwarded : Bool,
  on_reap : (Int32, Int32) -> Unit,
) -> Unit {
  if !forwarded {
    for pid in children {
      if !@sys.signal_routing_worker(pid) {
        log_warning("Could not terminate routing worker \{pid}")
      }
    }
  }
  for _ in 0..<100 {
    reap_routing_workers(children, on_reap, stopping=true) catch {
      error => log_warning(error.to_string())
    }
    if children.is_empty() {
      return
    }
    @sys.sleep_millis(25)
  }
  for pid in children {
    log_warning(
      "Routing worker \{pid} did not stop within 2.5 seconds. Sending SIGKILL.",
    )
    if !@sys.signal_routing_worker(pid, force=true) {
      log_warning("Could not kill routing worker \{pid}")
    }
  }
  reap_routing_workers(children, on_reap, stopping=true, block=true) catch {
    error => log_warning(error.to_string())
  }
}
