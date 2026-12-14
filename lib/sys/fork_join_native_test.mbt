// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn fork_join_test_signal() = "moonroute_fj_test_signal"

///|
test "fork-join retries the full range after a signal or nonzero exit" {
  let expected = @sys.ForkJoinBuffer::new(8, 23)
  @sys.fork_join(8, expected, workers=1, fork_join_test_fill)
  let expected_bytes = fork_join_test_contents(expected, 8)
  expected.close()

  let actual = @sys.ForkJoinBuffer::new(8, 24)
  defer actual.close()
  let parent = @sys.shm_process_id()
  for use_signal in [false, true] {
    @sys.fork_join(8, actual, workers=8, (start, end, output) => {
      if start == 3 && @sys.shm_process_id() != parent {
        output.set_bytes(start, 23, b"\xff")
        if use_signal {
          fork_join_test_signal()
        }
        raise @base.exception("intentional fork-join worker failure")
      }
      fork_join_test_fill(start, end, output)
    })
    assert_eq(fork_join_test_contents(actual, 8), expected_bytes)
    assert_eq(actual.get_bytes(3, 23, 1), b"\x00")
  }
}

///|
test "native fork-join assigns each interval to its own child" {
  let buffer = @sys.ForkJoinBuffer::new(5, 4)
  defer buffer.close()
  let parent = @sys.shm_process_id()
  let write_pids = (start, end, output : @sys.ForkJoinBuffer) => {
    for index in start..<end {
      output.set_int(index, @sys.shm_process_id())
    }
  }
  @sys.fork_join(5, buffer, workers=1, write_pids)
  for index in 0..<5 {
    assert_eq(buffer.get_int(index), parent)
  }
  @sys.fork_join(5, buffer, workers=2, write_pids)
  let first = buffer.get_int(0)
  let second = buffer.get_int(4)
  assert_true(first != parent && second != parent && first != second)
  assert_eq(buffer.get_int(1), first)
  assert_eq(buffer.get_int(2), second)
  assert_eq(buffer.get_int(3), second)
}

///|
fn fork_join_benchmark_work(
  start : Int32,
  end : Int32,
  output : @sys.ForkJoinBuffer,
) -> Unit raise {
  for index in start..<end {
    let mut value = index.to_int64().reinterpret_as_uint64() + 1UL
    for _ in 0..<300_000 {
      value = value * 2862933555777941757UL + 3037000493UL
    }
    output.set_int64(index, value.reinterpret_as_int64())
  }
}

///|
test "native fork-join synthetic CPU benchmark" {
  let buffer = @sys.ForkJoinBuffer::new(8, 8)
  let sequential_start = @bench.monotonic_clock_start()
  @sys.fork_join(8, buffer, workers=1, fork_join_benchmark_work)
  let sequential_us = @bench.monotonic_clock_end(sequential_start)
  let sequential_results : Array[Int64] = []
  for index in 0..<8 {
    sequential_results.push(buffer.get_int64(index))
  }

  let parallel_start = @bench.monotonic_clock_start()
  @sys.fork_join(8, buffer, workers=8, fork_join_benchmark_work)
  let parallel_us = @bench.monotonic_clock_end(parallel_start)
  assert_true(sequential_us > 0.0 && parallel_us > 0.0)
  for index in 0..<8 {
    assert_eq(buffer.get_int64(index), sequential_results[index])
  }
  println(
    "fork-join 8 x 300,000 iterations: sequential " +
    sequential_us.to_string() +
    " us, parallel " +
    parallel_us.to_string() +
    " us, speedup " +
    (sequential_us / parallel_us).to_string() +
    "x",
  )
  buffer.close()
}
