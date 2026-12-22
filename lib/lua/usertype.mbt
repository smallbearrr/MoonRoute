// MoonRoute infrastructure, no OSRM source.

///|
priv enum Member[T] {
  Method(Value)
  Property((T) -> Value raise LuaError, ((T, Value) -> Unit raise LuaError)?)
}

///|
priv struct Sequence[T] {
  len : (T) -> Int32
  get : (T, Int32) -> Value raise LuaError
}

///|
priv struct StringMap[T] {
  get : (T, String) -> Value raise LuaError
  set : (T, String, Value) -> Unit raise LuaError
}

///|
priv struct BaseLink[T] {
  lookup : (Bytes) -> Member[T]?
  install : (Table, () -> T) -> Unit
  includes : (Value) -> Bool
  extract : (T, Value) -> Bool
  permits_unobserved : (Value) -> Bool
}

///|
priv struct Extractor[T] {
  name : String
  key : Value
  mut extracted : T?
}

///|
priv struct Binding[T] {
  extractor : Extractor[T]
  members : Map[Bytes, Member[T]]
  bases : Array[BaseLink[T]]
  mut sequence : Sequence[T]?
  mut string_map : StringMap[T]?
}

///|
/// Register bases and container behavior before wrapping objects.
pub struct UserType[T] {
  name : String
  priv vm : @vm.State
  priv class_table : Table
  priv binding : Binding[T]
}

///|
pub fn[T] UserType::new(state : State, name : String) -> UserType[T] {
  let class_table = Table::new()
  state.set_global_value(name, Value::Table(class_table))
  {
    vm: state.vm(),
    name,
    class_table,
    binding: {
      extractor: {
        name,
        key: Value::native(name, (_, _) => []),
        extracted: None,
      },
      members: {},
      bases: [],
      sequence: None,
      string_map: None,
    },
  }
}

///|
pub fn[T, R : ToLua + FromLua] UserType::property(
  self : UserType[T],
  name : String,
  getter : (T) -> R raise LuaError,
  setter? : (T, R) -> Unit raise LuaError,
) -> Unit {
  let read = fn(obj) raise LuaError { ToLua::to_lua(getter(obj)) }
  let write = setter.map(fn(f) {
    fn(obj, value) raise LuaError { f(obj, FromLua::from_lua_property(value)) }
  })
  self.binding.members.set(name_bytes(name), Property(read, write))
}

///|
pub fn[T, R : ToLua] UserType::property_raw(
  self : UserType[T],
  name : String,
  getter : (T) -> R raise LuaError,
  setter : (T, Value) -> Unit raise LuaError,
) -> Unit {
  self.binding.members.set(
    name_bytes(name),
    Property(obj => ToLua::to_lua(getter(obj)), Some(setter)),
  )
}

///|
pub fn[T, R : ToLua] UserType::read_only(
  self : UserType[T],
  name : String,
  getter : (T) -> R raise LuaError,
) -> Unit {
  self.binding.members.set(
    name_bytes(name),
    Property(obj => ToLua::to_lua(getter(obj)), None),
  )
}

///|
pub fn[T] UserType::method(
  self : UserType[T],
  name : String,
  f : (T, Args) -> Array[Value] raise LuaError,
) -> Unit {
  let extractor = self.binding.extractor
  let callable = Value::native(name, (vm, values) => {
    let obj = read_method_receiver(extractor, name, vm, values)
    f(obj, Args::new(name, values[1:].to_owned()))
  })
  self.binding.members.set(name_bytes(name), Method(callable))
}

///|
/// Register a method that does not inspect its explicit arguments.
pub fn[T] UserType::method0(
  self : UserType[T],
  name : String,
  f : (T) -> Array[Value] raise LuaError,
) -> Unit {
  let extractor = self.binding.extractor
  let callable = Value::native(name, (vm, values) => {
    let obj = read_method_receiver(extractor, name, vm, values)
    f(obj)
  })
  self.binding.members.set(name_bytes(name), Method(callable))
}

///|
/// Register a method with one raw Lua argument, avoiding an Args allocation.
pub fn[T] UserType::method1(
  self : UserType[T],
  name : String,
  f : (T, Value) -> Array[Value] raise LuaError,
) -> Unit {
  let extractor = self.binding.extractor
  let callable = Value::native(name, (vm, values) => {
    let obj = read_method_receiver(extractor, name, vm, values)
    f(obj, values.get(1).unwrap_or(Value::Nil))
  })
  self.binding.members.set(name_bytes(name), Method(callable))
}

