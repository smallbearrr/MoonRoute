// MoonRoute infrastructure, no OSRM source.

///|
priv struct Lowerer {
  proto : FuncProto
  code : Array[Instruction]
  numbers : Array[Number]
  strings : Array[Bytes]
  string_indices : Map[Bytes, Int32]
  names : Array[(String, String)]
  name_indices : Map[(String, String), Int32]
  mut register_count : Int32
  mut depth : Int32
}

///|
/// Compile one parser-produced prototype independently of its parent. Cache
/// either the program or the refusal per prototype. On LoweringError,
/// interpret the entire original function.
/// Unused varargs (including the implicit chunk varargs) need no storage.
///
/// ```mbt check
/// test {
///   let chunk = @syntax.parse_text("return 42", "=example")
///   let program = @syntax.lower_function(chunk.main)
///   assert_eq(program.register_count, 1)
/// }
/// ```
pub fn lower_function(
  proto : FuncProto,
) -> CompiledFunction raise LoweringError {
  for binding in proto.locals {
    if binding.captured {
      raise CapturedLocal(binding.name)
    }
    if binding.attribute is Close {
      raise CloseLocal(binding.name)
    }
    if binding.attribute is Const {
      // The parser rejects direct writes, but a future compiler caller may
      // construct the AST directly. Refuse the whole function until the VM
      // can preserve const-local diagnostics and initialization semantics.
      raise ConstLocal(binding.name)
    }
  }
  let count = proto.locals.length()
  let compiler : Lowerer = {
    proto,
    code: [],
    numbers: [],
    strings: [],
    string_indices: {},
    names: [],
    name_indices: {},
    register_count: count,
    depth: 0,
  }
  compiler.block(proto.body, count, [])
  // Also provides a valid target for branches to the end of the function.
  compiler.emit(Return(0, 0), proto.end_line)
  {
    parameter_count: proto.parameter_count,
    local_count: count,
    register_count: compiler.register_count,
    code: FixedArray::from_array(compiler.code),
    numbers: compiler.numbers,
    strings: compiler.strings,
    names: compiler.names,
  }
}

///|
fn Lowerer::intern(self : Lowerer, key : Bytes) -> Int32 {
  if self.string_indices.get(key) is Some(index) {
    return index
  }
  let index = self.strings.length()
  self.strings.push(key)
  self.string_indices[key] = index
  index
}

///|
fn Lowerer::name_index(self : Lowerer, info : (String, String)?) -> Int32 {
  guard info is Some(name) else { return -1 }
  if self.name_indices.get(name) is Some(index) {
    return index
  }
  let index = self.names.length()
  self.names.push(name)
  self.name_indices[name] = index
  index
}

///|
fn Lowerer::origin(self : Lowerer, expr : Expr) -> Int32 {
  self.name_index(expr.variable_name(self.proto.locals, self.proto.upvalues))
}

///|
fn Lowerer::emit(
  self : Lowerer,
  op : Operation,
  line : Int32,
  left~ : Int32 = -1,
  right~ : Int32 = -1,
) -> Unit {
  self.code.push({ op, line, left_name: left, right_name: right, })
}

///|
fn Lowerer::placeholder(self : Lowerer, line : Int32) -> Int32 {
  let pc = self.code.length()
  self.emit(Jump(-1), line)
  pc
}

///|
fn Lowerer::patch(self : Lowerer, pc : Int32, op : Operation) -> Unit {
  self.code[pc] = { ..self.code[pc], op, }
}

///|
fn Lowerer::finish_jumps(self : Lowerer, jumps : Array[Int32]) -> Unit {
  for pc in jumps {
    self.patch(pc, Jump(self.code.length()))
  }
}

