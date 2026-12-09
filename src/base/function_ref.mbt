// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/function_ref.hpp

///|
pub struct FunctionRef[A, R] {
  invoke : (A) -> R
}

///|
pub fn[A, R] FunctionRef::new(invoke : (A) -> R) -> FunctionRef[A, R] {
  { invoke, }
}

///|
pub fn[A, R] FunctionRef::call(self : FunctionRef[A, R], argument : A) -> R {
  (self.invoke)(argument)
}
