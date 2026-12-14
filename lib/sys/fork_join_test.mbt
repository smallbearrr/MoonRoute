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
  for workers in [1, 2, 8] {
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