///|
// Each statement can reuse all slots from base upwards. A nested numeric
// loop reserves its private state below its own body's scratch range.
fn Lowerer::block(
  self : Lowerer,
  body : Array[Stmt],
  base : Int32,
  breaks : Array[Int32],
) -> Unit raise LoweringError {
  for stmt in body {
    match stmt {
      Empty(_) => ()
      LocalDecl([binding], [], line) => self.emit(LoadNil(binding.slot), line)
      LocalDecl([binding], [value], line) => {
        self.expr(value, base)
        self.emit(Move(binding.slot, base), line)
      }
      Assign([target], [value], line) => self.assign(target, value, base, line)
      LocalDecl(_, _, _) | Assign(_, _, _) => raise MultipleAssignment
      CallStmt(call, _) => self.expr(call, base, results=0)
      Return([], line) => self.emit(Return(0, 0), line)
      Return([value], line) => {
        if expands(value) {
          raise MultipleReturn
        }
        self.expr(value, base)
        self.emit(Return(base, 1), line)
      }
      Return(_, _) => raise MultipleReturn
      Do(stmts, _) => self.block(stmts, base, breaks)
      If(branches, otherwise, _) => {
        let exits = []
        for i, branch in branches {
          let (condition, statements) = branch
          self.expr(condition, base)
          let line = expression_line(condition)
          let skip = self.placeholder(line)
          self.block(statements, base, breaks)
          if i + 1 < branches.length() || !otherwise.is_empty() {
            exits.push(self.placeholder(line))
          }
          self.patch(skip, JumpFalse(base, self.code.length()))
        }
        self.block(otherwise, base, breaks)
        self.finish_jumps(exits)
      }
      Break(line, _) => breaks.push(self.placeholder(line))
      While(condition, statements, line, _) => {
        let exits = []
        let start = self.code.length()
        self.expr(condition, base)
        let skip = self.placeholder(expression_line(condition))
        self.block(statements, base, exits)
        self.emit(Jump(start), line)
        self.patch(skip, JumpFalse(base, self.code.length()))
        self.finish_jumps(exits)
      }
      Repeat(statements, condition, _, _) => {
        let exits = []
        let start = self.code.length()
        self.block(statements, base, exits)
        self.expr(condition, base)
        self.emit(JumpFalse(base, start), expression_line(condition))
        self.finish_jumps(exits)
      }
      NumericFor(slot, _, initial, limit, step, statements, line, _) => {
        self.expr(initial, base)
        self.expr(limit, base + 1)
        self.expr(step.unwrap_or(Number(Int(1L), line)), base + 2)
        let prepare = self.placeholder(line)
        let exits = []
        self.block(statements, base + 3, exits)
        self.emit(ForNext(base, slot, prepare + 1), line)
        self.patch(prepare, ForPrepare(base, slot, self.code.length()))
        self.finish_jumps(exits)
      }
      GenericFor(_, _, _, _, _) => raise GenericLoop
      LocalFunction(_, _, _, _) | FunctionStmt(_, _, _) => raise ClosureCreation
      Label(_, _, _, _, _, _) | Goto(_, _, _, _, _, _) => raise LabelOrGoto
    }
  }
}

///|
// Address evaluation precedes the RHS. Even a simple receiver can be an
// upvalue replaced by a call in the key or value expression.
fn Lowerer::assign(
  self : Lowerer,
  target : Expr,
  value : Expr,
  base : Int32,
  line : Int32,
) -> Unit raise LoweringError {
  match target {
    Var(Local(slot), _) => {
      self.expr(value, base)
      self.emit(Move(slot, base), line)
    }
    Var(Upvalue(slot), _) => {
      self.expr(value, base)
      self.emit(SetUpvalue(slot, base), line)
    }
    Var(Global(_, key), at) => {
      self.emit(LoadEnvironment(base), at)
      self.expr(value, base + 1)
      self.emit(
        SetField(base, self.intern(key), base + 1),
        line,
        left=self.name_index(Some(("upvalue", "_ENV"))),
      )
    }
    Index(object, String(key, _), _) => {
      self.expr(object, base)
      self.expr(value, base + 1)
      self.emit(
        SetField(base, self.intern(key), base + 1),
        line,
        left=self.origin(object),
      )
    }
    Index(object, key, _) => {
      self.expr(object, base)
      self.expr(key, base + 1)
      self.expr(value, base + 2)
      self.emit(
        SetIndex(base, base + 1, base + 2),
        line,
        left=self.origin(object),
      )
    }
    _ => raise InvalidTarget
  }
}
