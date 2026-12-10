// Ported from Lua 5.4.7 (MIT): lua/src/ldo.c, lua/src/ldebug.c

///|
pub struct State {
  global_table : Table
  mut output : @buffer.Buffer
  mut error_output : @buffer.Buffer
  mut stdout : ((Bytes) -> Unit)?
  mut stderr : ((Bytes) -> Unit)?
  mut file_reader : (String) -> Bytes?
  mut getenv_callback : (String) -> String?
  mut max_call_depth : Int32
  mut string_metatable : Table?
  calls : Array[CallFrame]
  next_iterator : Value
  ipairs_iterator : Value
}

///|
pub struct CallFrame {
  chunk : String?
  name : String?
  is_method : Bool
  values : Array[Value]
  mut line : Int32
}

///|
priv struct Invocation {
  target : Value
  arguments : Array[Value]
  name : String?
  is_method : Bool
  info : String
}

///|
pub fn State::new() -> State {
  let state : State = {
    global_table: Table::new(),
    output: @buffer.Buffer(),
    error_output: @buffer.Buffer(),
    stdout: None,
    stderr: None,
    file_reader: fn(_) { None },
    getenv_callback: fn(_) { None },
    max_call_depth: 200,
    string_metatable: None,
    calls: [],
    next_iterator: Value::native("next", base_next),
    ipairs_iterator: Value::native("ipairs iterator", ipairs_next),
  }
  state.open_base()
  state
}

///|
pub fn State::globals(self : State) -> Table {
  self.global_table
}

///|
pub fn State::get_global(self : State, name : String) -> Value {
  self.global_table.get_str(name)
}

///|
pub fn State::set_global(self : State, name : String, value : Value) -> Unit {
  self.global_table.set_str(name, value)
}

///|
pub fn State::set_stdout(self : State, f : (Bytes) -> Unit) -> Unit {
  self.stdout = Some(f)
}

///|
pub fn State::write_stdout(self : State, bytes : Bytes) -> Unit {
  match self.stdout {
    Some(write) => write(bytes)
    None => self.output.write_bytesview(bytes)
  }
}

///|
pub fn State::take_stdout(self : State) -> Bytes {
  let result = self.output.to_bytes()
  self.output = @buffer.Buffer()
  result
}

///|
pub fn State::set_stderr(self : State, f : (Bytes) -> Unit) -> Unit {
  self.stderr = Some(f)
}

///|
pub fn State::write_stderr(self : State, bytes : Bytes) -> Unit {
  match self.stderr {
    Some(write) => write(bytes)
    None => self.error_output.write_bytesview(bytes)
  }
}

///|
pub fn State::take_stderr(self : State) -> Bytes {
  let result = self.error_output.to_bytes()
  self.error_output = @buffer.Buffer()
  result
}

///|
pub fn State::set_file_reader(self : State, f : (String) -> Bytes?) -> Unit {
  self.file_reader = f
}

///|
pub fn State::read_file(self : State, path : String) -> Bytes? {
  (self.file_reader)(path)
}

///|
pub fn State::set_getenv(self : State, f : (String) -> String?) -> Unit {
  self.getenv_callback = f
}

///|
pub fn State::getenv(self : State, name : String) -> String? {
  (self.getenv_callback)(name)
}

///|
pub fn State::set_max_call_depth(self : State, value : Int32) -> Unit {
  self.max_call_depth = value.max(1)
}

///|
pub fn State::set_string_metatable(self : State, table : Table?) -> Unit {
  self.string_metatable = table
}

///|
pub fn State::load(
  self : State,
  source : Bytes,
  chunkname : String,
  env? : Table,
) -> Value raise LuaError {
  self.load_environment(
    source,
    chunkname,
    Table(env.unwrap_or(self.global_table)),
  )
}

