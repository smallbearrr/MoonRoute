// MoonRoute infrastructure, no OSRM source.

///|
pub struct Args {
  name : String
  values : Array[Value]
}

///|
/// Positions are one-based, excluding the receiver of an instance method.
pub fn Args::new(name : String, values : Array[Value]) -> Args {
  { name, values, }
}

///|
pub fn Args::count(self : Args) -> Int32 {
  self.values.length()
}

///|
/// Convert one native argument without constructing an Args value.
pub fn[T : FromLua] from_lua_argument(
  name : String,
  i : Int32,
  value : Value,
) -> T raise LuaError {
  FromLua::from_lua(value) catch {
    err =>
      raise binding_error("bad argument #\{i} to '\{name}' (\{err.message()})")
  }
}

///|
pub fn Args::value(self : Args, i : Int32) -> Value {
  if i < 1 {
    Value::Nil
  } else {
    self.values.get(i - 1).unwrap_or(Value::Nil)
  }
}

///|
pub fn[T : FromLua] Args::get(self : Args, i : Int32) -> T raise LuaError {
  from_lua_argument(self.name, i, self.value(i))
}

///|
pub fn Args::int(self : Args, i : Int32) -> Int32 raise LuaError {
  self.get(i)
}

///|
pub fn Args::int64(self : Args, i : Int32) -> Int64 raise LuaError {
  self.get(i)
}

///|
pub fn Args::number(self : Args, i : Int32) -> Double raise LuaError {
  self.get(i)
}

///|
pub fn Args::string(self : Args, i : Int32) -> String raise LuaError {
  self.get(i)
}

///|
pub fn Args::bool(self : Args, i : Int32) -> Bool raise LuaError {
  self.get(i)
}

///|
pub fn Args::opt_int(self : Args, i : Int32) -> Int32? raise LuaError {
  self.get(i)
}

///|
pub fn Args::opt_number(self : Args, i : Int32) -> Double? raise LuaError {
  self.get(i)
}

///|
pub fn Args::opt_string(self : Args, i : Int32) -> String? raise LuaError {
  self.get(i)
}

///|
pub fn Args::opt_bool(self : Args, i : Int32) -> Bool? raise LuaError {
  self.get(i)
}

///|
pub fn Args::opt_int64(self : Args, i : Int32) -> Int64? raise LuaError {
  self.get(i)
}
