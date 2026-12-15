// Ported from Lua 5.4.7 (MIT): lua/src/ldo.c, lua/src/ldebug.c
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
  priv scratch : ScratchPool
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
priv enum CallSite {
  HostCall
  ExpressionCall((String, String)?)
  MethodCall(String)
  IteratorCall
}

///|
priv struct ScratchPool {
  free_values : FixedArray[Array[RuntimeValue]?]
  mut free_value_count : Int32
  slots_by_depth : Array[FixedArray[RuntimeValue]?]
  first_results : Array[@ref.Ref[RuntimeValue]]
}

///|
fn ScratchPool::new() -> ScratchPool {
  {
    free_values: FixedArray::make(32, None),
    free_value_count: 0,
    slots_by_depth: [],
    first_results: [],
  }
}

///|
fn State::take_slots(
  self : State,
  depth : Int32,
  count : Int32,
) -> FixedArray[RuntimeValue] {
  let slots = self.scratch.slots_by_depth
  while slots.length() <= depth {
    slots.push(None)
  }
  if slots[depth] is Some(buffer) && buffer.length() >= count {
    slots[depth] = None
    buffer
  } else {
    FixedArray::make(count, nil_operand)
  }
}

///|
fn State::recycle_slots(
  self : State,
  depth : Int32,
  slots : FixedArray[RuntimeValue],
  count : Int32,
) -> Unit {
  if count > 0 {
    slots.fill(nil_operand, end=count)
  }
  self.scratch.slots_by_depth[depth] = Some(slots)
}

///|
fn CallSite::display_name(self : CallSite) -> String? {
  match self {
    HostCall => None
    ExpressionCall(Some((_, name))) => Some(name)
    ExpressionCall(None) => None
    MethodCall(name) => Some(name)
    IteratorCall => Some("for iterator")
  }
}

///|
fn CallSite::call_error_info(self : CallSite) -> String {
  match self {
    HostCall | ExpressionCall(None) => ""
    ExpressionCall(Some((kind, name))) => " (\{kind} '\{name}')"
    MethodCall(name) => " (method '\{name}')"
    IteratorCall => " (for iterator)"
  }
}

///|
priv struct Invocation {
  target : Value
  arguments : Array[Value]
  runtime_arguments : Array[RuntimeValue]?
  inline_arguments : InlineArguments?
  site : CallSite
}

///|
#valtype
priv struct InlineArguments {
  first : RuntimeValue
  second : RuntimeValue
}

///|
// Calls without a boxed argument or result list never write into this array.
let empty_call_values : Array[Value] = []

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
    scratch: ScratchPool::new(),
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
  let environment : Cell = { value: RuntimeValue::from_value(env), }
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
    runtime_arguments: None,
    inline_arguments: None,
    site: HostCall,
  })
}

///|
/// Invoke a callback for its side effects. The host may reuse its argument
/// buffer after the call. Native functions receive an independently owned
/// array because they may keep it after returning.
pub fn State::call_discarding_results(
  self : State,
  function : Value,
  arguments : Array[Value],
) -> Unit raise LuaError {
  let arguments = if function is Function(Native(_)) {
    arguments.copy()
  } else {
    arguments
  }
  ignore(
    self.invoke(
      {
        target: function,
        arguments,
        runtime_arguments: None,
        inline_arguments: None,
        site: HostCall,
      },
      discard=true,
    ),
  )
}

///|
fn State::take_values(self : State) -> Array[RuntimeValue] {
  let pool = self.scratch
  if pool.free_value_count == 0 {
    return []
  }
  pool.free_value_count -= 1
  let at = pool.free_value_count
  let values = pool.free_values[at]
  pool.free_values[at] = None
  match values {
    Some(values) => values
    None => []
  }
}

