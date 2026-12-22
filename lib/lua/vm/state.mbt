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
  priv reusable_calls : Array[CallFrame?]
  priv call_exposed : Array[Bool]
  priv mut unexposed_call_count : Int32
  next_iterator : Value
  ipairs_iterator : Value
  priv scratch : ScratchPool
}

///|
pub struct CallFrame {
  mut chunk : String?
  mut name : String?
  mut is_method : Bool
  mut values : Array[Value]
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
  destinations_by_depth : Array[Array[Destination]?]
  first_results : Array[@ref.Ref[RuntimeValue]]
}

///|
fn ScratchPool::new() -> ScratchPool {
  {
    free_values: FixedArray::make(32, None),
    free_value_count: 0,
    slots_by_depth: [],
    destinations_by_depth: [],
    first_results: [],
  }
}

///|
fn State::take_destinations(self : State, depth : Int32) -> Array[Destination] {
  let buffers = self.scratch.destinations_by_depth
  while buffers.length() <= depth {
    buffers.push(None)
  }
  match buffers[depth] {
    Some(destinations) => {
      buffers[depth] = None
      destinations
    }
    None => []
  }
}

///|
fn State::recycle_destinations(
  self : State,
  depth : Int32,
  destinations : Array[Destination],
) -> Unit {
  destinations.clear()
  destinations.release_unused(placeholder=empty_destination)
  self.scratch.destinations_by_depth[depth] = Some(destinations)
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
priv struct DispatchOutcome {
  next_invocation : Invocation?
  returned : Array[Value]
  lua_results : Array[Value]?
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
    reusable_calls: [],
    call_exposed: [],
    unexposed_call_count: 0,
    next_iterator: Value::native_reusable("next", base_next),
    ipairs_iterator: Value::native_reusable("ipairs iterator", ipairs_next),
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
  while self.calls.length() > depth {
    let index = self.calls.length() - 1
    let frame = self.calls.pop().unwrap()
    let exposed = self.call_exposed.pop().unwrap()
    if !exposed {
      self.unexposed_call_count -= 1
      frame.chunk = None
      frame.name = None
      frame.is_method = false
      frame.values = empty_call_values
      frame.line = 0
      while self.reusable_calls.length() <= index {
        self.reusable_calls.push(None)
      }
      self.reusable_calls[index] = Some(frame)
    }
  }
}

///|
fn State::mark_calls_exposed(self : State) -> Unit {
  if self.unexposed_call_count > 0 {
    for index = 0; index < self.call_exposed.length(); index = index + 1 {
      self.call_exposed[index] = true
    }
    self.unexposed_call_count = 0
  }
}

///|
fn State::take_call_frame(
  self : State,
  depth : Int32,
  chunk : String?,
  name : String?,
  is_method : Bool,
  values : Array[Value],
  line : Int32,
) -> CallFrame {
  while self.reusable_calls.length() <= depth {
    self.reusable_calls.push(None)
  }
  let frame = match self.reusable_calls[depth] {
    Some(frame) => {
      self.reusable_calls[depth] = None
      frame
    }
    None =>
      {
        chunk: None,
        name: None,
        is_method: false,
        values: empty_call_values,
        line: 0,
      }
  }
  frame.chunk = chunk
  frame.name = name
  frame.is_method = is_method
  frame.values = values
  frame.line = line
  frame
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
  let returned = self.dispatch(
    request, depth, results, runtime_results, first_result, discard,
  ) catch {
    error => raise self.unwind_call(depth, error)
  }
  self.pop_calls(depth)
  returned
}

///|
fn State::unwind_call(
  self : State,
  depth : Int32,
  error : LuaError,
) -> LuaError {
  let LuaError(value, trace) = error
  let trace = if trace == "" { self.traceback() } else { trace }
  self.pop_calls(depth)
  LuaError(value, trace)
}

///|
fn State::push_host_frame(
  self : State,
  name : String?,
  is_method : Bool,
  args : Array[Value],
) -> Unit {
  self.mark_calls_exposed()
  // The host may keep this frame. Leave the reusable frame at this depth
  // for a later unobserved call.
  self.calls.push({ chunk: None, name, is_method, values: args, line: 0, })
  self.call_exposed.push(true)
}

///|
fn State::call_native(
  self : State,
  invocation : Invocation,
  native : NativeFunctionRecord,
  args : Array[Value],
  depth : Int32,
) -> Array[Value] raise LuaError {
  let args = match invocation.runtime_arguments {
    Some(values) => values.map(value => value.to_value())
    None =>
      match invocation.inline_arguments {
        Some(inline) => [inline.first.to_value(), inline.second.to_value()]
        None => args
      }
  }
  let name = Some(invocation.site.display_name().unwrap_or(native.name))
  let is_method = invocation.site is MethodCall(_)
  if native.preserves_call_frames {
    self.push_host_frame(name, is_method, args)
  } else {
    self.calls.push(self.take_call_frame(depth, None, name, is_method, args, 0))
    self.unexposed_call_count += 1
    self.call_exposed.push(false)
  }
  (native.f)(self, args)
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
    let outcome = self.dispatch_once(
      current, depth, lua_results, results, runtime_results, first_result, discard,
    ) catch {
      error => {
        if current.runtime_arguments is Some(values) {
          self.recycle_values(values)
        }
        raise error
      }
    }
    if current.runtime_arguments is Some(values) {
      self.recycle_values(values)
    }
    match outcome.next_invocation {
      Some(next) => {
        invocation = next
        lua_results = outcome.lua_results
      }
      None => return outcome.returned
    }
  }
  []
}

