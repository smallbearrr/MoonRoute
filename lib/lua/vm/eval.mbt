// Ported from Lua 5.4.7 (MIT): lua/doc/manual.html, lua/src/lvm.c, lua/src/ldebug.c

///|
priv enum Flow {
  Continue
  Returned(Array[Value])
  Tail(Invocation)
  Broken
  Jump(Int32)
}

///|
priv enum Slot {
  Direct(Value)
  Captured(Cell)
}

///|
priv struct Frame {
  closure : LuaClosure
  slots : FixedArray[Slot]
  varargs : Array[Value]
}

///|
priv enum Destination {
  Variable(@syntax.VariableRef)
  Field(Value, Value, String)
}

///|
fn Frame::bind_slot(self : Frame, slot : Int32, value : Value) -> Unit {
  self.slots[slot] = if self.closure.proto.locals[slot].captured {
    Captured({ value, })
  } else {
    Direct(value)
  }
}

///|
fn Frame::read(self : Frame, slot : Int32) -> Value {
  match self.slots[slot] {
    Direct(value) => value
    Captured(cell) => cell.value
  }
}

///|
fn Frame::write(self : Frame, slot : Int32, value : Value) -> Unit {
  match self.slots[slot] {
    Direct(_) => self.slots[slot] = Direct(value)
    Captured(cell) => cell.value = value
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
        match self.slots[slot] {
          Captured(cell) => cell
          Direct(value) => {
            let cell : Cell = { value, }
            self.slots[slot] = Captured(cell)
            cell
          }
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
) -> Flow raise LuaError {
  let proto = closure.proto
  let varargs = []
  if proto.is_vararg {
    for at = proto.parameter_count; at < args.length(); at = at + 1 {
      varargs.push(args[at])
    }
  }
  let frame : Frame = {
    closure,
    slots: FixedArray::make(proto.locals.length(), Direct(Nil)),
    varargs,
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
    @syntax.Expr::Var(@syntax.VariableRef::Global(name), _) =>
      Field(
        frame.closure.environment.value,
        Value::str(name),
        " (upvalue '_ENV')",
      )
    @syntax.Expr::Var(variable, _) => Variable(variable)
    @syntax.Expr::Index(object, key, _) =>
      Field(
        self.eval_one(frame, object),
        self.eval_one(frame, key),
        frame.variable_info(object),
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
    Variable(@syntax.VariableRef::Global(name)) =>
      self.set_index(frame.closure.environment.value, Value::str(name), value)
    Field(object, key, info) => self.set_index_named(object, key, value, info)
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
      let values = self.eval_list(frame, expressions)
      self.set_line(line)
      for at, binding in locals {
        if binding.attribute is @syntax.LocalAttribute::Close {
          raise self.failure("to-be-closed variables are not supported")
        }
        frame.bind_slot(binding.slot, argument(values, at))
      }
      Continue
    }
    @syntax.Stmt::LocalFunction(slot, _, proto, _) => {
      frame.bind_slot(slot, Nil)
      frame.write(slot, frame.make_closure(proto))
      Continue
    }
    @syntax.Stmt::Assign(variables, expressions, line) => {
      let targets = []
      for expression in variables {
        targets.push(self.destination(frame, expression))
      }
      let values = self.eval_list(frame, expressions)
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
      ignore(self.invoke(self.prepare_call(frame, expression)))
      Continue
    }
    @syntax.Stmt::Return(expressions, _) =>
      if expressions.length() == 1 &&
        expressions[0]
        is (@syntax.Expr::Call(_, _, _) | @syntax.Expr::MethodCall(_, _, _, _)) {
        Tail(self.prepare_call(frame, expressions[0]))
      } else {
        Returned(self.eval_list(frame, expressions))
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
      let values = self.eval_list(frame, expressions)
      let iterator = argument(values, 0)
      let context = argument(values, 1)
      let mut key = argument(values, 2)
      if truthy(argument(values, 3)) {
        raise self.failure("to-be-closed variables are not supported")
      }
      while true {
        self.set_line(line)
        let results = self.invoke({
          target: iterator,
          arguments: [context, key],
          name: Some("for iterator"),
          is_method: false,
          info: " (for iterator)",
        })
        key = argument(results, 0)
        if key is Nil {
          break
        }
        for at, (_, slot) in variables {
          frame.bind_slot(slot, argument(results, at))
        }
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
fn State::eval_list(
  self : State,
  frame : Frame,
  expressions : Array[@syntax.Expr],
) -> Array[Value] raise LuaError {
  let values = []
  for at, expression in expressions {
    if at == expressions.length() - 1 {
      values.append(self.eval_many(frame, expression))
    } else {
      values.push(self.eval_one(frame, expression))
    }
  }
  values
}

///|
fn State::eval_many(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Array[Value] raise LuaError {
  match expression {
    @syntax.Expr::Vararg(_) => frame.varargs
    @syntax.Expr::Call(_, _, _) | @syntax.Expr::MethodCall(_, _, _, _) =>
      self.invoke(self.prepare_call(frame, expression))
    _ => [self.eval_one(frame, expression)]
  }
}

///|
fn State::prepare_call(
  self : State,
  frame : Frame,
  expression : @syntax.Expr,
) -> Invocation raise LuaError {
  match expression {
    @syntax.Expr::Call(callee, expressions, line) => {
      let target = self.eval_one(frame, callee)
      let arguments = self.eval_list(frame, expressions)
      self.set_line(line)
      {
        target,
        arguments,
        name: frame.variable_name(callee).map(fn(item) { item.1 }),
        is_method: false,
        info: frame.variable_info(callee),
      }
    }
    @syntax.Expr::MethodCall(object, name, expressions, line) => {
      let receiver = self.eval_one(frame, object)
      self.set_line(line)
      let target = if receiver is String(_) && self.string_metatable is None {
        Nil
      } else {
        self.index_named(
          receiver,
          Value::str(name),
          frame.variable_info(object),
        )
      }
      let arguments = [receiver, ..self.eval_list(frame, expressions)]
      self.set_line(line)
      {
        target,
        arguments,
        name: Some(name),
        is_method: true,
        info: " (method '\{name}')",
      }
    }
    _ => raise self.failure("invalid call expression")
  }
}

///|
fn Frame::variable_name(
  self : Frame,
  expression : @syntax.Expr,
) -> (String, String)? {
  match expression {
    @syntax.Expr::Var(@syntax.VariableRef::Local(slot), _) =>
      Some(("local", self.closure.proto.locals[slot].name))
    @syntax.Expr::Var(@syntax.VariableRef::Upvalue(slot), _) =>
      Some(("upvalue", self.closure.proto.upvalues[slot].name))
    @syntax.Expr::Var(@syntax.VariableRef::Global(name), _) =>
      Some(("global", name))
    @syntax.Expr::Index(object, key, _) => {
      let is_environment = match object {
        @syntax.Expr::Var(@syntax.VariableRef::Local(slot), _) =>
          self.closure.proto.locals[slot].name == "_ENV"
        @syntax.Expr::Var(@syntax.VariableRef::Upvalue(slot), _) =>
          self.closure.proto.upvalues[slot].name == "_ENV"
        _ => false
      }
      let kind = if is_environment { "global" } else { "field" }
      let name = match key {
        @syntax.Expr::Number(@syntax.Number::Int(index), _) if index >= 0L &&
          index <= 255L => "integer index"
        @syntax.Expr::String(bytes, _) => @utf8.decode_lossy(bytes)
        _ => "?"
      }
      Some((kind, name))
    }
    @syntax.Expr::String(value, _) =>
      Some(("constant", @utf8.decode_lossy(value)))
    @syntax.Expr::Paren(expression, _) => self.variable_name(expression)
    _ => None
  }
}

///|
fn Frame::variable_info(self : Frame, expression : @syntax.Expr) -> String {
  match self.variable_name(expression) {
    Some((kind, name)) => " (\{kind} '\{name}')"
    None => ""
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
        @syntax.VariableRef::Global(name) => {
          self.set_line(line)
          self.index_named(
            frame.closure.environment.value,
            Value::str(name),
            " (upvalue '_ENV')",
          )
        }
      }
    @syntax.Expr::Vararg(_) => argument(frame.varargs, 0)
    @syntax.Expr::Paren(inner, _) => self.eval_one(frame, inner)
    @syntax.Expr::Unary(op, inner, line) => {
      let value = self.eval_one(frame, inner)
      self.set_line(line)
      match op {
        @syntax.UnaryOp::Not => Boolean(!truthy(value))
        @syntax.UnaryOp::Length =>
          self.len_named(value, frame.variable_info(inner))
        @syntax.UnaryOp::Negate =>
          self.arith_named(
            Negate,
            value,
            value,
            frame.variable_info(inner),
            frame.variable_info(inner),
          )
        @syntax.UnaryOp::BitNot =>
          self.arith_named(
            BitNot,
            value,
            value,
            frame.variable_info(inner),
            frame.variable_info(inner),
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
            frame.variable_info(left),
            frame.variable_info(right),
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
      self.index_named(target, index, frame.variable_info(object))
    }
    @syntax.Expr::Table(fields, _) => Table(self.construct_table(frame, fields))
    @syntax.Expr::Call(_, _, _) | @syntax.Expr::MethodCall(_, _, _, _) =>
      argument(self.invoke(self.prepare_call(frame, expression)), 0)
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
  let bitwise = op is (BitAnd | BitOr | BitXor | ShiftLeft | ShiftRight)
  let valid = if bitwise {
    integer_value(lhs) is Some(_) && integer_value(rhs) is Some(_)
  } else {
    numeric_value(lhs) is Some(_) && numeric_value(rhs) is Some(_)
  }
  if valid {
    self.arith(op, lhs, rhs)
  } else {
    self.arith_named(
      op,
      lhs,
      rhs,
      frame.variable_info(left),
      frame.variable_info(right),
    )
  }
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
          pending.append(self.eval_many(frame, expression))
        } else {
          pending.push(self.eval_one(frame, expression))
        }
      @syntax.TableField::NamedField(name, expression) =>
        table.set_str(name, self.eval_one(frame, expression))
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