///|
/// Register a method with two raw Lua arguments, avoiding an Args allocation.
pub fn[T] UserType::method2(
  self : UserType[T],
  name : String,
  f : (T, Value, Value) -> Array[Value] raise LuaError,
) -> Unit {
  let extractor = self.binding.extractor
  let callable = Value::native(name, (vm, values) => {
    let obj = read_method_receiver(extractor, name, vm, values)
    f(
      obj,
      values.get(1).unwrap_or(Value::Nil),
      values.get(2).unwrap_or(Value::Nil),
    )
  })
  self.binding.members.set(name_bytes(name), Method(callable))
}

///|
/// Register a method with two raw arguments and one result. The callback
/// must neither reenter Lua nor observe its state or perform other observable
/// effects. Errors must be independent of the VM stack. Ordinary calls still
/// use the regular framed method and preserve all supplied arguments.
pub fn[T] UserType::method2_unobserved(
  self : UserType[T],
  name : String,
  f : (T, Value, Value) -> Value raise LuaError,
) -> Unit {
  let extractor = self.binding.extractor
  let ordinary = fn(vm, values) raise LuaError {
    let obj = read_method_receiver(extractor, name, vm, values)
    [
      f(
        obj,
        values.get(1).unwrap_or(Value::Nil),
        values.get(2).unwrap_or(Value::Nil),
      ),
    ]
  }
  let single = fn(
    binding : &@vm.UserdataBinding,
    first,
    second,
  ) raise LuaError {
    if !binding.extract_unobserved(extractor.key) {
      return None
    }
    let obj = extractor.extracted
    extractor.extracted = None
    match obj {
      Some(obj) => Some(f(obj, first, second))
      None => None
    }
  }
  let callable = Value::native_bound_single(
    name, ordinary, binding_owner, single,
  )
  self.binding.members.set(name_bytes(name), Method(callable))
}

///|
fn[T] read_method_receiver(
  extractor : Extractor[T],
  name : String,
  vm : @vm.State,
  values : Array[Value],
) -> T raise LuaError {
  let receiver = values.get(0).unwrap_or(Value::Nil)
  extractor.read(vm, receiver) catch {
    _ =>
      raise binding_error(
        "bad self to '\{name}' (\{extractor.name} expected, use ':' or pass the receiver)",
      )
  }
}

///|
pub fn[T] UserType::overload(
  self : UserType[T],
  name : String,
  options : Array[Overload[T, Array[Value]]],
) -> Unit {
  self.method(name, (obj, args) => dispatch_overload(name, options, obj, args))
}

///|
pub fn[T] UserType::static_fn(
  self : UserType[T],
  name : String,
  f : (Args) -> Array[Value] raise LuaError,
) -> Unit {
  let function = Value::native(name, (_, values) => f(Args::new(name, values)))
  self.class_table.set_str(name, function)
  self.binding.members.set(name_bytes(name), Method(function))
}

///|
pub fn[T] UserType::constructors(
  self : UserType[T],
  options : Array[Overload[Unit, T]],
) -> Unit {
  let binding = self.binding
  let name = self.name + ".new"
  self.class_table.set_str(
    "new",
    Value::native(name, (_, values) => {
      let args = Args::new(name, values)
      [binding.wrap(dispatch_overload(name, options, (), args))]
    }),
  )
}

///|
fn[T] Binding::find_member(self : Binding[T], name : Bytes) -> Member[T]? {
  if self.members.get(name) is Some(entry) {
    return Some(entry)
  }
  for base in self.bases {
    if (base.lookup)(name) is Some(entry) {
      return Some(entry)
    }
  }
  None
}

///|
fn name_bytes(name : String) -> Bytes {
  Value::str(name).as_bytes().unwrap()
}

///|
fn[T] Binding::includes(self : Binding[T], key : Value) -> Bool {
  self.extractor.key.raw_equal(key) ||
  self.bases.any(base => (base.includes)(key))
}

///|
/// Resolve the parent from the current child whenever an inherited member is
/// used or the userdata is unwrapped as the base type.
pub fn[T, P] UserType::base(
  self : UserType[T],
  parent : UserType[P],
  as_parent : (T) -> P,
) -> Unit raise LuaError {
  self.add_base(parent, as_parent, false)
}

///|
/// Register a base projection that neither reenters Lua nor observes its
/// state or performs other observable effects.
pub fn[T, P] UserType::base_unobserved(
  self : UserType[T],
  parent : UserType[P],
  as_parent : (T) -> P,
) -> Unit raise LuaError {
  self.add_base(parent, as_parent, true)
}

