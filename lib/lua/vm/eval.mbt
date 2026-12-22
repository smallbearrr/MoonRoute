// Ported from Lua 5.4.7 (MIT): lua/doc/manual.html, lua/src/lvm.c, lua/src/ldebug.c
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
priv enum Flow {
  Continue
  Returned
  Tail(Invocation)
  Broken
  Jump(Int32)
}

///|
priv struct Frame {
  closure : LuaClosure
  call : CallFrame
  slots : FixedArray[RuntimeValue]
  mut captured : FixedArray[Cell?]?
  mut numeric_slot : Int32
  mut numeric_bits : Int64
  mut numeric_is_float : Bool
  varargs : ArrayView[RuntimeValue]
  results : Array[Value]?
  runtime_results : Array[RuntimeValue]?
  first_result : @ref.Ref[RuntimeValue]?
}

///|
#valtype
priv enum Destination {
  Variable(@syntax.VariableRef)
  Field(Value, Value, @syntax.Expr?)
  FieldBytes(Value, Bytes, @syntax.Expr?)
}

///|
let empty_destination : Destination = Variable(@syntax.VariableRef::Local(0))

///|
fn Frame::bind_slot(self : Frame, slot : Int32, value : RuntimeValue) -> Unit {
  if self.numeric_slot == slot {
    self.numeric_slot = -1
  }
  if self.closure.proto.locals[slot].captured {
    self.capture_slot(slot, { value, })
  } else {
    self.slots[slot] = value
  }
}

///|
fn Frame::capture_slot(self : Frame, slot : Int32, cell : Cell) -> Unit {
  let cells = match self.captured {
    Some(cells) => cells
    None => {
      let cells = FixedArray::make(self.slots.length(), None)
      self.captured = Some(cells)
      cells
    }
  }
  cells[slot] = Some(cell)
}

///|
fn Frame::read_operand(self : Frame, slot : Int32) -> RuntimeValue {
  if self.captured is Some(cells) && cells[slot] is Some(cell) {
    cell.value
  } else if self.numeric_slot == slot {
    if self.numeric_is_float {
      RuntimeValue::float(self.numeric_bits.reinterpret_as_double())
    } else {
      RuntimeValue::integer(self.numeric_bits)
    }
  } else {
    self.slots[slot]
  }
}

///|
fn Frame::read(self : Frame, slot : Int32) -> Value {
  self.read_operand(slot).to_value()
}

///|
fn Frame::read_pending_integer(
  self : Frame,
  expression : @syntax.Expr,
) -> Int64? {
  if self.numeric_slot >= 0 &&
    !self.numeric_is_float &&
    expression is @syntax.Expr::Var(@syntax.VariableRef::Local(slot), _) &&
    self.numeric_slot == slot {
    Some(self.numeric_bits)
  } else {
    None
  }
}

///|
fn Frame::write(self : Frame, slot : Int32, value : RuntimeValue) -> Unit {
  if self.numeric_slot == slot {
    self.numeric_slot = -1
  }
  if self.captured is Some(cells) && cells[slot] is Some(cell) {
    cell.value = value
  } else {
    self.slots[slot] = value
  }
}

///|
// Keep the active numeric loop's counter in the frame until it escapes into
// an ordinary value. Captured counters still get a fresh cell per iteration.
fn Frame::bind_numeric_counter(
  self : Frame,
  slot : Int32,
  bits : Int64,
  is_float : Bool,
) -> Unit {
  if self.closure.proto.locals[slot].captured {
    self.bind_slot(
      slot,
      if is_float {
        RuntimeValue::float(bits.reinterpret_as_double())
      } else {
        RuntimeValue::integer(bits)
      },
    )
  } else {
    if self.numeric_slot >= 0 && self.numeric_slot != slot {
      self.slots[self.numeric_slot] = self.read_operand(self.numeric_slot)
    }
    self.slots[slot] = nil_operand
    self.numeric_slot = slot
    self.numeric_bits = bits
    self.numeric_is_float = is_float
  }
}

///|
fn Frame::make_closure(self : Frame, proto : @syntax.FuncProto) -> Value {
  let upvalues = proto.upvalues.map(fn(info) {
    match info.source {
      @syntax.UpvalueSource::Environment => self.closure.environment
      @syntax.UpvalueSource::ParentUpvalue(index) =>
        self.closure.upvalues[index]
      @syntax.UpvalueSource::LocalSlot(slot) =>
        if self.captured is Some(cells) && cells[slot] is Some(cell) {
          cell
        } else {
          let cell : Cell = { value: self.read_operand(slot), }
          self.capture_slot(slot, cell)
          self.slots[slot] = nil_operand
          cell
        }
    }
  })
  Value::lua(proto, self.closure.chunk, self.closure.environment, upvalues)
}

///|
fn argument(values : Array[Value], at : Int32) -> Value {
  values.get(at).unwrap_or(Nil)
}

///|
fn runtime_argument(values : Array[RuntimeValue], at : Int32) -> RuntimeValue {
  if at < values.length() {
    values[at]
  } else {
    nil_operand
  }
}