///|
fn State::load_environment(
  _self : State,
  source : Bytes,
  chunkname : String,
  env : Value,
) -> Value raise LuaError {
  let chunk = @syntax.parse(source, chunkname) catch {
    @syntax.SyntaxError(message) => raise LuaError(Value::str(message), "")
  }
  let environment : Cell = { value: env, }
  let upvalues = chunk.main.upvalues.map(fn(_) { environment })
  Value::lua(
    chunk.main,
    @syntax.chunk_display_name(chunkname),
    environment,
    upvalues,
  )
}

///|
pub fn State::do_string(
  self : State,
  source : Bytes,
  chunkname : String,
) -> Array[Value] raise LuaError {
  self.call(self.load(source, chunkname), [])
}

///|
pub fn State::call(
  self : State,
  function : Value,
  args : Array[Value],
) -> Array[Value] raise LuaError {
  self.invoke({
    target: function,
    arguments: args,
    name: None,
    is_method: false,
    info: "",
  })
}

///|
fn State::invoke(
  self : State,
  request : Invocation,
) -> Array[Value] raise LuaError {
  if self.calls.length() >= self.max_call_depth {
    raise self.failure("stack overflow")
  }
  let depth = self.calls.length()
  let result = self.dispatch(request, depth) catch {
    LuaError(value, trace) => {
      let trace = if trace == "" { self.traceback() } else { trace }
      while self.calls.length() > depth {
        ignore(self.calls.pop())
      }
      raise LuaError(value, trace)
    }
  }
  while self.calls.length() > depth {
    ignore(self.calls.pop())
  }
  result
}

///|
fn State::dispatch(
  self : State,
  request : Invocation,
  depth : Int32,
) -> Array[Value] raise LuaError {
  let mut invocation = request
  while true {
    let mut target = invocation.target
    let mut args = invocation.arguments
    for _ in 0..<2000 {
      if target is Function(_) {
        break
      }
      let callable = self.metafield(target, "__call")
      if callable is Nil {
        raise self.failure(
          "attempt to call a \{target.type_name()} value\{invocation.info}",
        )
      }
      args = [target, ..args]
      target = callable
    }
    let context : CallFrame = match target {
      Function(Native(native)) =>
        {
          chunk: None,
          name: Some(invocation.name.unwrap_or(native.name)),
          is_method: invocation.is_method,
          values: args,
          line: 0,
        }
      Function(Lua(closure)) =>
        {
          chunk: Some(closure.chunk),
          name: invocation.name,
          is_method: invocation.is_method,
          values: [],
          line: closure.proto.start_line,
        }
      _ => raise self.failure("'__call' chain too long; possible loop")
    }
    if self.calls.length() == depth || target is Function(Native(_)) {
      self.calls.push(context)
    } else {
      self.calls[depth] = context
    }
    match target {
      Function(Native(native)) => return (native.f)(self, args)
      Function(Lua(closure)) =>
        match self.execute(closure, args) {
          Returned(values) => return values
          Tail(next) => invocation = next
          _ => return []
        }
      _ => return []
    }
  }
  []
}

///|
fn State::set_line(self : State, line : Int32) -> Unit {
  if self.calls.get(self.calls.length() - 1) is Some(frame) {
    frame.line = line
  }
}

///|
fn State::location(self : State, index : Int32) -> String {
  match self.calls.get(index) {
    Some({ chunk: Some(chunk), line, .. }) => "\{chunk}:\{line}: "
    _ => ""
  }
}

///|
fn State::traceback(self : State) -> String {
  let out = StringBuilder()
  for at = self.calls.length() - 1; at >= 0; at = at - 1 {
    let frame = self.calls[at]
    let name = frame.name.unwrap_or("anonymous")
    let chunk = frame.chunk.unwrap_or("[host]")
    out.write_string("\{chunk}:\{frame.line}: in function <\{name}>\n")
  }
  out.to_string()
}

///|
fn State::failure(self : State, message : String) -> LuaError {
  let top = self.calls.length() - 1
  let at = match self.calls.get(top) {
    Some({ chunk: None, .. }) => top - 1
    _ => top
  }
  LuaError(Value::str(self.location(at) + message), self.traceback())
}
