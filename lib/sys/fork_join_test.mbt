// MoonRoute infrastructure, no OSRM source.

///|
fn fork_join_test_fill(
  start : Int32,
  end : Int32,
  output : @sys.ForkJoinBuffer,
) -> Unit raise {
  for index in start..<end {
    output.set_int64(index, index.to_int64() * 7919L - 17L, offset=0)
    output.set_double(index, index.to_double() * 0.25 - 3.5, offset=8)
    output.set_bytes(
      index,
      16,
      Bytes::from_array([index.to_byte(), (index * 3).to_byte(), b'\xff']),
    )
    output.set_int(index, index - 9, offset=19)
  }
}

///|
fn fork_join_test_contents(
  buffer : @sys.ForkJoinBuffer,
  length : Int32,
) -> Array[Bytes] raise {
  let output : Array[Bytes] = []
  for index in 0..<length {
    output.push(buffer.get_bytes(index, 0, 23))
  }
  output
}

///|
test "fork-join result bytes are stable across worker counts and boundaries" {
  let mut expected : Array[Bytes] = []
  for workers in [1, 2, 8, 32] {
    let buffer = @sys.ForkJoinBuffer::new(9, 23)
    @sys.fork_join(9, buffer, workers~, fork_join_test_fill)
    let actual = fork_join_test_contents(buffer, 9)
    assert_eq(buffer.get_int(1, offset=19), -8)
    assert_eq(buffer.get_int64(1), 7902L)
    assert_eq(buffer.get_double(1, offset=8), -3.25)
    if workers == 1 {
      expected = actual
    } else {
      assert_eq(actual, expected)
    }
    buffer.close()
  }
  let small = @sys.ForkJoinBuffer::new(3, 23)
  @sys.fork_join(3, small, workers=8, fork_join_test_fill)
  let small_result = fork_join_test_contents(small, 3)
  for index in 0..<3 {
    assert_eq(small_result[index], expected[index])
  }
  small.close()
  let empty = @sys.ForkJoinBuffer::new(0, 23)
  @sys.fork_join(0, empty, workers=8, (_, _, _) => {
    fail("unexpected empty callback")
  })
  empty.close()
}

///|
test "fork-join clears written parts on reuse and can preserve them" {
  let buffer = @sys.ForkJoinBuffer::new(3, 8193)
  defer buffer.close()
  assert_eq(buffer.get_int(0, offset=4094), 0)
  assert_eq(buffer.get_bytes(2, 8192, 1), b"\x00")
  @sys.fork_join(3, buffer, workers=3, (start, end, output) => {
    for i in start..<end {
      output.set_int(i, 123, offset=4094)
    }
  })
  buffer.set_bytes(2, 8192, b"\xff")
  @sys.fork_join_start(1, buffer, workers=1, clear=false, (_, _, output) => {
    assert_eq(output.get_int(0, offset=4094), 123)
    output.set_int(0, 456)
  }).wait()
  assert_eq(buffer.get_int(0), 456)
  assert_eq(buffer.get_bytes(2, 8192, 1), b"\xff")
  @sys.fork_join(0, buffer, (_, _, _) => fail("unexpected empty callback"))
  assert_eq(buffer.get_int(0), 456)
  @sys.fork_join(1, buffer, workers=1, (_, _, output) => {
    assert_eq(output.get_int(0), 0)
    assert_eq(output.get_int(0, offset=4094), 0)
    assert_eq(output.get_int(1, offset=4094), 0)
    assert_eq(output.get_bytes(2, 8192, 1), b"\x00")
  })
}

///|
test "fork-join defers sequential work and retains its error" {
  let buffer = @sys.ForkJoinBuffer::new(1, 4)
  defer buffer.close()
  let mut calls = 0
  let handle = @sys.fork_join_start(1, buffer, workers=1, (_, _, _) => {
    calls += 1
    raise @base.exception("callback failed")
  })
  assert_eq(calls, 0)
  let read_error = try {
    ignore(buffer.get_int(0))
    ""
  } catch {
    @base.Exception::Exception(message) => message
    error => raise error
  }
  assert_eq(read_error, "cannot access a fork-join buffer before waiting")
  let close_error = try {
    buffer.close()
    ""
  } catch {
    @base.Exception::Exception(message) => message
    error => raise error
  }
  assert_eq(close_error, "cannot close an active fork-join buffer")
  for _ in 0..<2 {
    let message = try {
      handle.wait()
      ""
    } catch {
      @base.Exception::Exception(message) => message
      error => raise error
    }
    assert_eq(message, "callback failed")
    assert_eq(calls, 1)
  }
  @sys.fork_join(1, buffer, (_, _, output) => output.set_int(0, 42))
  assert_eq(buffer.get_int(0), 42)
}
