// MoonRoute infrastructure, no OSRM source.

///|
priv enum RuntimeKind {
  IntOperand
  FloatOperand
  OtherOperand
}

///|
// Numeric values keep their exact bits in expressions and storage slots.
// Other Lua values keep their existing representation.
#valtype
priv struct RuntimeValue {
  fallback : Value
  kind : RuntimeKind
  bits : Int64
}

///|
let nil_operand : RuntimeValue = {
  fallback: Nil,
  kind: OtherOperand,
  bits: 0L,
}

///|
fn RuntimeValue::integer(value : Int64) -> RuntimeValue {
  { fallback: Nil, kind: IntOperand, bits: value, }
}

///|
fn RuntimeValue::float(value : Double) -> RuntimeValue {
  { fallback: Nil, kind: FloatOperand, bits: value.reinterpret_as_int64(), }
}

///|
fn RuntimeValue::from_value(value : Value) -> RuntimeValue {
  match value {
    Integer(number) => RuntimeValue::integer(number)
    Float(number) => RuntimeValue::float(number)
    _ => { fallback: value, kind: OtherOperand, bits: 0L, }
  }
}

///|
fn RuntimeValue::to_value(self : RuntimeValue) -> Value {
  match self.kind {
    IntOperand => Integer(self.bits)
    FloatOperand => Float(self.bits.reinterpret_as_double())
    OtherOperand => self.fallback
  }
}

///|
fn RuntimeValue::as_double(self : RuntimeValue) -> Double {
  if self.kind is IntOperand {
    self.bits.to_double()
  } else {
    self.bits.reinterpret_as_double()
  }
}

///|
fn RuntimeValue::as_integer(self : RuntimeValue) -> Int64? {
  match self.kind {
    IntOperand => Some(self.bits)
    FloatOperand => exact_integer(self.bits.reinterpret_as_double())
    OtherOperand => None
  }
}

///|
fn RuntimeValue::is_nil(self : RuntimeValue) -> Bool {
  self.kind is OtherOperand && self.fallback is Nil
}
