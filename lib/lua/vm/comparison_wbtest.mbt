// MoonRoute infrastructure, no OSRM source.

///|
test "numeric expressions agree with boxed VM comparisons and exact integer conversion" {
  let vm = State::new()
  let values : Array[Value] = [
    Integer(-9223372036854775808L),
    Integer(-9223372036854775807L),
    Integer(-9007199254740993L),
    Integer(-1L),
    Integer(0L),
    Integer(1L),
    Integer(9007199254740991L),
    Integer(9007199254740992L),
    Integer(9007199254740993L),
    Integer(9223372036854775807L),
    Float(-9223372036854777856.0),
    Float(-9223372036854775808.0),
    Float(-0.5),
    Float(-0.0),
    Float(0.0),
    Float(0.5),
    Float(1.0),
    Float(9007199254740991.0),
    Float(9007199254740992.0),
    Float(9007199254740994.0),
    Float(9223372036854774784.0),
    Float(9223372036854775808.0),
    Float(0.0 / 0.0),
    Float(1.0 / 0.0),
    Float(-1.0 / 0.0),
    Float(1L.reinterpret_as_double()),
  ]
  let run = vm.load(
    b"local a,b=...; return a==b,a~=b,a<b,a<=b,a>b,a>=b", "numeric comparison",
  )
  for a in values {
    for b in values {
      let eq = match (a, b) {
        (Integer(i), Float(f)) | (Float(f), Integer(i)) =>
          exact_integer(f) == Some(i)
        (Integer(i), Integer(j)) => i == j
        (Float(x), Float(y)) => x == y
        _ => false
      }
      assert_eq(a.raw_equal(b), eq)
      let lt = vm.less_than(a, b)
      let gt = vm.less_than(b, a)
      assert_eq(vm.less_equal(a, b), lt || eq)
      assert_eq(vm.less_equal(b, a), gt || eq)
      assert_eq(vm.call(run, [a, b]).map(value => value.as_bool()), [
        Some(eq),
        Some(!eq),
        Some(lt),
        Some(lt || eq),
        Some(gt),
        Some(gt || eq),
      ])
    }
  }
}

///|
test "object equality still uses stored identities" {
  let vm = State::new()
  let values = [
    Value::Table(Table::new()),
    Value::native("f", (_, _) => []),
    vm.load(b"return 0", "f"),
    Value::userdata(Userdata::new("box", 0UL, None)),
    Nil,
    Integer(0L),
    Value::str("x"),
  ]
  for a in values {
    for b in values {
      if a.identity() is Some(id) {
        assert_eq(a.raw_equal(b), b.identity() == Some(id))
        assert_eq(b.raw_equal(a), b.identity() == Some(id))
      }
    }
  }
}

///|
test "comparison evaluates both expressions in order and reverses greater metamethod operands" {
  let vm = State::new()
  let events = []
  let records = Table::new()
  for (key, index) in [("left", 1L), ("right", 2L)] {
    let value = Table::new()
    value.set_str("id", Integer(index))
    records.set_str(key, Value::Table(value))
  }
  let left = records.get_str("left")
  let right = records.get_str("right")
  let meta = Table::new()
  let observe = name => {
    Value::native(name, (_, args) => {
      events.push(name)
      events.push(if args[0].raw_equal(left) { "left" } else { "right" })
      events.push(if args[1].raw_equal(right) { "right" } else { "left" })
      [Value::bool(true)]
    })
  }
  meta.set_str("__eq", observe("eq"))
  meta.set_str("__lt", observe("lt"))
  meta.set_str("__le", observe("le"))
  left.as_table().unwrap().set_metatable(Some(meta))
  right.as_table().unwrap().set_metatable(Some(meta))
  vm.set_global(
    "operand",
    Value::native("operand", (_, args) => {
      let key = args[0].as_string().unwrap()
      events.push(key)
      [records.get_str(key)]
    }),
  )
  let run = vm.load(
    b"return operand('left')~=operand('right'), operand('left')>operand('right'), operand('left')>=operand('right')",
    "order.lua",
  )
  assert_eq(vm.call(run, []).map(v => v.as_bool()), [
    Some(false),
    Some(true),
    Some(true),
  ])
  assert_eq(events, [
    "left", "right", "eq", "left", "right", "left", "right", "lt", "right", "left",
    "left", "right", "le", "right", "left",
  ])
  let run = vm.load(b"local a=...\nreturn 1 <= a", "@order.lua")
  guard (Ok(vm.call(run, [Value::Table(Table::new())])) catch {
      err => Err(err)
    })
    is Err(err) else {
    fail("expected mixed comparison error")
  }
  assert_true(err.message().contains("order.lua:2:"))
}
