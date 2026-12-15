// MoonRoute infrastructure, no OSRM source.

///|
test "unobserved Lua call frames are reused by depth" {
  let state = State::new()
  state.set_global(
    "native",
    Value::native_reusable("native", (_, args) => args),
  )
  let chunk = state.load(
    b"local function inner() return native(42) end; local value = inner(); return value",
    "=call-frame-pool",
  )
  ignore(state.call(chunk, []))
  let first_inner = state.reusable_calls[1].unwrap()
  let first_native = state.reusable_calls[2].unwrap()
  ignore(state.call(chunk, []))
  let second_inner = state.reusable_calls[1].unwrap()
  assert_true(physical_equal(first_inner, second_inner))
  assert_true(first_native.name is None)
}

///|
test "unobserved native call frames are reused by depth" {
  let state = State::new()
  let native = Value::native_reusable("native", (_, args) => args)
  ignore(state.call(native, []))
  let first = state.reusable_calls[0].unwrap()
  ignore(state.call(native, []))
  let second = state.reusable_calls[0].unwrap()
  assert_true(physical_equal(first, second))
}
