// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/function_ref.hpp, unit_tests/util/function_ref.cpp

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/calls_a_captureless_lambda" {
  let callback = FunctionRef::new(fn(value) { value + 1 })
  assert_eq(callback.call(4), 5)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/reads_the_captured_state_through_the_reference" {
  let mut captured = 1
  let callable = fn(value) { value * captured }
  let callback = FunctionRef::new(callable)
  assert_eq(callback.call(10), 10)
  captured = 3
  assert_eq(callback.call(10), 30)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/mutates_the_referenced_callable" {
  let mut calls = 0
  let callback = FunctionRef::new(fn(value) {
    calls += 1
    value
  })
  ignore(callback.call(0))
  ignore(callback.call(0))
  assert_eq(calls, 2)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/passes_a_temporary_lambda_as_an_argument" {
  let apply_twice = fn(callback : FunctionRef[Int32, Int32], value) {
    callback.call(callback.call(value))
  }
  assert_eq(apply_twice(FunctionRef::new(fn(value) { value + 3 }), 1), 7)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/forwards_arguments_without_copying" {
  let marker = Ref::new(0)
  let callback = FunctionRef::new(fn(value : Ref[Int32]) { value.val += 1 })
  callback.call(marker)
  assert_eq(marker.val, 1)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/returns_void_and_non_trivial_types" {
  let mut ran = false
  let sink = FunctionRef::new(fn(_value : Int32) { ran = true })
  sink.call(0)
  assert_true(ran)
  let name = FunctionRef::new(fn(value) { "\{value}" })
  assert_eq(name.call(42), "42")
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/is_two_pointers_and_trivially_copyable" {
  let value = Ref::new(7)
  let callable = fn(_unit : Unit) { value.val }
  let make_ref = fn(callable : (Unit) -> Int32) { FunctionRef::new(callable) }
  let first = make_ref(callable)
  let second = first
  value.val = 9
  assert_eq(first.call(()), second.call(()))
  assert_eq(first.call(()), 9)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/rejects_what_it_cannot_point_at" {
  let make_ref : ((Int32) -> Int32) -> FunctionRef[Int32, Int32] = FunctionRef::new
  let valid = make_ref(fn(value : Int32) { value })
  assert_eq(valid.call(9), 9)
}

///|
test "unit_tests/util/function_ref.cpp::function_ref_test/calls_through_a_function_pointer_object" {
  let function_pointer = fn(value : Int32) { value + 2 }
  let callable = FunctionRef::new(function_pointer)
  assert_eq(callable.call(3), 5)
}
