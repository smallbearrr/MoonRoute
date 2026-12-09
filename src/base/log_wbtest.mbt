// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/util/log.cpp

///|
test "flush emits one timestamped line on the stream for its level" {
  let policy = get_instance()
  let previous_mute = policy.is_mute()
  let previous_level = policy.get_level()
  defer {
    policy.set_level(previous_level)
    if previous_mute {
      policy.mute()
    } else {
      policy.unmute()
    }
  }
  policy.unmute()
  policy.set_level(LogDebug)
  let clock = () => 1709210096999UL
  let stdout : Array[String] = []
  let stderr : Array[String] = []
  let info = new_log(LogInfo, false, clock)
  ignore(info.write("first ").write("second"))
  assert_eq(info.content(), "first second")
  assert_true(stdout.is_empty())
  info.flush_to(line => stdout.push(line), line => stderr.push(line))
  info.flush_to(line => stdout.push(line), line => stderr.push(line))
  for level in [LogDebug, LogWarning, LogError, LogNone] {
    let log = new_log(level, false, clock).write("message")
    log.flush_to(line => stdout.push(line), line => stderr.push(line))
  }
  policy.set_level(LogInfo)
  let debug = new_log(LogDebug, false, clock).write("filtered")
  debug.flush_to(line => stdout.push(line), line => stderr.push(line))
  Log::new(LogInfo).write("completed log statement").flush()
  let muted = new_log(LogInfo, false, clock).write("muted before flush")
  policy.mute()
  muted.flush_to(line => stdout.push(line), line => stderr.push(line))
  assert_eq(stdout, [
    "[2024-02-29T12:34:56] [info] first second", "[2024-02-29T12:34:56] [debug] message",
  ])
  assert_eq(stderr, [
    "[2024-02-29T12:34:56] [warn] message", "[2024-02-29T12:34:56] [error] message",
  ])
}
