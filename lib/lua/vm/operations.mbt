// Ported from Lua 5.4.7 (MIT): lua/src/lvm.c, lua/src/ltm.c, lua/src/ldebug.c, lua/src/lauxlib.c, lua/src/lobject.c
//
// Copyright (C) 1994-2024 Lua.org, PUC-Rio.
//
// Permission is hereby granted, free of charge, to any person obtaining
// a copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to
// permit persons to whom the Software is furnished to do so, subject to
// the following conditions:
//
// The above copyright notice and this permission notice shall be
// included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
// IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
// TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

///|
pub(all) enum ArithOp {
  Add
  Subtract
  Multiply
  Divide
  FloorDivide
  Modulo
  Power
  BitAnd
  BitOr
  BitXor
  ShiftLeft
  ShiftRight
  Negate
  BitNot
}

///|
pub fn State::get_metatable(self : State, value : Value) -> Table? {
  match value {
    Table(table) => table.get_metatable()
    Userdata(data) => data.metatable
    String(_) => self.string_metatable
    _ => None
  }
}

///|
fn State::metafield(self : State, value : Value, name : Bytes) -> Value {
  match self.get_metatable(value) {
    Some(table) => table.get_bytes(name)
    None => Nil
  }
}

///|
pub fn State::index(
  self : State,
  object : Value,
  key : Value,
) -> Value raise LuaError {
  self.index_named(object, key)
}

///|
fn State::index_named(
  self : State,
  object : Value,
  key : Value,
  origin? : LuaClosure,
  expression? : @syntax.Expr,
) -> Value raise LuaError {
  let mut target = object
  for _ in 0..<2000 {
    if target is Table(table) {
      let value = table.get(key)
      if !(value is Nil) {
        return value
      }
    }
    match self.metafield(target, b"__index") {
      Nil => {
        if target is Table(_) {
          return Nil
        }
        let info = variable_info(origin, expression)
        raise self.failure(
          "attempt to index a \{target.type_name()} value\{info}",
        )
      }
      Function(_) as getter =>
        return self.call(getter, [target, key]).get(0).unwrap_or(Nil)
      next => target = next
    }
  }
  raise self.failure("'__index' chain too long; possible loop")
}

///|
pub fn State::set_index(
  self : State,
  object : Value,
  key : Value,
  value : Value,
) -> Unit raise LuaError {
  self.set_index_named(object, key, value)
}

///|
fn State::set_index_named(
  self : State,
  object : Value,
  key : Value,
  value : Value,
  origin? : LuaClosure,
  expression? : @syntax.Expr,
) -> Unit raise LuaError {
  let mut target = object
  for _ in 0..<2000 {
    let setter = self.metafield(target, b"__newindex")
    if target is Table(table) && (setter is Nil || !(table.get(key) is Nil)) {
      table.set(key, value) catch {
        err => raise self.failure(err.message())
      }
      return
    }
    match setter {
      Nil => {
        let info = variable_info(origin, expression)
        raise self.failure(
          "attempt to index a \{target.type_name()} value\{info}",
        )
      }
      Function(_) => {
        ignore(self.call(setter, [target, key, value]))
        return
      }
      next => target = next
    }
  }
  raise self.failure("'__newindex' chain too long; possible loop")
}

///|
fn State::binary_meta(
  self : State,
  name : Bytes,
  left : Value,
  right : Value,
) -> Value {
  let first = self.metafield(left, name)
  if first is Nil {
    self.metafield(right, name)
  } else {
    first
  }
}

///|
fn State::meta_result(
  self : State,
  callable : Value,
  args : Array[Value],
) -> Value raise LuaError {
  self.call(callable, args).get(0).unwrap_or(Nil)
}

///|
pub fn State::len(self : State, value : Value) -> Value raise LuaError {
  self.len_named(value)
}

///|
fn State::len_named(
  self : State,
  value : Value,
  origin? : LuaClosure,
  expression? : @syntax.Expr,
) -> Value raise LuaError {
  if value is String(bytes) {
    return Integer(bytes.length().to_int64())
  }
  let callable = self.metafield(value, b"__len")
  if !(callable is Nil) {
    return self.meta_result(callable, [value, value])
  }
  if value is Table(table) {
    return Integer(table.len())
  }
  let info = variable_info(origin, expression)
  raise self.failure(
    "attempt to get length of a \{value.type_name()} value\{info}",
  )
}

