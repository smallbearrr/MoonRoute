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
  slots : FixedArray[Value]
  mut captured : FixedArray[Cell?]?
  varargs : Array[Value]?
  results : Array[Value]
}

///|
priv enum Destination {
  Variable(@syntax.VariableRef)
  Field(Value, Value, @syntax.Expr?)
}

///|
fn Frame::bind_slot(self : Frame, slot : Int32, value : Value) -> Unit {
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
fn Frame::read(self : Frame, slot : Int32) -> Value {
  if self.captured is Some(cells) && cells[slot] is Some(cell) {
    cell.value
  } else {
    self.slots[slot]
  }
}

///|
fn Frame::write(self : Frame, slot : Int32, value : Value) -> Unit {
  if self.captured is Some(cells) && cells[slot] is Some(cell) {
    cell.value = value
  } else {
    self.slots[slot] = value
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
          let cell : Cell = { value: self.slots[slot], }
          self.capture_slot(slot, cell)
          self.slots[slot] = Nil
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
fn State::execute(
  self : State,
  closure : LuaClosure,
  args : Array[Value],
  results : Array[Value],
) -> Flow raise LuaError {
  let proto = closure.proto
  let varargs = if proto.is_vararg {
    let values = self.take_values()
    for at = proto.parameter_count; at < args.length(); at = at + 1 {
      values.push(args[at])
    }
    Some(values)
  } else {
    None
  }
  defer (if varargs is Some(values) { self.recycle_values(values) })
  let frame : Frame = {
    closure,
    slots: FixedArray::make(proto.locals.length(), Nil),
    captured: None,
    varargs,
    results,
  }
  for at in 0..<proto.parameter_count {
    frame.bind_slot(at, argument(args, at))
  }
  self.execute_block(frame, proto.body)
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
    self.set_line(statement_line(statement))
    match self.execute_stmt(frame, statement) {
      Continue => position += 1
      Jump(target) => {
        let mut resolved = false
        for at, candidate in body {
          if candidate is @syntax.Stmt::Label(_, _, _, _, _, id) && id == target {
            position = at + 1
            resolved = true
            break
          }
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
      Field(frame.closure.environment.value, Value::bytes(key), None)
    @syntax.Expr::Var(variable, _) => Variable(variable)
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
  value : Value,
) -> Unit raise LuaError {
  match target {
    Variable(@syntax.VariableRef::Local(slot)) => frame.write(slot, value)
    Variable(@syntax.VariableRef::Upvalue(slot)) =>
      frame.closure.upvalues[slot].value = value
    Variable(@syntax.VariableRef::Global(_, key)) =>
      self.set_index(frame.closure.environment.value, Value::bytes(key), value)
    Field(object, key, expression) =>
      self.set_index_named(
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
          self.eval_one(frame, expressions[0])
        } else {
          Nil
        }
        self.set_line(line)
        frame.bind_local(self, locals[0], value)
        return Continue
      }
      let values = self.take_values()
      defer self.recycle_values(values)
      self.eval_list_into(frame, expressions, values)
      self.set_line(line)
      for at, binding in locals {
        frame.bind_local(self, binding, argument(values, at))
      }
      Continue
    }
    @syntax.Stmt::LocalFunction(slot, _, proto, _) => {
      frame.bind_slot(slot, Nil)
      frame.write(slot, frame.make_closure(proto))
      Continue
    }
    @syntax.Stmt::Assign(variables, expressions, line) => {
      if variables.length() == 1 && expressions.length() == 1 {
        let target = self.destination(frame, variables[0])
        let value = self.eval_one(frame, expressions[0])
        self.set_line(line)
        self.assign(frame, target, value)
        return Continue
      }
      let targets = []
      for expression in variables {
        targets.push(self.destination(frame, expression))
      }
      let values = self.take_values()
      defer self.recycle_values(values)
      self.eval_list_into(frame, expressions, values)
      self.set_line(line)
      for at = targets.length() - 1; at >= 0; at = at - 1 {
        self.assign(frame, targets[at], argument(values, at))
      }
      Continue
    }
    @syntax.Stmt::FunctionStmt(expression, proto, line) => {
      let target = self.destination(frame, expression)
      self.set_line(line)
      self.assign(frame, target, frame.make_closure(proto))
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
        self.eval_list_into(frame, expressions, frame.results)
        Returned
      }
    @syntax.Stmt::If(branches, otherwise, _) => {
      for (condition, block) in branches {
        if truthy(self.eval_one(frame, condition)) {
          return self.execute_block(frame, block)
        }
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
      self.set_line(line)
      self.numeric_for(frame, slot, initial, limit, step, body)
    }
    @syntax.Stmt::GenericFor(variables, expressions, body, line, _) => {
      let values = self.take_values()
      defer self.recycle_values(values)
      self.eval_list_into(frame, expressions, values)
      let iterator = argument(values, 0)
      let context = argument(values, 1)
      let mut key = argument(values, 2)
      if truthy(argument(values, 3)) {
        raise self.failure("to-be-closed variables are not supported")
      }
      let results = self.take_values()
      defer self.recycle_values(results)
      while true {
        self.set_line(line)
        let recycle_arguments = iterator is Function(Lua(_))
        let args = if recycle_arguments { self.take_values() } else { [] }
        args.push(context)
        args.push(key)
        ignore(
          self.invoke(
            {
              target: iterator,
              arguments: args,
              site: IteratorCall,
              recycle_arguments,
            },
            results~,
          ),
        )
        key = argument(results, 0)
        if key is Nil {
          break
        }
        for at, (_, slot) in variables {
          frame.bind_slot(slot, argument(results, at))
        }
        results.clear()
        match self.execute_block(frame, body) {
          Broken => break
          Continue => ()
          flow => return flow
        }
      }
      Continue
    }
  }
}

///|
fn Frame::bind_local(
  self : Frame,
  state : State,
  binding : @syntax.LocalInfo,
  value : Value,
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
      frame.bind_slot(slot, Integer(current))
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
      frame.bind_slot(slot, Float(current))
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
  for at, expression in expressions {
    if at == expressions.length() - 1 {
      self.eval_many_into(frame, expression, values)
    } else {
      values.push(self.eval_one(frame, expression))
    }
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
    @syntax.Expr::Vararg(_) =>
      if frame.varargs is Some(varargs) {
        values.append(varargs)
      }
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) =>
      ignore(self.invoke(self.prepare_call(frame, expression), results=values))
    _ => values.push(self.eval_one(frame, expression))
  }
}

///|
fn State::eval_call_discard(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Unit raise LuaError {
  let values = self.take_values()
  defer self.recycle_values(values)
  ignore(self.invoke(self.prepare_call(frame, expression), results=values))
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
      let receiver = self.eval_one(frame, object)
      self.set_line(line)
      let target = if receiver is String(_) && self.string_metatable is None {
        Nil
      } else {
        self.index_named(
          receiver,
          Value::bytes(key),
          origin=frame.closure,
          expression=object,
        )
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
    _ => raise self.failure("invalid call expression")
  }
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
  let recycle_arguments = target is Function(Lua(_))
  let arguments = if recycle_arguments { self.take_values() } else { [] }
  errdefer (if recycle_arguments { self.recycle_values(arguments) })
  if receiver is Some(value) {
    arguments.push(value)
  }
  self.eval_list_into(frame, expressions, arguments)
  self.set_line(line)
  { target, arguments, site, recycle_arguments, }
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
fn State::eval_one(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Value raise LuaError {
  match expression {
    @syntax.Expr::Nil(_) => Nil
    @syntax.Expr::Boolean(value, _) => Boolean(value)
    @syntax.Expr::Number(@syntax.Number::Int(number), _) => Integer(number)
    @syntax.Expr::Number(@syntax.Number::Float(number), _) => Float(number)
    @syntax.Expr::String(value, _) => String(value)
    @syntax.Expr::Var(variable, line) =>
      match variable {
        @syntax.VariableRef::Local(slot) => frame.read(slot)
        @syntax.VariableRef::Upvalue(slot) => frame.closure.upvalues[slot].value
        @syntax.VariableRef::Global(_, key) => {
          self.set_line(line)
          self.index_named(
            frame.closure.environment.value,
            Value::bytes(key),
            origin=frame.closure,
          )
        }
      }
    @syntax.Expr::Vararg(_) =>
      if frame.varargs is Some(values) {
        argument(values, 0)
      } else {
        Nil
      }
    @syntax.Expr::Paren(inner, _) => self.eval_one(frame, inner)
    @syntax.Expr::Unary(op, inner, line) => {
      let value = self.eval_one(frame, inner)
      self.set_line(line)
      match op {
        @syntax.UnaryOp::Not => Boolean(!truthy(value))
        @syntax.UnaryOp::Length =>
          self.len_named(value, origin=frame.closure, expression=inner)
        @syntax.UnaryOp::Negate =>
          self.arith_named(
            Negate,
            value,
            value,
            origin=frame.closure,
            left_expr=inner,
            right_expr=inner,
          )
        @syntax.UnaryOp::BitNot =>
          self.arith_named(
            BitNot,
            value,
            value,
            origin=frame.closure,
            left_expr=inner,
            right_expr=inner,
          )
      }
    }
    @syntax.Expr::Binary(op, left, right, line) => {
      let lhs = self.eval_one(frame, left)
      if op is @syntax.BinaryOp::And && !truthy(lhs) {
        return lhs
      }
      if op is @syntax.BinaryOp::Or && truthy(lhs) {
        return lhs
      }
      let rhs = self.eval_one(frame, right)
      self.set_line(line)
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
        @syntax.BinaryOp::Equal => Boolean(self.equals(lhs, rhs))
        @syntax.BinaryOp::NotEqual => Boolean(!self.equals(lhs, rhs))
        @syntax.BinaryOp::Less => Boolean(self.less_than(lhs, rhs))
        @syntax.BinaryOp::LessEqual => Boolean(self.less_equal(lhs, rhs))
        @syntax.BinaryOp::Greater => Boolean(self.less_than(rhs, lhs))
        @syntax.BinaryOp::GreaterEqual => Boolean(self.less_equal(rhs, lhs))
        @syntax.BinaryOp::Add =>
          self.eval_arithmetic(Add, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::Subtract =>
          self.eval_arithmetic(Subtract, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::Multiply =>
          self.eval_arithmetic(Multiply, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::Divide =>
          self.eval_arithmetic(Divide, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::FloorDivide =>
          self.eval_arithmetic(FloorDivide, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::Modulo =>
          self.eval_arithmetic(Modulo, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::Power =>
          self.eval_arithmetic(Power, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::BitAnd =>
          self.eval_arithmetic(BitAnd, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::BitOr =>
          self.eval_arithmetic(BitOr, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::BitXor =>
          self.eval_arithmetic(BitXor, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::ShiftLeft =>
          self.eval_arithmetic(ShiftLeft, lhs, rhs, frame, left, right)
        @syntax.BinaryOp::ShiftRight =>
          self.eval_arithmetic(ShiftRight, lhs, rhs, frame, left, right)
      }
    }
    @syntax.Expr::Index(object, key, line) => {
      let target = self.eval_one(frame, object)
      let index = self.eval_one(frame, key)
      self.set_line(line)
      self.index_named(target, index, origin=frame.closure, expression=object)
    }
    @syntax.Expr::Table(fields, _) => Table(self.construct_table(frame, fields))
    @syntax.Expr::Call(_, _, _, _) | @syntax.Expr::MethodCall(_, _, _, _, _) => {
      let values = self.take_values()
      defer self.recycle_values(values)
      ignore(self.invoke(self.prepare_call(frame, expression), results=values))
      argument(values, 0)
    }
    @syntax.Expr::Function(proto, _) => frame.make_closure(proto)
  }
}

///|
fn State::eval_arithmetic(
  self : State,
  op : ArithOp,
  lhs : Value,
  rhs : Value,
  frame : Frame,
  left : @syntax.Expr,
  right : @syntax.Expr,
) -> Value raise LuaError {
  self.arith_named(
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
  for field in fields {
    if field is @syntax.TableField::ArrayField(_) {
      array_size += 1
    }
  }
  let table = Table::with_array_size(array_size)
  let pending = []
  let mut index = 1L
  for at, field in fields {
    match field {
      @syntax.TableField::ArrayField(expression) =>
        if at == fields.length() - 1 {
          self.eval_many_into(frame, expression, pending)
        } else {
          pending.push(self.eval_one(frame, expression))
        }
      @syntax.TableField::NamedField(_, key, expression) =>
        table.set_bytes(key, self.eval_one(frame, expression))
      @syntax.TableField::KeyField(key, expression, line) => {
        let key = self.eval_one(frame, key)
        let value = self.eval_one(frame, expression)
        self.set_line(line)
        table.set(key, value) catch {
          err => raise self.failure(err.message())
        }
      }
    }
    if pending.length() >= 50 || at == fields.length() - 1 {
      index = flush_array_fields(table, pending, index)
      pending.clear()
    }
  }
  table
}

///|
fn flush_array_fields(
  table : Table,
  values : Array[Value],
  start : Int64,
) -> Int64 raise LuaError {
  let mut index = start
  for value in values {
    table.set(Integer(index), value)
    index += 1L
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
