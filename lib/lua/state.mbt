// MoonRoute infrastructure, no OSRM source.

///|
/// A fully initialized interpreter and its host bindings.
pub struct State {
  priv vm : @vm.State
}

///|
pub fn new_state() -> State {
  let vm = @vm.State::new()
  @stdlib.open_all(vm)
  { vm, }
}

///|
pub fn State::new() -> State {
  new_state()
}

///|
pub fn State::get_global(self : State, name : String) -> Value {
  self.vm.get_global(name)
}

///|
pub fn State::set_global_value(
  self : State,
  name : String,
  value : Value,
) -> Unit {
  self.vm.set_global(name, value)
}

///|
pub fn State::set_global(self : State, name : String, value : Value) -> Unit {
  self.set_global_value(name, value)
}

///|
pub fn State::globals(self : State) -> Table {
  self.vm.globals()
}

///|
pub fn State::register_function(
  self : State,
  name : String,
  f : (Args) -> Array[Value] raise LuaError,
) -> Unit {
  self.set_global_value(
    name,
    Value::native(name, (_, values) => f(Args::new(name, values))),
  )
}

///|
pub fn State::register_enum(
  self : State,
  name : String,
  entries : Array[(String, Int32)],
) -> Unit {
  let table = Table::new()
  for (key, value) in entries {
    table.set_str(key, ToLua::to_lua(value))
  }
  table.freeze(name)
  self.set_global_value(name, Value::Table(table))
}

///|
pub fn State::set_file_reader(self : State, f : (String) -> Bytes?) -> Unit {
  self.vm.set_file_reader(f)
}

///|
pub fn State::set_getenv(self : State, f : (String) -> String?) -> Unit {
  self.vm.set_getenv(f)
}

///|
pub fn State::set_stdout(self : State, f : (Bytes) -> Unit) -> Unit {
  self.vm.set_stdout(f)
}

///|
pub fn State::set_stderr(self : State, f : (Bytes) -> Unit) -> Unit {
  self.vm.set_stderr(f)
}

///|
pub fn State::take_stdout(self : State) -> Bytes {
  self.vm.take_stdout()
}

///|
pub fn State::take_stderr(self : State) -> Bytes {
  self.vm.take_stderr()
}

///|
pub fn State::set_max_call_depth(self : State, depth : Int32) -> Unit {
  self.vm.set_max_call_depth(depth)
}

///|
pub fn State::do_string(
  self : State,
  source : Bytes,
  name : String,
) -> Array[Value] raise LuaError {
  self.vm.do_string(source, name)
}

///|
pub fn State::load(
  self : State,
  source : Bytes,
  name : String,
  env? : Table,
) -> Value raise LuaError {
  self.vm.load(source, name, env?)
}

///|
pub fn State::run_file(
  self : State,
  path : String,
) -> Array[Value] raise LuaError {
  guard self.vm.read_file(path) is Some(source) else {
    raise binding_error("cannot open \{path}")
  }
  self.do_string(source, "@" + path)
}

///|
pub fn State::add_script_dir(self : State, dir : String) -> Unit raise LuaError {
  let package_value = self.get_global("package")
  let key = Value::str("path")
  let previous : String = FromLua::from_lua(self.index(package_value, key))
  self.set_index(package_value, key, Value::str(dir + "/?.lua;" + previous))
}

///|
pub fn State::call(
  self : State,
  f : Value,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  self.vm.call(f, args)
}

///|
pub fn State::protected_call(
  self : State,
  f : Value,
  args : Array[Value],
) -> Result[Array[Value], LuaError] {
  Ok(self.call(f, args)) catch {
    err => Err(err)
  }
}

///|
pub fn State::index(
  self : State,
  value : Value,
  key : Value,
) -> Value raise LuaError {
  self.vm.index(value, key)
}

///|
pub fn State::set_index(
  self : State,
  object : Value,
  key : Value,
  value : Value,
) -> Unit raise LuaError {
  self.vm.set_index(object, key, value)
}

///|
pub fn State::tostring(self : State, value : Value) -> Bytes raise LuaError {
  self.vm.tostring(value)
}

///|
pub fn State::equals(self : State, a : Value, b : Value) -> Bool raise LuaError {
  self.vm.equals(a, b)
}

///|
pub fn State::len(self : State, value : Value) -> Value raise LuaError {
  self.vm.len(value)
}

///|
pub fn State::vm(self : State) -> @vm.State {
  self.vm
}

///|
pub fn table_entries(table : Table) -> Iter[(Value, Value)] {
  table.entries_in_order().iter()
}

///|
pub fn error_trace(error : LuaError) -> String {
  let LuaError(_, trace) = error
  trace
}
