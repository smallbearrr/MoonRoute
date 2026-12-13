// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
extern "c" fn notify_parent_ffi() -> Unit = "moonroute_notify_parent_ready"

///|
extern "c" fn install_termination_handlers() -> Bool = "moonroute_install_termination_handlers"

///|
extern "c" fn restore_termination_handlers() -> Unit = "moonroute_restore_termination_handlers"

///|
extern "c" fn pending_termination_signal() -> Int32 = "moonroute_pending_termination_signal"

///|
/// Sends the parent process SIGUSR1 on Unix.
pub fn notify_parent_ready() -> Unit {
  notify_parent_ffi()
}

///|
/// Runs an operation with temporary termination handlers. The supplied waiter
/// returns the signal number and may be called during the operation.
pub async fn[T] with_termination_signals(
  run : async (async () -> Int32) -> T,
) -> T {
  @signal_async.pause()
  guard install_termination_handlers() else {
    raise @base.exception("Could not install termination signal handlers")
  }
  defer restore_termination_handlers()
  run(async fn() {
    for ;; {
      let signal = pending_termination_signal()
      if signal != 0 {
        return signal
      }
      @signal_async.sleep(25)
    }
  })
}
