// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp

///|
extern "c" fn signal_ready_pid(pid : Int32) -> Bool = "moonroute_signal_ready_pid"

///|
extern "c" fn raise_signal(signal : Int32) -> Int32 = "raise"

///|
async test "readiness signal reaches the child process" {
  guard operating_system() != 2 else { return }
  let child = @process.spawn_orphan(
    "sh",
    ["-c", "trap 'exit 42' USR1; printf ready; read -r ignored"],
    stdin=FeedFromParent,
    stdout=Collect,
  )
  defer child.close()
  @async.with_timeout(5000, () => {
    assert_eq(child.stdout.read_exactly(5), b"ready")
    assert_true(signal_ready_pid(child.pid))
    assert_eq(child.wait(), 42)
  })
}

///|
async test "termination waiter returns SIGTERM and can be reinstalled" {
  guard operating_system() != 2 else { return }
  for _ in 0..<2 {
    let signal = with_termination_signals(wait => {
      assert_eq(raise_signal(15), 0)
      wait()
    })
    assert_eq(signal, 15)
  }
}
