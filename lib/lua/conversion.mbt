// MoonRoute infrastructure, no OSRM source.

///|
pub using @vm {type Value, type Table, type LuaError}

///|
pub(open) trait ToLua {
  fn to_lua(Self) -> Value
}

///|
pub(open) trait FromLua {
  /// Read a Lua value as a host value, checking its type.
  fn from_lua(Value) -> Self raise LuaError
  /// Convert a typed property assignment. Boolean setters use Lua truth values.
  fn from_lua_property(Value) -> Self raise LuaError = _
}

///|
impl FromLua with fn from_lua_property(value) {
  Self::from_lua(value)
}

///|
fn binding_error(message : String) -> LuaError {
  LuaError(Value::str(message), "")
}

///|
fn expected(value : Value, kind : String) -> LuaError {
  binding_error("\{kind} expected, got \{value.type_name()}")
}

///|
pub impl ToLua for Int32 with fn to_lua(self) {
  Value::int(self.to_int64())
}

///|
pub impl ToLua for Int64 with fn to_lua(self) {
  Value::int(self)
}

///|
pub impl ToLua for Double with fn to_lua(self) {
  Value::float(self)
}

///|
pub impl ToLua for Bool with fn to_lua(self) {
  Value::bool(self)
}

///|
pub impl ToLua for String with fn to_lua(self) {
  Value::str(self)
}

///|
pub impl ToLua for Value with fn to_lua(self) {
  self
}

///|
pub impl[T : ToLua] ToLua for T? with fn to_lua(self) {
  match self {
    Some(value) => value.to_lua()
    None => Value::Nil
  }
}

///|
pub impl[T : ToLua] ToLua for Array[T] with fn to_lua(self) {
  let table = Table::new()
  for i, v in self {
    // Positive integer keys always admit insertion.
    table.set(Value::int(i.to_int64() + 1L), v.to_lua()) catch {
      _ => abort("invalid positive array index")
    }
  }
  Value::Table(table)
}

///|
pub impl FromLua for Int64 with fn from_lua(value) {
  match value {
    Integer(n) => n
    Float(n) if n >= -9223372036854775808.0 && n < 9223372036854775808.0 => {
      let integer = n.to_int64()
      if integer.to_double() == n {
        integer
      } else {
        raise expected(value, "integer")
      }
    }
    _ => raise expected(value, "integer")
  }
}

///|
pub impl FromLua for Int32 with fn from_lua(value) {
  let n : Int64 = FromLua::from_lua(value)
  if n < -2147483648L || n > 2147483647L {
    raise binding_error("integer out of range")
  }
  n.to_int()
}

///|
pub impl FromLua for Double with fn from_lua(value) {
  match value {
    Integer(n) => n.to_double()
    Float(n) => n
    _ => raise expected(value, "number")
  }
}

///|
pub impl FromLua for Bool with fn from_lua(value) {
  match value {
    Boolean(flag) => flag
    _ => raise expected(value, "boolean")
  }
}

///|
pub impl FromLua for Bool with fn from_lua_property(value) {
  match value {
    Nil | Boolean(false) => false
    _ => true
  }
}

///|
pub impl FromLua for String with fn from_lua(value) {
  match value.as_string() {
    Some(s) => s
    None => raise expected(value, "string")
  }
}

///|
pub impl FromLua for Value with fn from_lua(value) {
  value
}

///|
pub impl[T : FromLua] FromLua for T? with fn from_lua(value) {
  if value is Nil {
    None
  } else {
    Some(FromLua::from_lua(value))
  }
}

///|
pub impl[T : FromLua] FromLua for T? with fn from_lua_property(value) {
  if value is Nil {
    None
  } else {
    Some(FromLua::from_lua_property(value))
  }
}

///|
pub impl[T : FromLua] FromLua for Array[T] with fn from_lua(value) {
  guard value.as_table() is Some(t) else { raise expected(value, "table") }
  let result = []
  for i in 1L..<=t.len() {
    result.push(FromLua::from_lua(t.get(Value::int(i))))
  }
  result
}
