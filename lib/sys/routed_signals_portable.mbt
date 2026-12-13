// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
pub fn notify_parent_ready() -> Unit {
  ()
}

///|
pub async fn[T] with_termination_signals(
  _run : async (async () -> Int32) -> T,
) -> T {
  raise @base.exception("Termination signals are unavailable on this target")
}