///|
fn State::dispatch_once(
  self : State,
  invocation : Invocation,
  depth : Int32,
  lua_results : Array[Value]?,
  results : Array[Value]?,
  runtime_results : Array[RuntimeValue]?,
  first_result : @ref.Ref[RuntimeValue]?,
  discard : Bool,
) -> DispatchOutcome raise LuaError {
  let mut target = invocation.target
  let mut args = invocation.arguments
  for _ in 0..<2000 {
    if target is Function(_) {
      break
    }
    let callable = self.metafield(target, b"__call")
    if callable is Nil {
      let info = invocation.site.call_error_info()
      raise self.failure("attempt to call a \{target.type_name()} value\{info}")
    }
    if invocation.runtime_arguments is Some(values) {
      values.insert(0, RuntimeValue::from_value(target))
    } else {
      args = [target, ..args]
    }
    target = callable
  }
  match target {
    Function(Native(native)) => {
      let returned = self.call_native(invocation, native, args, depth)
      if first_result is Some(first) {
        first.val = RuntimeValue::from_value(argument(returned, 0))
      }
      if runtime_results is Some(values) {
        for index = 0; index < returned.length(); index = index + 1 {
          values.push(RuntimeValue::from_value(returned[index]))
        }
      }
      let returned = match results {
        Some(values) => {
          values.append(returned)
          values
        }
        None => returned
      }
      { next_invocation: None, returned, lua_results, }
    }
    Function(Lua(closure)) => {
      let context = if self.calls.length() > depth && !self.call_exposed[depth] {
        self.calls[depth]
      } else {
        self.take_call_frame(
          depth,
          Some(closure.chunk),
          invocation.site.display_name(),
          invocation.site is MethodCall(_),
          empty_call_values,
          closure.proto.start_line,
        )
      }
      context.chunk = Some(closure.chunk)
      context.name = invocation.site.display_name()
      context.is_method = invocation.site is MethodCall(_)
      context.values = empty_call_values
      context.line = closure.proto.start_line
      if self.calls.length() == depth {
        self.calls.push(context)
        self.call_exposed.push(false)
        self.unexposed_call_count += 1
      } else {
        if self.call_exposed[depth] {
          self.unexposed_call_count += 1
        }
        self.calls[depth] = context
        self.call_exposed[depth] = false
      }
      let lua_results = if lua_results is None &&
        first_result is None &&
        !discard &&
        runtime_results is None {
        Some([])
      } else {
        lua_results
      }
      match
        self.execute(
          closure,
          args,
          invocation.runtime_arguments,
          lua_results,
          runtime_results,
          invocation.inline_arguments,
          first_result,
        ) {
        Tail(next) =>
          {
            next_invocation: Some(next),
            returned: empty_call_values,
            lua_results,
          }
        _ =>
          {
            next_invocation: None,
            returned: lua_results.unwrap_or(empty_call_values),
            lua_results,
          }
      }
    }
    _ => raise self.failure("'__call' chain too long; possible loop")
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
fn State::traceback(self : State, host? : String) -> String {
  let out = StringBuilder()
  if host is Some(name) {
    out.write_string("[host]:0: in function <\{name}>\n")
  }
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
