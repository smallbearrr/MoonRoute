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
test "native fork-join starts 32 distinct workers and keeps nested work local" {
  let result = @sys.ForkJoinBuffer::new(32, 4)
  defer result.close()
  let parent = @sys.shm_process_id()
  @sys.fork_join(32, result, workers=32, (start, end, output) => {
    guard end == start + 1 else { fail("expected one interval per worker") }
    let worker = @sys.shm_process_id()
    let nested = @sys.ForkJoinBuffer::new(2, 4)
    defer nested.close()
    @sys.fork_join(2, nested, workers=2, (first, last, nested_output) => {
      guard first == 0 && last == 2 else { fail("expected one local range") }
      nested_output.set_int(0, @sys.shm_process_id())
    })
    guard nested.get_int(0) == worker else { fail("expected local execution") }
    output.set_int(start, worker)
  })
  let pids : Array[Int32] = []
  for i in 0..<32 {
    let pid = result.get_int(i)
    assert_true(pid > 0 && pid != parent && !pids.contains(pid))
    pids.push(pid)
  }
}

///|
test "native fork-join overlaps a pending batch with parent work" {
  let shared = @sys.RoutingWorkerStartup::new()
  defer shared.close()
  let first = @sys.ForkJoinBuffer::new(4, 4)
  defer first.close()
  let second = @sys.ForkJoinBuffer::new(4, 4)
  defer second.close()
  let parent = @sys.shm_process_id()
  let batch = @sys.fork_join_start(4, first, workers=4, (start, end, output) => {
    guard @sys.shm_process_id() != parent else { fail("expected a worker") }
    shared.publish(0)
    // All workers must see work the parent does after receiving the handle.
    for _ in 0..<2000 {
      if shared.port() != 0 {
        break
      }
      @sys.sleep_millis(1)
    }
    guard shared.port() == 42 else { fail("parent did not release workers") }
    for i in start..<end {
      output.set_int(i, shared.port() + i)
    }
  })
  let second_batch = @sys.fork_join_start(4, second, workers=4, (
    start,
    end,
    output,
  ) => {
    for i in start..<end {
      output.set_int(i, i * i)
    }
  })
  // Wait for the younger batch while the older batch is still running.
  second_batch.wait()
  let parent_result = second.get_int(3) + 33
  shared.publish(parent_result)
  batch.wait()
  batch.wait()
  assert_eq(shared.ready_count(), 4)
  for i in 0..<4 {
    assert_eq(first.get_int(i), 42 + i)
  }
}

///|
test "native fork-join drains descendants of a killed branch before retry" {
  let shared = @sys.RoutingWorkerStartup::new()
  defer shared.close()
  let buffer = @sys.ForkJoinBuffer::new(8, 8)
  defer buffer.close()
  buffer.set_int(7, 99, offset=4)
  let parent = @sys.shm_process_id()
  let batch = @sys.fork_join_start(8, buffer, workers=8, clear=false, (
    start,
    end,
    output,
  ) => {
    if @sys.shm_process_id() == parent {
      guard shared.ready_count() == 1 else {
        fail("retry started before the descendant completed")
      }
      for i in start..<end {
        output.set_int(i, i + 1)
      }
    } else if start == 3 {
      // This branch already forked the descendants for intervals 0 through 2.
      shared.publish(1)
      fork_join_test_signal()
    } else if start == 0 {
      for _ in 0..<1000 {
        if shared.port() != 0 {
          break
        }
        @sys.sleep_millis(1)
      }
      @sys.sleep_millis(25)
      output.set_int(0, -1, offset=4)
      shared.publish(0)
    }
  })
  batch.wait()
  for i in 0..<8 {
    assert_eq(buffer.get_int(i), i + 1)
    assert_eq(buffer.get_int(i, offset=4), 0)
  }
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