///|
fn State::execute(
  self : State,
  closure : LuaClosure,
  args : Array[Value],
  runtime_args : Array[RuntimeValue]?,
  results : Array[Value]?,
  runtime_results : Array[RuntimeValue]?,
  inline_arguments : InlineArguments?,
  first_result : @ref.Ref[RuntimeValue]?,
) -> Flow raise LuaError {
  let proto = closure.proto
  let converted_varargs = if proto.is_vararg &&
    runtime_args is None &&
    args.length() > proto.parameter_count {
    let values = self.take_values()
    for at = proto.parameter_count; at < args.length(); at = at + 1 {
      values.push(RuntimeValue::from_value(args[at]))
    }
    Some(values)
  } else {
    None
  }
  let varargs = if proto.is_vararg && runtime_args is Some(values) {
    values[proto.parameter_count.min(values.length()):]
  } else if converted_varargs is Some(values) {
    values[:]
  } else {
    []
  }
  let depth = self.calls.length() - 1
  let count = proto.locals.length()
  let slots = self.take_slots(depth, count)
  let frame : Frame = {
    closure,
    call: self.calls[depth],
    slots,
    captured: None,
    numeric_slot: -1,
    numeric_bits: 0L,
    numeric_is_float: false,
    varargs,
    results,
    runtime_results,
    first_result,
  }
  if inline_arguments is Some(arguments) {
    let count = proto.parameter_count
    if count > 0 {
      frame.bind_slot(0, arguments.first)
    }
    if count > 1 {
      frame.bind_slot(1, arguments.second)
    }
    for at in 2..<count {
      frame.bind_slot(at, nil_operand)
    }
  } else if runtime_args is Some(values) {
    for at in 0..<proto.parameter_count {
      frame.bind_slot(at, runtime_argument(values, at))
    }
  } else {
    for at in 0..<proto.parameter_count {
      frame.bind_slot(at, RuntimeValue::from_value(argument(args, at)))
    }
  }
  let flow = self.execute_block(frame, proto.body) catch {
    error => {
      self.recycle_slots(depth, slots, count)
      if converted_varargs is Some(values) {
        self.recycle_values(values)
      }
      raise error
    }
  }
  self.recycle_slots(depth, slots, count)
  if converted_varargs is Some(values) {
    self.recycle_values(values)
  }
  flow
}

///|
fn State::execute_block(
  self : State,
  frame : Frame,
  body : Array[@syntax.Stmt],
) -> Flow raise LuaError {
  let mut position = 0
  while position < body.length() {
    let statement = body[position]
    frame.call.line = statement_line(statement)
    match self.execute_stmt(frame, statement) {
      Continue => position += 1
      Jump(target) => {
        let mut resolved = false
        let mut at = 0
        while at < body.length() {
          let candidate = body[at]
          if candidate is @syntax.Stmt::Label(_, _, _, _, _, id) && id == target {
            position = at + 1
            resolved = true
            break
          }
          at += 1
        }
        if !resolved {
          return Jump(target)
        }
      }
      flow => return flow
    }
  }
  Continue
}