///|
fn[T, P] UserType::add_base(
  self : UserType[T],
  parent : UserType[P],
  as_parent : (T) -> P,
  unobserved : Bool,
) -> Unit raise LuaError {
  let base = parent.binding
  if base.includes(self.binding.extractor.key) {
    raise binding_error("inheritance cycle for \{self.name}")
  }
  self.binding.bases.push({
    lookup: name => {
      base
      .find_member(name)
      .map(entry => {
        match entry {
          Method(callable) => Method(callable)
          Property(get, set) =>
            Property(
              obj => get(as_parent(obj)),
              set.map(write => (obj, value) => write(as_parent(obj), value)),
            )
        }
      })
    },
    install: (meta, get_obj) => {
      base.install_extractors(meta, () => as_parent(get_obj()))
    },
    includes: key => base.includes(key),
    extract: (obj, key) => base.extract(as_parent(obj), key),
    permits_unobserved: key => unobserved && base.permits_unobserved(key),
  })
}

///|
/// get_at receives a zero-based host index. Lua indices start at one.
pub fn[T, R : ToLua] UserType::sequence(
  self : UserType[T],
  len : (T) -> Int32,
  get_at : (T, Int32) -> R raise LuaError,
) -> Unit {
  self.binding.sequence = Some({
    len,
    get: (obj, index) => ToLua::to_lua(get_at(obj, index)),
  })
}

///|
pub fn[T, R : ToLua] UserType::string_map(
  self : UserType[T],
  get : (T, String) -> R raise LuaError,
  set : (T, String, Value) -> Unit raise LuaError,
) -> Unit {
  self.binding.string_map = Some({
    get: (obj, key) => ToLua::to_lua(get(obj, key)),
    set,
  })
}

///|
fn[T] Binding::install_extractors(
  self : Binding[T],
  meta : Table,
  get_obj : () -> T,
) -> Unit {
  let extractor = self.extractor
  if !(meta.get(extractor.key) is Nil) {
    return
  }
  // The private closure owns the reference for the lifetime of the userdata.
  let read = Value::native(extractor.name, (_, _) => {
    extractor.extracted = Some(get_obj())
    []
  })
  meta.set(extractor.key, read) catch {
    _ => abort("function keys are valid")
  }
  for base in self.bases {
    (base.install)(meta, get_obj)
  }
}

///|
/// Match the first depth-first installation of a private key. Only convert
/// along the selected path, since a parent projection can run host code.
fn[T] Binding::extract(self : Binding[T], obj : T, key : Value) -> Bool {
  if self.extractor.key.raw_equal(key) {
    self.extractor.extracted = Some(obj)
    return true
  }
  for base in self.bases {
    if (base.includes)(key) {
      return (base.extract)(obj, key)
    }
  }
  false
}

///|
fn[T] Binding::permits_unobserved(self : Binding[T], key : Value) -> Bool {
  if self.extractor.key.raw_equal(key) {
    return true
  }
  // Check the first matching path before any projection runs.
  for base in self.bases {
    if (base.includes)(key) {
      return (base.permits_unobserved)(key)
    }
  }
  false
}

///|
fn[T] Extractor::lookup(self : Extractor[T], value : Value) -> Value {
  match value {
    Userdata(data) =>
      data.get_metatable().map(meta => meta.get(self.key)).unwrap_or(Value::Nil)
    _ => Value::Nil
  }
}

///|
fn[T] Extractor::read(
  self : Extractor[T],
  vm : @vm.State,
  value : Value,
) -> T raise LuaError {
  if value is Userdata(data) && data.binding(binding_owner) is Some(binding) {
    if !binding.extract(self.key) {
      raise expected(value, self.name)
    }
  } else if self.lookup(value) is Function(Native(native)) {
    // This is a private data access, so it consumes no Lua call frame.
    ignore((native.f)(vm, []))
  } else {
    raise expected(value, self.name)
  }
  let obj = self.extracted
  self.extracted = None
  if obj is Some(obj) {
    return obj
  }
  raise expected(value, self.name)
}

///|
pub fn[T] UserType::unwrap(
  self : UserType[T],
  value : Value,
) -> T raise LuaError {
  self.binding.extractor.read(self.vm, value)
}

///|
pub fn[T] UserType::parameter(self : UserType[T]) -> Parameter {
  let extractor = self.binding.extractor
  Parameter::new(self.name, value => {
    if value is Userdata(data) && data.binding(binding_owner) is Some(binding) {
      return binding.accepts(extractor.key)
    }
    extractor.lookup(value) is Function(Native(_))
  })
}

