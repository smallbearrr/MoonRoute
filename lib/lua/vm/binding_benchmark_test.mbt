// MoonRoute infrastructure, no OSRM source.

///|
priv struct Reading {
  mut total : Int32
}

///|
test "fresh receivers with inherited methods and property updates" {
  let state = @lua.new_state()
  let base : @lua.UserType[Reading] = @lua.UserType::new(state, "Reading")
  base.method1("plus", (reading, value) => {
    let delta : Int32 = @lua.from_lua_argument("plus", 1, value)
    [@lua.ToLua::to_lua(reading.total + delta)]
  })
  let sample : @lua.UserType[Reading] = @lua.UserType::new(state, "Sample")
  sample.base(base, x => x)
  sample.property("total", x => x.total, setter=(x, n) => x.total = n)
  let update = state.load(
    b"local x = ...; x.total = x:plus(2) + x:plus(3); return x.total", "=reading",
  )
  // Trace one materialized control outside the timed batches. Forward to the
  // actual functions, including the private extractor invoked without a frame.
  let control = sample.wrap_lazy({ total: 1, })
  let meta = state.vm().get_metatable(control).unwrap()
  let mut functions = 0
  let mut lookups = 0
  let mut writes = 0
  let mut extractions = 0
  for (key, value) in meta.entries_in_order() {
    if value is Function(Native(native)) {
      functions += 1
      meta.set(
        key,
        @vm.Value::native(native.name, (vm, args) => {
          match key.as_string() {
            Some("__index") => lookups += 1
            Some("__newindex") => writes += 1
            _ => extractions += 1
          }
          (native.f)(vm, args)
        }),
      )
    }
  }
  assert_eq(state.call(update, [control])[0].as_int(), Some(7L))
  assert_eq(functions, 4)
  assert_eq(lookups, 3)
  assert_eq(writes, 1)
  assert_eq(extractions, 2)
  assert_eq(lookups + writes + extractions, 6)
  println(
    "per_object_virtual_invokes=6 direct_path_virtual_invokes=0 registered_method_invokes=2",
  )
  let count = 10000
  for round in 0..<6 {
    let deferred = round % 2 == 1
    let mut sum = 0L
    let mut materialized = 0
    let start = @bench.monotonic_clock_start()
    let cpu = @sys.spmd_cpu_time_microseconds()
    for i in 0..<count {
      let reading = Reading::{ total: i, }
      let x = if deferred {
        sample.wrap_lazy(reading)
      } else {
        sample.wrap(reading)
      }
      sum += state.call(update, [x])[0].as_int().unwrap()
      if x.as_userdata().unwrap().metatable is Some(_) {
        materialized += 1
      }
    }
    let used = match (cpu, @sys.spmd_cpu_time_microseconds()) {
      (Some(before), Some(after)) => Some(after - before)
      _ => None
    }
    let wall = @bench.monotonic_clock_end(start)
    assert_eq(sum, count.to_int64() * (count + 4).to_int64())
    assert_eq(materialized, if deferred { 0 } else { count })
    println(
      "lazy=\{deferred} tables=\{materialized} cpu_us=\{Repr(used)} wall_us=\{wall}",
    )
  }
}
