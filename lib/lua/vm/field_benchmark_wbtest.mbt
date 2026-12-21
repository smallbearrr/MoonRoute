// MoonRoute infrastructure, no OSRM source.

///|
test "repeated method dispatch through a userdata metatable" {
  let state = State::new()
  let meta = Table::new()
  let getter = Value::native_reusable("get_value_by_key", (_, args) => [args[1]])
  meta.set_str(
    "__index",
    Value::native("lookup", (_, args) => {
      if args[1].as_bytes() == Some(b"get_value_by_key") {
        [getter]
      } else {
        [Nil]
      }
    }),
  )
  let receiver = Value::userdata(Userdata::new("item", 0UL, Some(meta)))
  let script =
    #|local item = ...
    #|local total = 0
    #|for i = 1, 10000 do
    #|  total = total + item:get_value_by_key(1) + item:get_value_by_key(2)
    #|end
    #|return total
  let chunk = state.load(@utf8.encode(script), "=method-benchmark")
  let samples = []
  for _ in 0..<5 {
    let start = @bench.monotonic_clock_start()
    let result = state.call(chunk, [receiver])
    samples.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_eq(result[0].as_int(), Some(30000L))
  }
  println("method_ms=\{Repr(samples)}")
}

///|
fn measure_fields(
  width : Int32,
  receivers : Int32,
  keys : Array[Bytes],
  mutate : Bool,
) -> Unit raise {
  let tables = Array::makei(receivers, i => {
    let table = Table::new()
    if width > 0 {
      for j in 0..<(width - 2) {
        table.set_str("field\{j}", Integer(j.to_int64()))
      }
      table.set_str("__index", Integer(i.to_int64() + 1L))
      table.set_str("weight", Integer(17L))
    }
    table
  })
  fn replay(cached : Bool, count : Bool) -> (Int64, Int32) {
    for table in tables {
      table.even_field = -1
      table.odd_field = -1
    }
    let mut sum = 0L
    let hashes : @ref.Ref[Int32] = { val: 0, }
    for round in 0..<4096 {
      for table in tables {
        if mutate {
          table.set_str(
            "weight",
            if round % 2 == 0 {
              Nil
            } else {
              Integer(17L)
            },
          )
        }
        for key in keys {
          let value = if !cached {
            if count {
              hashes.val += 1
            }
            table.get_bytes_operand(key)
          } else if count {
            table.get_field_operand(key, hashes~)
          } else {
            table.get_field_operand(key)
          }
          if !value.is_nil() {
            sum += value.bits
          }
        }
      }
    }
    (sum, hashes.val)
  }
  // Count actual read probes separately so timed samples run without counters.
  let (expected, before) = replay(false, true)
  let (actual, after) = replay(true, true)
  assert_eq(actual, expected)
  assert_true(after < before)
  if width == 0 {
    assert_eq(after, 0)
  } else if mutate {
    assert_true(after > receivers)
  } else {
    assert_eq(after, receivers)
  }
  let direct = []
  let hinted = []
  for i in 0..<10 {
    let cached = i % 2 == 1
    let start = @bench.monotonic_clock_start()
    let (result, _) = replay(cached, false)
    let ms = @bench.monotonic_clock_end(start) / 1000.0
    assert_eq(result, expected)
    if cached {
      hinted.push(ms)
    } else {
      direct.push(ms)
    }
  }
  println(
    "fields=\{width} tables=\{receivers} read_hashes=\{before}->\{after} avoided=\{before-after} direct_ms=\{Repr(direct)} hinted_ms=\{Repr(hinted)}",
  )
}

///|
test "field read counts and wall samples" {
  measure_fields(0, 4, [b"read", b"weight", b"read"], false)
  measure_fields(4, 4, [b"__index", b"__index", b"__index", b"__index"], false)
  measure_fields(
    64,
    16,
    [
      b"__index", b"__index", b"absent", b"__index", b"field9", b"weight", b"weight",
    ],
    true,
  )
}