///|
fn[T] Binding::read(
  self : Binding[T],
  obj : T,
  key : Value,
) -> @vm.UserdataRead {
  if key is String(bytes) {
    match self.find_member(bytes) {
      Some(Method(callable)) => return Immediate(callable)
      Some(Property(get, _)) => return Callback(() => get(obj))
      None => ()
    }
    if self.string_map is Some(mapping) {
      return Callback(() => (mapping.get)(obj, FromLua::from_lua(key)))
    }
  }
  if self.sequence is Some(seq) {
    return Callback(() => {
      let i : Int32 = FromLua::from_lua(key) catch { _ => return Value::Nil }
      if i >= 1 && i <= (seq.len)(obj) {
        (seq.get)(obj, i - 1)
      } else {
        Value::Nil
      }
    })
  }
  Immediate(Value::Nil)
}

///|
fn[T] Binding::write(
  self : Binding[T],
  obj : T,
  key : Value,
  value : Value,
) -> Unit raise LuaError {
  if key is String(bytes) {
    match self.find_member(bytes) {
      Some(Property(_, Some(set))) => set(obj, value)
      Some(_) => {
        let name : String = FromLua::from_lua(key)
        raise binding_error("member '\{name}' is read-only")
      }
      None if self.string_map is Some(mapping) => {
        let name : String = FromLua::from_lua(key)
        (mapping.set)(obj, name, value)
      }
      None => {
        let name : String = FromLua::from_lua(key)
        raise binding_error(
          "unknown member '\{name}' of \{self.extractor.name}",
        )
      }
    }
  } else {
    raise binding_error("invalid member key for \{self.extractor.name}")
  }
}

///|
pub fn[T] UserType::wrap(self : UserType[T], obj : T) -> Value {
  self.binding.wrap(obj)
}

///|
/// Wrap an object whose type registration is complete. Only metatable
/// observation or other meta operations need to build its per-object table.
pub fn[T] UserType::wrap_lazy(self : UserType[T], obj : T) -> Value {
  let receiver = BoundObject::{ binding: self.binding, obj, }
  Value::userdata(
    @vm.Userdata::with_binding(self.name, binding_owner, receiver),
  )
}

///|
/// Keep extractor keys within this binding implementation.
let binding_owner : Table = Table::new()

///|
priv struct BoundObject[T] {
  binding : Binding[T]
  obj : T
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn metatable(self) {
  self.binding.object_metatable(self.obj)
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn lookup(self, key) {
  self.binding.read(self.obj, key)
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn write(self, key, value) {
  self.binding.write(self.obj, key, value)
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn accepts(self, key) {
  self.binding.includes(key)
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn extract(self, key) {
  self.binding.extract(self.obj, key)
}

///|
impl[T] @vm.UserdataBinding for BoundObject[T] with fn extract_unobserved(
  self,
  key,
) {
  self.binding.permits_unobserved(key) && self.binding.extract(self.obj, key)
}

///|
fn[T] Binding::wrap(self : Binding[T], obj : T) -> Value {
  Value::userdata(
    @vm.Userdata::new(
      self.extractor.name,
      0UL,
      Some(self.object_metatable(obj)),
    ),
  )
}

///|
fn[T] Binding::object_metatable(self : Binding[T], obj : T) -> Table {
  let name = self.extractor.name
  let meta = Table::new()
  meta.set_str("__name", Value::str(name))
  meta.set_str("__metatable", Value::str(name))
  self.install_extractors(meta, () => obj)
  meta.set_str(
    "__index",
    Value::native(name + ".__index", (_, args) => {
      match self.read(obj, args.get(1).unwrap_or(Value::Nil)) {
        Immediate(value) => [value]
        Callback(get) => [get()]
      }
    }),
  )
  meta.set_str(
    "__newindex",
    Value::native(name + ".__newindex", (_, args) => {
      self.write(
        obj,
        args.get(1).unwrap_or(Value::Nil),
        args.get(2).unwrap_or(Value::Nil),
      )
      []
    }),
  )
  if self.sequence is Some(seq) {
    meta.set_str(
      "__len",
      Value::native(name + ".__len", fn(_, _) {
        [Value::int((seq.len)(obj).to_int64())]
      }),
    )
    meta.set_str(
      "__pairs",
      Value::native(name + ".__pairs", fn(_, _) {
        let next = Value::native("iterator", (_, args) => {
          let previous : Int32 = FromLua::from_lua(
            args.get(1).unwrap_or(Value::Nil),
          )
          if previous < 0 || previous >= (seq.len)(obj) {
            [Value::Nil]
          } else {
            [Value::int(previous.to_int64() + 1L), (seq.get)(obj, previous)]
          }
        })
        [next, Value::Nil, Value::int(0L)]
      }),
    )
  }
  meta
}