///|
fn State::destination(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Destination raise LuaError {
  match expression {
    @syntax.Expr::Var(@syntax.VariableRef::Global(_, key), _) =>
      Field(frame.closure.environment.value.to_value(), Value::bytes(key), None)
    @syntax.Expr::Var(variable, _) => Variable(variable)
    @syntax.Expr::Index(object, @syntax.Expr::String(key, _), _) =>
      FieldBytes(self.eval_one(frame, object), key, Some(object))
    @syntax.Expr::Index(object, key, _) =>
      Field(
        self.eval_one(frame, object),
        self.eval_one(frame, key),
        Some(object),
      )
    _ => raise self.failure("invalid assignment target")
  }
}

///|
fn State::assign(
  self : State,
  frame : Frame,
  target : Destination,
  value : RuntimeValue,
) -> Unit raise LuaError {
  match target {
    Variable(@syntax.VariableRef::Local(slot)) => frame.write(slot, value)
    Variable(@syntax.VariableRef::Upvalue(slot)) =>
      frame.closure.upvalues[slot].value = value
    Variable(@syntax.VariableRef::Global(_, key)) =>
      self.set_index_bytes_operand(
        frame.closure.environment.value.to_value(),
        key,
        value,
      )
    Field(object, key, expression) =>
      self.set_index_operand(
        object,
        key,
        value,
        origin=frame.closure,
        expression?,
      )
    FieldBytes(object, key, expression) =>
      self.set_index_bytes_operand(
        object,
        key,
        value,
        origin=frame.closure,
        expression?,
      )
  }
}

///|
fn State::execute_stmt(
  self : State,
  frame : Frame,
  stmt : @syntax.Stmt,
) -> Flow raise LuaError {
  match stmt {
    @syntax.Stmt::Empty(_) | @syntax.Stmt::Label(_, _, _, _, _, _) => Continue
    @syntax.Stmt::LocalDecl(locals, expressions, line) => {
      if locals.length() == 1 && expressions.length() <= 1 {
        let value = if expressions.length() == 1 {
          self.eval_operand(frame, expressions[0])
        } else {
          nil_operand
        }
        frame.call.line = line
        frame.bind_local(self, locals[0], value)
        return Continue
      }
      let values = self.take_values()
      try {
        self.eval_runtime_list(frame, expressions, values)
        frame.call.line = line
        let mut at = 0
        while at < locals.length() {
          let binding = locals[at]
          frame.bind_local(self, binding, runtime_argument(values, at))
          at += 1
        }
      } catch {
        error => {
          self.recycle_values(values)
          raise error
        }
      }
      self.recycle_values(values)
      Continue
    }
    @syntax.Stmt::LocalFunction(slot, _, proto, _) => {
      frame.bind_slot(slot, nil_operand)
      frame.write(slot, RuntimeValue::from_value(frame.make_closure(proto)))
      Continue
    }
    @syntax.Stmt::Assign(variables, expressions, line) => {
      if variables.length() == 1 && expressions.length() == 1 {
        let target = self.destination(frame, variables[0])
        let value = self.eval_operand(frame, expressions[0])
        frame.call.line = line
        self.assign(frame, target, value)
        return Continue
      }
      let depth = self.calls.length() - 1
      let targets = self.take_destinations(depth)
      defer self.recycle_destinations(depth, targets)
      let mut at = 0
      while at < variables.length() {
        let expression = variables[at]
        targets.push(self.destination(frame, expression))
        at += 1
      }
      let values = self.take_values()
      try {
        self.eval_runtime_list(frame, expressions, values)
        frame.call.line = line
        for at = targets.length() - 1; at >= 0; at = at - 1 {
          self.assign(frame, targets[at], runtime_argument(values, at))
        }
      } catch {
        error => {
          self.recycle_values(values)
          raise error
        }
      }
      self.recycle_values(values)
      Continue
    }
    @syntax.Stmt::FunctionStmt(expression, proto, line) => {
      let target = self.destination(frame, expression)
      frame.call.line = line
      self.assign(
        frame,
        target,
        RuntimeValue::from_value(frame.make_closure(proto)),
      )
      Continue
    }
    @syntax.Stmt::CallStmt(expression, _) => {
      self.eval_call_discard(frame, expression)
      Continue
    }
    @syntax.Stmt::Return(expressions, _) =>
      if expressions.length() == 1 &&
        expressions[0]
        is (@syntax.Expr::Call(_, _, _, _)
        | @syntax.Expr::MethodCall(_, _, _, _, _)) {
        Tail(self.prepare_call(frame, expressions[0]))
      } else {
        if frame.results is Some(results) {
          self.eval_list_into(frame, expressions, results)
        } else if frame.runtime_results is Some(results) {
          self.eval_runtime_list(frame, expressions, results)
        } else {
          self.eval_return_effects(frame, expressions)
        }
        Returned
      }
    @syntax.Stmt::If(branches, otherwise, _) => {
      let mut at = 0
      while at < branches.length() {
        let (condition, block) = branches[at]
        if truthy(self.eval_one(frame, condition)) {
          return self.execute_block(frame, block)
        }
        at += 1
      }
      self.execute_block(frame, otherwise)
    }
    @syntax.Stmt::Do(body, _) => self.execute_block(frame, body)
    @syntax.Stmt::Goto(_, _, target, _, _, _) => Jump(target)
    @syntax.Stmt::Break(_, _) => Broken
    @syntax.Stmt::While(condition, body, _, _) => {
      while truthy(self.eval_one(frame, condition)) {
        match self.execute_block(frame, body) {
          Broken => break
          Continue => ()
          flow => return flow
        }
      }
      Continue
    }
    @syntax.Stmt::Repeat(body, condition, _, _) => {
      while true {
        match self.execute_block(frame, body) {
          Broken => break
          Continue => ()
          flow => return flow
        }
        if truthy(self.eval_one(frame, condition)) {
          break
        }
      }
      Continue
    }
    @syntax.Stmt::NumericFor(slot, _, initial, limit, step, body, line, _) => {
      let initial = self.eval_one(frame, initial)
      let limit = self.eval_one(frame, limit)
      let step = match step {
        Some(expression) => self.eval_one(frame, expression)
        None => Integer(1L)
      }
      frame.call.line = line
      self.numeric_for(frame, slot, initial, limit, step, body)
    }
    @syntax.Stmt::GenericFor(variables, expressions, body, line, _) => {
      let values = self.take_values()
      let results = self.take_values()
      let mut exit_flow = Continue
      try {
        self.eval_runtime_list(frame, expressions, values)
        let iterator = runtime_argument(values, 0).to_value()
        let context = runtime_argument(values, 1)
        let mut key = runtime_argument(values, 2)
        if truthy(runtime_argument(values, 3).to_value()) {
          raise self.failure("to-be-closed variables are not supported")
        }
        let sequential = physical_equal(iterator, self.ipairs_iterator)
        while true {
          frame.call.line = line
          // Only the built-in iterator on a plain table can advance without
          // calling Lua. The body can change both the table and the depth limit.
          if sequential &&
            context.fallback is Table(table) &&
            table.metatable is None &&
            key.kind is IntOperand &&
            self.calls.length() < self.max_call_depth {
            key = RuntimeValue::integer(key.bits + 1L)
            let value = table.get_operand(Integer(key.bits))
            if value.is_nil() {
              break
            }
            results.push(key)
            results.push(value)
          } else {
            self.advance_iterator(iterator, context, key, results)
            key = runtime_argument(results, 0)
            if key.is_nil() {
              break
            }
          }
          let mut at = 0
          while at < variables.length() {
            let (_, slot) = variables[at]
            frame.bind_slot(slot, runtime_argument(results, at))
            at += 1
          }
          results.clear()
          match self.execute_block(frame, body) {
            Broken => break
            Continue => ()
            flow => {
              exit_flow = flow
              break
            }
          }
        }
      } catch {
        error => {
          self.recycle_values(values)
          self.recycle_values(results)
          raise error
        }
      }
      self.recycle_values(values)
      self.recycle_values(results)
      exit_flow
    }
  }
}

///|
fn State::advance_iterator(
  self : State,
  iterator : Value,
  context : RuntimeValue,
  key : RuntimeValue,
  results : Array[RuntimeValue],
) -> Unit raise LuaError {
  let mut args = empty_call_values
  let mut runtime_arguments = None
  if iterator is Function(Native(_)) {
    args = [context.to_value(), key.to_value()]
  } else {
    let values = self.take_values()
    values.push(context)
    values.push(key)
    runtime_arguments = Some(values)
  }
  ignore(
    self.invoke(
      {
        target: iterator,
        arguments: args,
        runtime_arguments,
        inline_arguments: None,
        site: IteratorCall,
      },
      runtime_results=results,
    ),
  )
}

///|
fn Frame::bind_local(
  self : Frame,
  state : State,
  binding : @syntax.LocalInfo,
  value : RuntimeValue,
) -> Unit raise LuaError {
  if binding.attribute is @syntax.LocalAttribute::Close {
    raise state.failure("to-be-closed variables are not supported")
  }
  self.bind_slot(binding.slot, value)
}

///|
fn State::for_number(
  self : State,
  value : Value,
  role : String,
) -> Value raise LuaError {
  let number = self.tonumber(value)
  if number is Nil {
    let label = if role == "initial" { "initial value" } else { role }
    raise self.failure(
      "bad 'for' \{label} (number expected, got \{value.type_name()})",
    )
  }
  number
}

///|
fn State::numeric_for(
  self : State,
  frame : Frame,
  slot : Int32,
  initial : Value,
  limit : Value,
  step : Value,
  body : Array[@syntax.Stmt],
) -> Flow raise LuaError {
  let flow = self.numeric_for_body(frame, slot, initial, limit, step, body) catch {
    error => {
      if frame.numeric_slot == slot {
        frame.numeric_slot = -1
      }
      raise error
    }
  }
  if frame.numeric_slot == slot {
    frame.numeric_slot = -1
  }
  flow
}

///|
fn State::numeric_for_body(
  self : State,
  frame : Frame,
  slot : Int32,
  initial : Value,
  limit : Value,
  step : Value,
  body : Array[@syntax.Stmt],
) -> Flow raise LuaError {
  if (initial, step) is (Integer(start), Integer(delta)) {
    if delta == 0L {
      raise self.failure("'for' step is zero")
    }
    let mut end : Int64 = 0L
    match self.for_number(limit, "limit") {
      Integer(value) => end = value
      Float(value) => {
        let rounded = if delta > 0L { value.floor() } else { value.ceil() }
        if exact_integer(rounded) is Some(integer) {
          end = integer
        } else if rounded > 0.0 && delta > 0L {
          end = 9223372036854775807L
        } else if rounded < 0.0 && delta < 0L {
          end = -9223372036854775807L - 1L
        } else {
          return Continue
        }
      }
      _ => return Continue
    }
    if (delta > 0L && start > end) || (delta < 0L && start < end) {
      return Continue
    }
    let first = start.reinterpret_as_uint64()
    let last = end.reinterpret_as_uint64()
    let stride = delta.reinterpret_as_uint64()
    let mut remaining = if delta > 0L {
      (last - first) / stride
    } else {
      (first - last) / (0UL - stride)
    }
    let mut current = start
    while true {
      frame.bind_numeric_counter(slot, current, false)
      match self.execute_block(frame, body) {
        Broken => break
        Continue => ()
        flow => return flow
      }
      if remaining == 0UL {
        break
      }
      remaining -= 1UL
      current += delta
    }
  } else {
    let mut current = numeric_value(self.for_number(initial, "initial")).unwrap_or(
      0.0,
    )
    let end = numeric_value(self.for_number(limit, "limit")).unwrap_or(0.0)
    let stride = numeric_value(self.for_number(step, "step")).unwrap_or(0.0)
    if stride == 0.0 {
      raise self.failure("'for' step is zero")
    }
    while (if stride > 0.0 { current <= end } else { end <= current }) {
      frame.bind_numeric_counter(slot, current.reinterpret_as_int64(), true)
      match self.execute_block(frame, body) {
        Broken => break
        Continue => ()
        flow => return flow
      }
      current += stride
    }
  }
  Continue
}

///|
fn State::eval_list_into(
  self : State,
  frame : Frame,
  expressions : Array[@syntax.Expr],
  values : Array[Value],
) -> Unit raise LuaError {
  let mut at = 0
  while at < expressions.length() {
    let expression = expressions[at]
    if at == expressions.length() - 1 {
      self.eval_many_into(frame, expression, values)
    } else {
      values.push(self.eval_one(frame, expression))
    }
    at += 1
  }
}

///|
fn State::eval_many_into(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
  values : Array[Value],
) -> Unit raise LuaError {
  match expression {
    @syntax.Expr::Vararg(_) => {
      let mut at = 0
      while at < frame.varargs.length() {
        values.push(frame.varargs[at].to_value())
        at += 1
      }
    }
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) =>
      ignore(self.invoke(self.prepare_call(frame, expression), results=values))
    _ => values.push(self.eval_one(frame, expression))
  }
}