///|
fn State::recycle_values(self : State, values : Array[RuntimeValue]) -> Unit {
  // Keep only small scratch buffers and release their references immediately.
  let pool = self.scratch
  if values.capacity() <= 64 &&
    pool.free_value_count < pool.free_values.length() {
    values.clear()
    values.release_unused(placeholder=nil_operand)
    pool.free_values[pool.free_value_count] = Some(values)
    pool.free_value_count += 1
  }
}

///|
fn State::pop_calls(self : State, depth : Int32) -> Unit {
  // A callback can retain any active frame after it leaves the stack.
  while self.calls.length() > depth {
    ignore(self.calls.pop())
  }
}

///|
fn State::invoke(
  self : State,
  request : Invocation,
  results? : Array[Value],
  runtime_results? : Array[RuntimeValue],
  first_result? : @ref.Ref[RuntimeValue],
  discard~ : Bool = false,
) -> Array[Value] raise LuaError {
  if self.calls.length() >= self.max_call_depth {
    if request.runtime_arguments is Some(values) {
      self.recycle_values(values)
    }
    raise self.failure("stack overflow")
  }
  let depth = self.calls.length()
  defer self.pop_calls(depth)
  self.dispatch(request, depth, results, runtime_results, first_result, discard) catch {
    LuaError(value, trace) => {
      let trace = if trace == "" { self.traceback() } else { trace }
      raise LuaError(value, trace)
    }
  }
}

///|
fn State::dispatch(
  self : State,
  request : Invocation,
  depth : Int32,
  results : Array[Value]?,
  runtime_results : Array[RuntimeValue]?,
  first_result : @ref.Ref[RuntimeValue]?,
  discard : Bool,
) -> Array[Value] raise LuaError {
  let mut invocation = request
  let mut lua_results = results
  while true {
    let current = invocation
    // A Lua callee can borrow this array for its varargs. Tail calls prepare
    // their own arguments before the current iteration recycles the buffer.
    defer (if current.runtime_arguments is Some(values) {
      self.recycle_values(values)
    })
    let mut target = invocation.target
    let mut args = invocation.arguments
    for _ in 0..<2000 {
      if target is Function(_) {
        break
      }
      let callable = self.metafield(target, b"__call")
      if callable is Nil {
        let info = invocation.site.call_error_info()
        raise self.failure(
          "attempt to call a \{target.type_name()} value\{info}",
        )
      }
      if current.runtime_arguments is Some(values) {
        values.insert(0, RuntimeValue::from_value(target))
      } else {
        args = [target, ..args]
      }
      target = callable
    }
    match target {
      Function(Native(native)) => {
        let args = match current.runtime_arguments {
          Some(values) => values.map(value => value.to_value())
          None => args
        }
        self.calls.push({
          chunk: None,
          name: Some(invocation.site.display_name().unwrap_or(native.name)),
          is_method: invocation.site is MethodCall(_),
          values: args,
          line: 0,
        })
        let returned = (native.f)(self, args)
        if first_result is Some(first) {
          first.val = RuntimeValue::from_value(argument(returned, 0))
        }
        if runtime_results is Some(results) {
          for value in returned {
            results.push(RuntimeValue::from_value(value))
          }
        }
        if results is Some(values) {
          values.append(returned)
          return values
        }
        return returned
      }
      Function(Lua(closure)) => {
        let context : CallFrame = {
          chunk: Some(closure.chunk),
          name: invocation.site.display_name(),
          is_method: invocation.site is MethodCall(_),
          values: [],
          line: closure.proto.start_line,
        }
        if self.calls.length() == depth {
          self.calls.push(context)
        } else {
          self.calls[depth] = context
        }
        if lua_results is None &&
          first_result is None &&
          !discard &&
          runtime_results is None {
          let values = []
          lua_results = Some(values)
        }
        match
          self.execute(
            closure,
            args,
            current.runtime_arguments,
            lua_results,
            runtime_results,
            current.inline_arguments,
            first_result,
          ) {
          Tail(next) => invocation = next
          _ => return lua_results.unwrap_or(empty_call_values)
        }
      }
      _ => raise self.failure("'__call' chain too long; possible loop")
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