///|
pub fn State::equals(
  self : State,
  left : Value,
  right : Value,
) -> Bool raise LuaError {
  if left.raw_equal(right) {
    return true
  }
  match (left, right) {
    (Table(_), Table(_)) | (Userdata(_), Userdata(_)) => {
      let callable = self.binary_meta(b"__eq", left, right)
      !(callable is Nil) && truthy(self.meta_result(callable, [left, right]))
    }
    _ => false
  }
}

///|
fn integer_less_float(integer : Int64, number : Double) -> Bool {
  if number >= 9223372036854775808.0 {
    return true
  }
  if !(number > -9223372036854775808.0) {
    return false
  }
  integer < number.ceil().to_int64()
}

///|
fn float_less_integer(number : Double, integer : Int64) -> Bool {
  if number < -9223372036854775808.0 {
    return true
  }
  if !(number < 9223372036854775808.0) {
    return false
  }
  number.floor().to_int64() < integer
}

///|
pub fn State::less_than(
  self : State,
  left : Value,
  right : Value,
) -> Bool raise LuaError {
  self.order(left, right, false)
}

///|
pub fn State::less_equal(
  self : State,
  left : Value,
  right : Value,
) -> Bool raise LuaError {
  self.order(left, right, true)
}

///|
fn State::order(
  self : State,
  left : Value,
  right : Value,
  inclusive : Bool,
) -> Bool raise LuaError {
  let less = match (left, right) {
    (Integer(a), Integer(b)) => a < b
    (Float(a), Float(b)) => a < b
    (Integer(a), Float(b)) => integer_less_float(a, b)
    (Float(a), Integer(b)) => float_less_integer(a, b)
    (String(a), String(b)) => a < b
    _ => {
      let callable = self.binary_meta(
        if inclusive {
          b"__le"
        } else {
          b"__lt"
        },
        left,
        right,
      )
      if !(callable is Nil) {
        return truthy(self.meta_result(callable, [left, right]))
      }
      let a = left.type_name()
      let b = right.type_name()
      raise self.failure(
        if a == b {
          "attempt to compare two \{a} values"
        } else {
          "attempt to compare \{a} with \{b}"
        },
      )
    }
  }
  less || (inclusive && left.raw_equal(right))
}

///|
pub fn State::concat(
  self : State,
  left : Value,
  right : Value,
) -> Value raise LuaError {
  self.concat_named(left, right)
}

///|
fn State::concat_named(
  self : State,
  left : Value,
  right : Value,
  origin? : LuaClosure,
  left_expr? : @syntax.Expr,
  right_expr? : @syntax.Expr,
) -> Value raise LuaError {
  match (string_or_number(left), string_or_number(right)) {
    (Some(a), Some(b)) => String(a + b)
    (a, _) => {
      let callable = self.binary_meta(b"__concat", left, right)
      if !(callable is Nil) {
        return self.meta_result(callable, [left, right])
      }
      let (value, expression) = if a is None {
        (left, left_expr)
      } else {
        (right, right_expr)
      }
      let info = variable_info(origin, expression)
      raise self.failure(
        "attempt to concatenate a \{value.type_name()} value\{info}",
      )
    }
  }
}

///|
fn ArithOp::metaname(self : ArithOp) -> Bytes {
  match self {
    Add => b"__add"
    Subtract => b"__sub"
    Multiply => b"__mul"
    Divide => b"__div"
    FloorDivide => b"__idiv"
    Modulo => b"__mod"
    Power => b"__pow"
    BitAnd => b"__band"
    BitOr => b"__bor"
    BitXor => b"__bxor"
    ShiftLeft => b"__shl"
    ShiftRight => b"__shr"
    Negate => b"__unm"
    BitNot => b"__bnot"
  }
}

///|
fn exact_integer(number : Double) -> Int64? {
  if number >= -9223372036854775808.0 &&
    number < 9223372036854775808.0 &&
    number.floor() == number {
    Some(number.to_int64())
  } else {
    None
  }
}

///|
fn integer_value(value : Value) -> Int64? {
  match value {
    Integer(number) => Some(number)
    Float(number) => exact_integer(number)
    _ => None
  }
}

///|
fn numeric_value(value : Value) -> Double? {
  match value {
    Integer(number) => Some(number.to_double())
    Float(number) => Some(number)
    _ => None
  }
}

///|
fn shift(value : Int64, count : Int64, left : Bool) -> Int64 {
  if count <= -64L || count >= 64L {
    return 0L
  }
  let bits = value.reinterpret_as_uint64()
  let distance = count.abs().to_int()
  (if (count >= 0L) == left { bits << distance } else { bits >> distance }).reinterpret_as_int64()
}

///|
pub fn State::arith(
  self : State,
  op : ArithOp,
  left : Value,
  right : Value,
) -> Value raise LuaError {
  self.arith_named(op, left, right)
}

