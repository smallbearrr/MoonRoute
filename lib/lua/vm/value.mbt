// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum Value {
  Nil
  Boolean(Bool)
  Integer(Int64)
  Float(Double)
  String(Bytes)
  Table(Table)
  Function(Callable)
  Userdata(Userdata)
}

///|
pub type NativeFunction = (State, Array[Value]) -> Array[Value] raise LuaError

///|
pub enum Callable {
  Native(NativeFunctionRecord)
  Lua(LuaClosure)
}

///|
pub struct LuaClosure {
  id : UInt64
  proto : @syntax.FuncProto
  chunk : String
  environment : Cell
  upvalues : Array[Cell]
}

///|
pub struct Cell {
  priv mut value : RuntimeValue
}

///|
pub fn Cell::get(self : Cell) -> Value {
  self.value.to_value()
}

///|
/// A host can retain typed objects by storing them in a map keyed by this handle.
pub struct Userdata {
  id : UInt64
  type_name : String
  payload : UInt64
  mut metatable : Table?
  priv mut pending : PendingMetatable?
}

///|
priv enum PendingMetatable {
  Factory(() -> Table)
  Bound(Table, &UserdataBinding)
}

///|
/// Lookup may return a registered value without entering host code. Any
/// observable work, including conversion errors, must run in the callback.
pub(all) enum UserdataRead {
  Immediate(Value)
  Callback(() -> Value raise LuaError)
}

///|
/// A binding owns an opaque receiver until its actual metatable is needed.
/// Lookup and extractor membership checks must have no observable effects.
pub(open) trait UserdataBinding {
  fn metatable(Self) -> Table
  fn lookup(Self, Value) -> UserdataRead
  fn write(Self, Value, Value) -> Unit raise LuaError
  fn accepts(Self, Value) -> Bool
  fn extract(Self, Value) -> Bool
}

///|
pub(all) suberror LuaError {
  LuaError(Value, String)
}

///|
pub fn LuaError::message(self : LuaError) -> String {
  match self {
    LuaError(String(bytes), _) => @utf8.decode_lossy(bytes)
    LuaError(Integer(number), _) => number.to_string()
    LuaError(Float(number), _) => number_text(number)
    LuaError(value, _) => "(error object is a \{value.type_name()} value)"
  }
}

///|
let next_identity : @ref.Ref[UInt64] = { val: 0UL, }

///|
fn new_identity() -> UInt64 {
  next_identity.val += 1UL
  next_identity.val
}

///|
pub fn Value::nil() -> Value {
  Nil
}

///|
let lua_true : Value = Boolean(true)

///|
let lua_false : Value = Boolean(false)

///|
pub fn Value::bool(value : Bool) -> Value {
  if value {
    lua_true
  } else {
    lua_false
  }
}

///|
pub fn Value::int(value : Int64) -> Value {
  Integer(value)
}

///|
pub fn Value::float(value : Double) -> Value {
  Float(value)
}

///|
pub fn Value::str(value : String) -> Value {
  String(@utf8.encode(value))
}

///|
pub fn Value::bytes(value : Bytes) -> Value {
  String(value)
}

///|
pub fn Value::native(name : String, f : NativeFunction) -> Value {
  Function(
    Native({ id: new_identity(), name, f, preserves_call_frames: true, }),
  )
}

///|
pub fn Value::native_reusable(name : String, f : NativeFunction) -> Value {
  Function(
    Native({ id: new_identity(), name, f, preserves_call_frames: false, }),
  )
}

///|
pub struct NativeFunctionRecord {
  id : UInt64
  name : String
  f : NativeFunction
  priv preserves_call_frames : Bool
}

///|
fn Value::lua(
  proto : @syntax.FuncProto,
  chunk : String,
  environment : Cell,
  upvalues : Array[Cell],
) -> Value {
  Function(Lua({ id: new_identity(), proto, chunk, environment, upvalues, }))
}

///|
pub fn Value::userdata(value : Userdata) -> Value {
  Userdata(value)
}

///|
pub fn Userdata::new(
  type_name : String,
  payload : UInt64,
  metatable : Table?,
) -> Userdata {
  { id: new_identity(), type_name, payload, metatable, pending: None, }
}

