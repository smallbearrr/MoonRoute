// MoonRoute infrastructure, no OSRM source.

///|
pub struct Parameter {
  name : String
  accepts : (Value) -> Bool
}

///|
pub fn Parameter::new(name : String, accepts : (Value) -> Bool) -> Parameter {
  { name, accepts, }
}

///|
pub fn Parameter::int() -> Parameter {
  Parameter::new("integer", fn(value) {
    let result : Result[Int32, LuaError] = Ok(FromLua::from_lua(value)) catch {
      err => Err(err)
    }
    result is Ok(_)
  })
}

///|
pub fn Parameter::int64() -> Parameter {
  Parameter::new("integer", fn(value) {
    let result : Result[Int64, LuaError] = Ok(FromLua::from_lua(value)) catch {
      err => Err(err)
    }
    result is Ok(_)
  })
}

///|
pub fn Parameter::number() -> Parameter {
  Parameter::new("number", fn(value) {
    value is Integer(_) || value is Float(_)
  })
}

///|
pub fn Parameter::string() -> Parameter {
  Parameter::new("string", fn(value) { value is String(_) })
}

///|
pub fn Parameter::bool() -> Parameter {
  Parameter::new("boolean", fn(value) { value is Boolean(_) })
}

///|
pub fn Parameter::any() -> Parameter {
  Parameter::new("value", fn(_) { true })
}

///|
pub fn Parameter::table() -> Parameter {
  Parameter::new("table", fn(value) { value is Table(_) })
}

///|
pub fn Parameter::optional(self : Parameter) -> Parameter {
  Parameter::new(self.name + "?", fn(value) {
    value is Nil || (self.accepts)(value)
  })
}

///|
pub struct Overload[T, R] {
  parameters : Array[Parameter]
  invoke : (T, Args) -> R raise LuaError
}

///|
pub fn[T, R] Overload::new(
  parameters : Array[Parameter],
  f : (T, Args) -> R raise LuaError,
) -> Overload[T, R] {
  { parameters, invoke: f, }
}

///|
fn[T, R] dispatch_overload(
  name : String,
  options : Array[Overload[T, R]],
  receiver : T,
  args : Args,
) -> R raise LuaError {
  for option in options {
    if option.parameters.length() != args.count() {
      continue
    }
    let mut matches = true
    for i, param in option.parameters {
      if !(param.accepts)(args.value(i + 1)) {
        matches = false
        break
      }
    }
    if matches {
      return (option.invoke)(receiver, args)
    }
  }
  let signatures = options.map(fn(option) {
    "(" + option.parameters.map(fn(p) { p.name }).join(", ") + ")"
  })
  let actual = args.values.map(fn(v) {
    match v.as_userdata() {
      Some(u) => u.type_name()
      None => v.type_name()
    }
  })
  raise binding_error(
    "no matching overload for '\{name}' (\{actual.join(", ")}); expected \{signatures.join(" or ")}",
  )
}