///|
fn State::arith_named(
  self : State,
  op : ArithOp,
  left : Value,
  right : Value,
  origin? : LuaClosure,
  left_expr? : @syntax.Expr,
  right_expr? : @syntax.Expr,
) -> Value raise LuaError {
  let bitwise = op
    is (BitAnd | BitOr | BitXor | ShiftLeft | ShiftRight | BitNot)
  if bitwise {
    if (integer_value(left), integer_value(right)) is (Some(a), Some(b)) {
      return Integer(
        match op {
          BitAnd => a & b
          BitOr => a | b
          BitXor => a ^ b
          ShiftLeft => shift(a, b, true)
          ShiftRight => shift(a, b, false)
          _ => a ^ -1L
        },
      )
    }
  } else {
    if (left, right) is (Integer(a), Integer(b)) {
      match op {
        Add => return Integer(a + b)
        Subtract => return Integer(a - b)
        Multiply => return Integer(a * b)
        Negate => return Integer(0L - a)
        FloorDivide | Modulo => {
          if b == 0L {
            raise self.failure(
              if op is FloorDivide {
                "attempt to divide by zero"
              } else {
                "attempt to perform 'n%0'"
              },
            )
          }
          if b == -1L {
            return Integer(if op is FloorDivide { 0L - a } else { 0L })
          }
          let remainder = a % b
          let adjust = remainder != 0L && (remainder ^ b) < 0L
          return Integer(
            if op is FloorDivide {
              a / b - (if adjust { 1L } else { 0L })
            } else if adjust {
              remainder + b
            } else {
              remainder
            },
          )
        }
        _ => ()
      }
    }
    if (numeric_value(left), numeric_value(right)) is (Some(a), Some(b)) {
      return Float(
        match op {
          Add => a + b
          Subtract => a - b
          Multiply => a * b
          Divide => a / b
          FloorDivide => (a / b).floor()
          Modulo => {
            let remainder = a % b
            if (remainder < 0.0 && b > 0.0) || (remainder > 0.0 && b < 0.0) {
              remainder + b
            } else {
              remainder
            }
          }
          Power => @math.pow(a, b)
          _ => -a
        },
      )
    }
  }
  let callable = self.binary_meta(op.metaname(), left, right)
  if !(callable is Nil) {
    return self.meta_result(callable, [left, right])
  }
  let (value, expression) = if numeric_value(left) is None {
    (left, left_expr)
  } else {
    (right, right_expr)
  }
  if bitwise && numeric_value(value) is Some(_) {
    let detail = variable_info(
      origin,
      if integer_value(left) is None {
        left_expr
      } else {
        right_expr
      },
    )
    raise self.failure("number\{detail} has no integer representation")
  }
  let action = if bitwise { "bitwise operation" } else { "arithmetic" }
  let info = variable_info(origin, expression)
  raise self.failure(
    "attempt to perform \{action} on a \{value.type_name()} value\{info}",
  )
}

///|
fn string_or_number(value : Value) -> Bytes? {
  match value {
    Integer(number) => Some(@utf8.encode(number.to_string()))
    Float(number) => Some(@utf8.encode(number_text(number)))
    String(bytes) => Some(bytes)
    _ => None
  }
}

///|
pub fn State::tostring(self : State, value : Value) -> Bytes raise LuaError {
  let callable = self.metafield(value, b"__tostring")
  if !(callable is Nil) {
    let rendered = self.meta_result(callable, [value])
    if string_or_number(rendered) is Some(bytes) {
      return bytes
    }
    raise self.failure("'__tostring' must return a string")
  }
  if string_or_number(value) is Some(bytes) {
    return bytes
  }
  match value {
    Nil => b"nil"
    Boolean(true) => b"true"
    Boolean(false) => b"false"
    _ => {
      let name = self
        .metafield(value, b"__name")
        .as_string()
        .unwrap_or(
          match value {
            Userdata(data) => data.type_name
            _ => value.type_name()
          },
        )
      let address = value.identity().unwrap_or(0UL).to_string(radix=16)
      @utf8.encode("\{name}: 0x\{address}")
    }
  }
}

///|
pub fn State::tonumber(_self : State, value : Value) -> Value {
  match value {
    Integer(_) | Float(_) => value
    String(bytes) =>
      match @syntax.parse_number(bytes) {
        Some(@syntax.Number::Int(number)) => Integer(number)
        Some(@syntax.Number::Float(number)) => Float(number)
        None => Nil
      }
    _ => Nil
  }
}