///|
/// Defer building an object's metatable until Lua or the host accesses it.
pub fn Userdata::with_lazy_metatable(
  type_name : String,
  payload : UInt64,
  make_metatable : () -> Table,
) -> Userdata {
  {
    id: new_identity(),
    type_name,
    payload,
    metatable: None,
    pending: Some(Factory(make_metatable)),
  }
}

///|
/// Only the owner can retrieve the binding for private receiver extraction.
pub fn Userdata::with_binding(
  type_name : String,
  owner : Table,
  binding : &UserdataBinding,
) -> Userdata {
  {
    id: new_identity(),
    type_name,
    payload: 0UL,
    metatable: None,
    pending: Some(Bound(owner, binding)),
  }
}

///|
fn Userdata::active_binding(self : Userdata) -> &UserdataBinding? {
  if self.pending is Some(Bound(_, binding)) {
    if self.metatable is None {
      return Some(binding)
    }
    // A host installed its own table before the first observation.
    self.pending = None
  }
  None
}

///|
pub fn Userdata::binding(self : Userdata, owner : Table) -> &UserdataBinding? {
  if self.pending is Some(Bound(token, _)) && physical_equal(token, owner) {
    self.active_binding()
  } else {
    None
  }
}

///|
pub fn Userdata::payload(self : Userdata) -> UInt64 {
  self.payload
}

///|
pub fn Userdata::type_name(self : Userdata) -> String {
  self.type_name
}

///|
pub fn Userdata::get_metatable(self : Userdata) -> Table? {
  match self.pending {
    Some(Factory(make)) => {
      self.metatable = Some(make())
      self.pending = None
    }
    Some(Bound(_, binding)) => {
      self.pending = None
      if self.metatable is None {
        self.metatable = Some(binding.metatable())
      }
    }
    None => ()
  }
  self.metatable
}

///|
/// Replacing or removing a metatable also cancels any pending binding, even
/// if the host has never requested the original table.
pub fn Userdata::set_metatable(self : Userdata, table : Table?) -> Unit {
  self.pending = None
  self.metatable = table
}

///|
pub fn Value::type_name(self : Value) -> String {
  match self {
    Nil => "nil"
    Boolean(_) => "boolean"
    Integer(_) | Float(_) => "number"
    String(_) => "string"
    Table(_) => "table"
    Function(_) => "function"
    Userdata(_) => "userdata"
  }
}

///|
pub fn Value::as_bool(self : Value) -> Bool? {
  if self is Boolean(value) {
    Some(value)
  } else {
    None
  }
}

///|
pub fn Value::as_int(self : Value) -> Int64? {
  if self is Integer(value) {
    Some(value)
  } else {
    None
  }
}

///|
pub fn Value::as_float(self : Value) -> Double? {
  if self is Float(value) {
    Some(value)
  } else {
    None
  }
}

///|
pub fn Value::as_bytes(self : Value) -> Bytes? {
  if self is String(value) {
    Some(value)
  } else {
    None
  }
}

///|
pub fn Value::as_string(self : Value) -> String? {
  self.as_bytes().map(fn(value) { @utf8.decode_lossy(value) })
}

///|
pub fn Value::as_table(self : Value) -> Table? {
  if self is Table(value) {
    Some(value)
  } else {
    None
  }
}

///|
pub fn Value::as_userdata(self : Value) -> Userdata? {
  if self is Userdata(value) {
    Some(value)
  } else {
    None
  }
}

///|
fn Value::identity(self : Value) -> UInt64? {
  match self {
    Table(value) => Some(value.id)
    Function(Lua(value)) => Some(value.id)
    Function(Native(value)) => Some(value.id)
    Userdata(value) => Some(value.id)
    _ => None
  }
}

///|
pub fn Value::raw_equal(self : Value, other : Value) -> Bool {
  match (self, other) {
    (Nil, Nil) => true
    (Boolean(a), Boolean(b)) => a == b
    (Integer(a), Integer(b)) => a == b
    (Float(a), Float(b)) => a == b
    (Integer(a), Float(b)) | (Float(b), Integer(a)) =>
      exact_integer(b) == Some(a)
    (String(a), String(b)) => physical_equal(a, b) || a == b
    _ =>
      match self.identity() {
        Some(id) => other.identity() == Some(id)
        None => false
      }
  }
}

///|
fn truthy(value : Value) -> Bool {
  match value {
    Nil | Boolean(false) => false
    _ => true
  }
}