///|
fn State::eval_runtime_list(
  self : State,
  frame : Frame,
  expressions : Array[@syntax.Expr],
  values : Array[RuntimeValue],
) -> Unit raise LuaError {
  let mut at = 0
  while at < expressions.length() {
    let expression = expressions[at]
    if at == expressions.length() - 1 {
      self.eval_runtime_many(frame, expression, values)
    } else {
      values.push(self.eval_operand(frame, expression))
    }
    at += 1
  }
}

///|
fn State::eval_runtime_many(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
  values : Array[RuntimeValue],
) -> Unit raise LuaError {
  match expression {
    @syntax.Expr::Vararg(_) => {
      let mut at = 0
      while at < frame.varargs.length() {
        values.push(frame.varargs[at])
        at += 1
      }
    }
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) =>
      ignore(
        self.invoke(
          self.prepare_call(frame, expression),
          runtime_results=values,
        ),
      )
    _ => values.push(self.eval_operand(frame, expression))
  }
}

///|
fn State::eval_call_discard(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Unit raise LuaError {
  ignore(self.invoke(self.prepare_call(frame, expression), discard=true))
}

///|
fn State::eval_return_effects(
  self : State,
  frame : Frame,
  expressions : Array[@syntax.Expr],
) -> Unit raise LuaError {
  let mut at = 0
  while at < expressions.length() {
    let expression = expressions[at]
    if at == 0 && frame.first_result is Some(result) {
      result.val = self.eval_operand(frame, expression)
    } else {
      match expression {
        @syntax.Expr::Call(_, _, _, _)
        | @syntax.Expr::MethodCall(_, _, _, _, _) =>
          self.eval_call_discard(frame, expression)
        _ => ignore(self.eval_operand(frame, expression))
      }
    }
    at += 1
  }
}

///|
fn State::eval_call_operand(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> RuntimeValue raise LuaError {
  if expression
    is @syntax.Expr::MethodCall(object, name, key, expressions, line) {
    let receiver = self.eval_method_receiver(frame, object, line)
    if receiver is Userdata(data) && data.active_binding() is Some(binding) {
      let depth = self.calls.length()
      if depth >= self.max_call_depth {
        raise self.failure("stack overflow")
      }
      let arg_key = Value::bytes(key)
      let read = binding.lookup(arg_key)
      if read
        is Immediate(
          Function(Native({ bound_single: Some(single), .. })) as target,
        ) &&
        data.binding(single.owner) is Some(_) &&
        expressions.length() <= 2 &&
        (
          expressions.length() == 0 ||
          !expands_in_list(expressions[expressions.length() - 1])
        ) {
        return self.eval_bound_single(
          frame, receiver, data, target, single, expressions, name, line,
        )
      }
      let target = self
        .finish_bound_read(read, data.type_name, receiver, arg_key, depth)
        .to_value()
      return self.invoke_first(
        self.prepare_method_arguments(
          frame, receiver, target, expressions, line, name,
        ),
      )
    }
    let target = self.resolve_method(frame, object, receiver, key)
    return self.invoke_first(
      self.prepare_method_arguments(
        frame, receiver, target, expressions, line, name,
      ),
    )
  }
  let request = self.prepare_call(frame, expression)
  self.invoke_first(request)
}

///|
fn State::eval_bound_single(
  self : State,
  frame : Frame,
  receiver : Value,
  data : Userdata,
  target : Value,
  single : BoundSingle,
  expressions : Array[@syntax.Expr],
  name : String,
  line : Int32,
) -> RuntimeValue raise LuaError {
  let count = expressions.length()
  let first = if count > 0 { self.eval_one(frame, expressions[0]) } else { Nil }
  let second = if count == 2 {
    self.eval_one(frame, expressions[1])
  } else {
    Nil
  }
  frame.call.line = line
  if self.calls.length() >= self.max_call_depth {
    raise self.failure("stack overflow")
  }
  // Arguments may materialize or replace the metatable after lookup.
  if data.binding(single.owner) is Some(binding) {
    let result = (single.call)(binding, first, second) catch {
      LuaError(value, trace) =>
        raise LuaError(
          value,
          if trace == "" {
            self.traceback(host=name)
          } else {
            trace
          },
        )
    }
    if result is Some(value) {
      return RuntimeValue::from_value(value)
    }
  }
  let arguments = if count == 0 {
    [receiver]
  } else if count == 1 {
    [receiver, first]
  } else {
    [receiver, first, second]
  }
  self.invoke_first({
    target,
    arguments,
    runtime_arguments: None,
    inline_arguments: None,
    site: MethodCall(name),
  })
}

///|
fn State::invoke_first(
  self : State,
  request : Invocation,
) -> RuntimeValue raise LuaError {
  let depth = self.calls.length()
  // A native function returns its own list and cannot produce a tail call.
  // Consume its first value directly, keeping the ordinary frame and unwind.
  if request.target is Function(Native(native)) &&
    request.runtime_arguments is None {
    if depth >= self.max_call_depth {
      raise self.failure("stack overflow")
    }
    let values = self.call_native(request, native, request.arguments, depth) catch {
      error => raise self.unwind_call(depth, error)
    }
    self.pop_calls(depth)
    return RuntimeValue::from_value(argument(values, 0))
  }
  let results = self.scratch.first_results
  while results.length() <= depth {
    results.push({ val: nil_operand, })
  }
  let first = results[depth]
  ignore(self.invoke(request, first_result=first)) catch {
    error => {
      first.val = nil_operand
      raise error
    }
  }
  let value = first.val
  first.val = nil_operand
  value
}

///|
fn State::prepare_call(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Invocation raise LuaError {
  match expression {
    @syntax.Expr::Call(callee, expressions, line, name) => {
      let target = self.eval_one(frame, callee)
      self.prepare_arguments(
        frame,
        target,
        expressions,
        line,
        ExpressionCall(name),
        None,
      )
    }
    @syntax.Expr::MethodCall(object, name, key, expressions, line) => {
      let receiver = self.eval_method_receiver(frame, object, line)
      let target = self.resolve_method(frame, object, receiver, key)
      self.prepare_method_arguments(
        frame, receiver, target, expressions, line, name,
      )
    }
    _ => raise self.failure("invalid call expression")
  }
}

///|
fn State::eval_method_receiver(
  self : State,
  frame : Frame,
  object : @syntax.Expr,
  line : Int32,
) -> Value raise LuaError {
  let receiver = match object {
    @syntax.Expr::Var(Local(slot), _) => frame.read(slot)
    _ => self.eval_one(frame, object)
  }
  frame.call.line = line
  receiver
}

///|
fn State::resolve_method(
  self : State,
  frame : Frame,
  object : @syntax.Expr,
  receiver : Value,
  key : Bytes,
) -> Value raise LuaError {
  if receiver is String(_) && self.string_metatable is None {
    Nil
  } else {
    self
    .index_bytes_operand(receiver, key, origin=frame.closure, expression=object)
    .to_value()
  }
}

///|
fn State::prepare_method_arguments(
  self : State,
  frame : Frame,
  receiver : Value,
  target : Value,
  expressions : Array[@syntax.Expr],
  line : Int32,
  name : String,
) -> Invocation raise LuaError {
  if target is Function(Native(_)) &&
    expressions.length() == 1 &&
    expressions[0] is @syntax.Expr::String(bytes, _) {
    frame.call.line = line
    return {
      target,
      arguments: [receiver, String(bytes)],
      runtime_arguments: None,
      inline_arguments: None,
      site: MethodCall(name),
    }
  }
  self.prepare_arguments(
    frame,
    target,
    expressions,
    line,
    MethodCall(name),
    Some(receiver),
  )
}

///|
fn State::prepare_arguments(
  self : State,
  frame : Frame,
  target : Value,
  expressions : Array[@syntax.Expr],
  line : Int32,
  site : CallSite,
  receiver : Value?,
) -> Invocation raise LuaError {
  let count = expressions.length()
  if target is Function(Lua(closure)) &&
    !closure.proto.is_vararg &&
    count + (if receiver is Some(_) { 1 } else { 0 }) <= 2 &&
    (count == 0 || !expands_in_list(expressions[count - 1])) {
    let first = if receiver is Some(receiver) {
      RuntimeValue::from_value(receiver)
    } else if count > 0 {
      self.eval_operand(frame, expressions[0])
    } else {
      nil_operand
    }
    let second = if count == 2 || (count == 1 && receiver is Some(_)) {
      self.eval_operand(frame, expressions[count - 1])
    } else {
      nil_operand
    }
    frame.call.line = line
    return {
      target,
      arguments: empty_call_values,
      runtime_arguments: None,
      inline_arguments: Some({ first, second, }),
      site,
    }
  }
  if target is Function(Native(_)) {
    let arguments = []
    if receiver is Some(value) {
      arguments.push(value)
    }
    self.eval_list_into(frame, expressions, arguments)
    frame.call.line = line
    {
      target,
      arguments,
      runtime_arguments: None,
      inline_arguments: None,
      site,
    }
  } else {
    let arguments = self.take_values()
    if receiver is Some(value) {
      arguments.push(RuntimeValue::from_value(value))
    }
    self.eval_runtime_list(frame, expressions, arguments) catch {
      error => {
        self.recycle_values(arguments)
        raise error
      }
    }
    frame.call.line = line
    {
      target,
      arguments: empty_call_values,
      runtime_arguments: Some(arguments),
      inline_arguments: None,
      site,
    }
  }
}

///|
fn expands_in_list(expression : @syntax.Expr) -> Bool {
  expression
  is (@syntax.Expr::Vararg(_)
  | @syntax.Expr::Call(_, _, _, _)
  | @syntax.Expr::MethodCall(_, _, _, _, _))
}

///|
fn variable_info(origin : LuaClosure?, expression : @syntax.Expr?) -> String {
  match (origin, expression) {
    (Some(closure), Some(expression)) =>
      match
        expression.variable_name(closure.proto.locals, closure.proto.upvalues) {
        Some((kind, name)) => " (\{kind} '\{name}')"
        None => ""
      }
    (Some(_), None) => " (upvalue '_ENV')"
    _ => ""
  }
}

///|
// Fuse a named field with its receiver load. Only the syntax is fixed:
// each use reads the current slot, environment and metatable.
fn State::eval_field(
  self : State,
  frame : Frame,
  object : @syntax.Expr,
  key : Bytes,
  line : Int32,
) -> RuntimeValue raise LuaError {
  let target = match object {
    @syntax.Expr::Var(Local(slot), _) => frame.read(slot)
    @syntax.Expr::Var(Upvalue(slot), _) =>
      frame.closure.upvalues[slot].value.to_value()
    _ => self.eval_one(frame, object)
  }
  frame.call.line = line
  if target is Table(table) && table.metatable is None {
    return table.get_field_operand(key)
  }
  self.index_bytes_operand(target, key, origin=frame.closure, expression=object)
}

///|
fn State::eval_one(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Value raise LuaError {
  match expression {
    @syntax.Expr::Nil(_) => Nil
    @syntax.Expr::Boolean(value, _) => Value::bool(value)
    @syntax.Expr::Number(@syntax.Number::Int(number), _) => Integer(number)
    @syntax.Expr::Number(@syntax.Number::Float(number), _) => Float(number)
    @syntax.Expr::String(value, _) => String(value)
    @syntax.Expr::Var(variable, line) =>
      match variable {
        @syntax.VariableRef::Local(slot) => frame.read(slot)
        @syntax.VariableRef::Upvalue(slot) =>
          frame.closure.upvalues[slot].value.to_value()
        @syntax.VariableRef::Global(_, key) => {
          frame.call.line = line
          self
          .index_bytes_operand(
            frame.closure.environment.value.to_value(),
            key,
            origin=frame.closure,
          )
          .to_value()
        }
      }
    @syntax.Expr::Vararg(_) =>
      frame.varargs.get(0).unwrap_or(nil_operand).to_value()
    @syntax.Expr::Paren(inner, _) => self.eval_one(frame, inner)
    @syntax.Expr::Unary(op, inner, line) if op is (Negate | BitNot) =>
      self.eval_unary_arithmetic(frame, op, inner, line).to_value()
    @syntax.Expr::Unary(op, inner, line) => {
      let value = self.eval_one(frame, inner)
      frame.call.line = line
      match op {
        @syntax.UnaryOp::Not => Value::bool(!truthy(value))
        @syntax.UnaryOp::Length =>
          self.len_named(value, origin=frame.closure, expression=inner)
        @syntax.UnaryOp::Negate | @syntax.UnaryOp::BitNot =>
          abort("arithmetic expression handled above")
      }
    }
    @syntax.Expr::Binary(op, left, right, line) => {
      if frame.numeric_slot >= 0 &&
        op is (@syntax.BinaryOp::Modulo | @syntax.BinaryOp::FloorDivide) &&
        right is @syntax.Expr::Number(@syntax.Number::Int(divisor), _) &&
        divisor != 0L &&
        frame.read_pending_integer(left) is Some(dividend) {
        frame.call.line = line
        return Integer(
          self.integer_division(
            if op is @syntax.BinaryOp::Modulo {
              Modulo
            } else {
              FloorDivide
            },
            dividend,
            divisor,
          ),
        )
      }
      if arithmetic_operator(op) is Some(arith) {
        return self
          .eval_binary_arithmetic(frame, arith, left, right, line)
          .to_value()
      }
      if is_comparison(op) {
        return self.eval_comparison(frame, op, left, right, line)
      }
      let lhs = self.eval_one(frame, left)
      if op is @syntax.BinaryOp::And && !truthy(lhs) {
        return lhs
      }
      if op is @syntax.BinaryOp::Or && truthy(lhs) {
        return lhs
      }
      let rhs = self.eval_one(frame, right)
      frame.call.line = line
      match op {
        @syntax.BinaryOp::And | @syntax.BinaryOp::Or => rhs
        @syntax.BinaryOp::Concat =>
          self.concat_named(
            lhs,
            rhs,
            origin=frame.closure,
            left_expr=left,
            right_expr=right,
          )
        _ => abort("arithmetic and comparisons handled above")
      }
    }
    @syntax.Expr::Index(object, String(key, _), line) =>
      self.eval_field(frame, object, key, line).to_value()
    @syntax.Expr::Index(object, key, line) => {
      let target = self.eval_one(frame, object)
      let index = self.eval_one(frame, key)
      frame.call.line = line
      self.index_named(target, index, origin=frame.closure, expression=object)
    }
    @syntax.Expr::Table(fields, _) => Table(self.construct_table(frame, fields))
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) =>
      self.eval_call_operand(frame, expression).to_value()
    @syntax.Expr::Function(proto, _) => frame.make_closure(proto)
  }
}

///|
fn is_comparison(op : @syntax.BinaryOp) -> Bool {
  op is (Equal | NotEqual | Less | LessEqual | Greater | GreaterEqual)
}

///|
fn State::eval_comparison(
  self : State,
  frame : Frame,
  op : @syntax.BinaryOp,
  left : @syntax.Expr,
  right : @syntax.Expr,
  line : Int32,
) -> Value raise LuaError {
  let lhs = self.eval_operand(frame, left)
  let rhs = self.eval_operand(frame, right)
  frame.call.line = line
  let (a, b) = if op is (Greater | GreaterEqual) {
    (rhs, lhs)
  } else {
    (lhs, rhs)
  }
  let equality = op is (Equal | NotEqual)
  let inclusive = op is (LessEqual | GreaterEqual)
  let result = match (a.kind, b.kind) {
    (IntOperand, IntOperand) =>
      if equality {
        a.bits == b.bits
      } else if inclusive {
        a.bits <= b.bits
      } else {
        a.bits < b.bits
      }
    (FloatOperand, FloatOperand) => {
      let x = a.bits.reinterpret_as_double()
      let y = b.bits.reinterpret_as_double()
      if equality {
        x == y
      } else if inclusive {
        x <= y
      } else {
        x < y
      }
    }
    (IntOperand, FloatOperand) => {
      let y = b.bits.reinterpret_as_double()
      if equality {
        integer_equal_float(a.bits, y)
      } else {
        integer_less_float(a.bits, y) ||
        (inclusive && integer_equal_float(a.bits, y))
      }
    }
    (FloatOperand, IntOperand) => {
      let x = a.bits.reinterpret_as_double()
      if equality {
        integer_equal_float(b.bits, x)
      } else {
        float_less_integer(x, b.bits) ||
        (inclusive && integer_equal_float(b.bits, x))
      }
    }
    _ =>
      if equality {
        self.equals(a.to_value(), b.to_value())
      } else {
        self.order(a.to_value(), b.to_value(), inclusive)
      }
  }
  Value::bool(if op is NotEqual { !result } else { result })
}

///|
fn arithmetic_operator(op : @syntax.BinaryOp) -> ArithOp? {
  match op {
    @syntax.BinaryOp::Add => Some(Add)
    @syntax.BinaryOp::Subtract => Some(Subtract)
    @syntax.BinaryOp::Multiply => Some(Multiply)
    @syntax.BinaryOp::Divide => Some(Divide)
    @syntax.BinaryOp::FloorDivide => Some(FloorDivide)
    @syntax.BinaryOp::Modulo => Some(Modulo)
    @syntax.BinaryOp::Power => Some(Power)
    @syntax.BinaryOp::BitAnd => Some(BitAnd)
    @syntax.BinaryOp::BitOr => Some(BitOr)
    @syntax.BinaryOp::BitXor => Some(BitXor)
    @syntax.BinaryOp::ShiftLeft => Some(ShiftLeft)
    @syntax.BinaryOp::ShiftRight => Some(ShiftRight)
    _ => None
  }
}

///|
fn State::eval_operand(
  self : State,
  frame : Frame,
  expr : @syntax.Expr,
) -> RuntimeValue raise LuaError {
  match expr {
    @syntax.Expr::Nil(_) => nil_operand
    @syntax.Expr::Boolean(flag, _) =>
      RuntimeValue::from_value(Value::bool(flag))
    @syntax.Expr::String(bytes, _) => RuntimeValue::from_value(String(bytes))
    @syntax.Expr::Vararg(_) => frame.varargs.get(0).unwrap_or(nil_operand)
    @syntax.Expr::Number(@syntax.Number::Int(value), _) =>
      RuntimeValue::integer(value)
    @syntax.Expr::Number(@syntax.Number::Float(value), _) =>
      RuntimeValue::float(value)
    @syntax.Expr::Paren(inner, _) => self.eval_operand(frame, inner)
    @syntax.Expr::Binary(op, left, right, line) =>
      match arithmetic_operator(op) {
        Some(arith) =>
          self.eval_binary_arithmetic(frame, arith, left, right, line)
        None => RuntimeValue::from_value(self.eval_one(frame, expr))
      }
    @syntax.Expr::Unary(op, inner, line) if op is (Negate | BitNot) =>
      self.eval_unary_arithmetic(frame, op, inner, line)
    @syntax.Expr::Var(@syntax.VariableRef::Local(slot), _) =>
      frame.read_operand(slot)
    @syntax.Expr::Var(@syntax.VariableRef::Upvalue(slot), _) =>
      frame.closure.upvalues[slot].value
    @syntax.Expr::Var(@syntax.VariableRef::Global(_, key), line) => {
      frame.call.line = line
      self.index_bytes_operand(
        frame.closure.environment.value.to_value(),
        key,
        origin=frame.closure,
      )
    }
    @syntax.Expr::Index(object, String(key, _), line) =>
      self.eval_field(frame, object, key, line)
    @syntax.Expr::Index(object, key, line) => {
      let target = self.eval_one(frame, object)
      let index = self.eval_one(frame, key)
      frame.call.line = line
      self.index_operand(target, index, origin=frame.closure, expression=object)
    }
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) =>
      self.eval_call_operand(frame, expr)
    _ => RuntimeValue::from_value(self.eval_one(frame, expr))
  }
}

///|
fn State::eval_unary_arithmetic(
  self : State,
  frame : Frame,
  op : @syntax.UnaryOp,
  inner : @syntax.Expr,
  line : Int32,
) -> RuntimeValue raise LuaError {
  let value = self.eval_operand(frame, inner)
  frame.call.line = line
  self.arith_operands(
    if op is Negate {
      Negate
    } else {
      BitNot
    },
    value,
    value,
    origin=frame.closure,
    left_expr=inner,
    right_expr=inner,
  )
}

///|
fn State::eval_binary_arithmetic(
  self : State,
  frame : Frame,
  op : ArithOp,
  left : @syntax.Expr,
  right : @syntax.Expr,
  line : Int32,
) -> RuntimeValue raise LuaError {
  let lhs = self.eval_operand(frame, left)
  let rhs = self.eval_operand(frame, right)
  frame.call.line = line
  self.arith_operands(
    op,
    lhs,
    rhs,
    origin=frame.closure,
    left_expr=left,
    right_expr=right,
  )
}

///|
fn State::construct_table(
  self : State,
  frame : Frame,
  fields : Array[@syntax.TableField],
) -> Table raise LuaError {
  let mut array_size = 0
  let mut at = 0
  while at < fields.length() {
    let field = fields[at]
    if field is @syntax.TableField::ArrayField(_) {
      array_size += 1
    }
    at += 1
  }
  let table = Table::with_capacity(array_size, fields.length() - array_size)
  // A list-only constructor cannot overwrite a pending list element via a
  // keyed field. Fill its private sequence directly, keeping expansion of the
  // final call or vararg on the ordinary path. This also avoids scanning the
  // unfilled suffix for the length after every store.
  if array_size == fields.length() {
    for i, field in fields {
      if field is @syntax.TableField::ArrayField(expression) {
        if i == array_size - 1 && expands_in_list(expression) {
          let values = self.take_values()
          defer self.recycle_values(values)
          self.eval_runtime_many(frame, expression, values)
          ignore(flush_array_fields(table, values, i.to_int64() + 1L))
        } else {
          let value = self.eval_operand(frame, expression)
          table.sequence[i] = value
          if !value.is_nil() {
            table.boundary = i.to_int64() + 1L
          }
        }
      }
    }
    return table
  }
  let pending = if array_size > 0 { Some(self.take_values()) } else { None }
  let mut index = 1L
  try {
    at = 0
    while at < fields.length() {
      let field = fields[at]
      match field {
        @syntax.TableField::ArrayField(expression) => {
          let values = pending.unwrap()
          if at == fields.length() - 1 {
            self.eval_runtime_many(frame, expression, values)
          } else {
            values.push(self.eval_operand(frame, expression))
          }
        }
        @syntax.TableField::NamedField(_, key, expression) =>
          table.set_bytes(key, self.eval_operand(frame, expression))
        @syntax.TableField::KeyField(key, expression, line) => {
          let key = self.eval_one(frame, key)
          let value = self.eval_operand(frame, expression)
          frame.call.line = line
          table.set_operand(key, value) catch {
            err => raise self.failure(err.message())
          }
        }
      }
      if pending is Some(values) &&
        (values.length() >= 50 || at == fields.length() - 1) {
        index = flush_array_fields(table, values, index)
        values.clear()
      }
      at += 1
    }
  } catch {
    error => {
      if pending is Some(values) {
        self.recycle_values(values)
      }
      raise error
    }
  }
  if pending is Some(values) {
    self.recycle_values(values)
  }
  table
}

///|
fn flush_array_fields(
  table : Table,
  values : Array[RuntimeValue],
  start : Int64,
) -> Int64 raise LuaError {
  let mut index = start
  let mut at = 0
  while at < values.length() {
    table.set_operand(Integer(index), values[at])
    index += 1L
    at += 1
  }
  index
}

///|
fn statement_line(statement : @syntax.Stmt) -> Int32 {
  match statement {
    @syntax.Stmt::Empty(line)
    | @syntax.Stmt::Assign(_, _, line)
    | @syntax.Stmt::LocalDecl(_, _, line)
    | @syntax.Stmt::LocalFunction(_, _, _, line)
    | @syntax.Stmt::CallStmt(_, line)
    | @syntax.Stmt::If(_, _, line)
    | @syntax.Stmt::While(_, _, line, _)
    | @syntax.Stmt::Repeat(_, _, line, _)
    | @syntax.Stmt::NumericFor(_, _, _, _, _, _, line, _)
    | @syntax.Stmt::GenericFor(_, _, _, line, _)
    | @syntax.Stmt::Do(_, line)
    | @syntax.Stmt::Return(_, line)
    | @syntax.Stmt::Break(line, _)
    | @syntax.Stmt::Goto(_, line, _, _, _, _)
    | @syntax.Stmt::Label(_, line, _, _, _, _)
    | @syntax.Stmt::FunctionStmt(_, _, line) => line
  }
}
