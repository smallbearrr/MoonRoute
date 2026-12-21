// MoonRoute infrastructure, no OSRM source.

///|
// Parentheses force one result. Only a bare final call can open a list
// here, since all uses of ... are rejected.
fn expands(expr : Expr) -> Bool {
  expr is (Call(_, _, _, _) | MethodCall(_, _, _, _, _))
}

///|
// Evaluate into dst and scratch above it, leaving lower registers live.
// Only call statements request zero results. Even the last call of a
// single-target assignment or declaration is adjusted to exactly one.
fn Lowerer::expr(
  self : Lowerer,
  expr : Expr,
  dst : Int32,
  results~ : Int32 = 1,
) -> Unit raise LoweringError {
  // Suffix chains and left-associated operations can grow independently
  // of the parser's nesting limit.
  if self.depth >= 256 {
    raise ExcessiveNesting
  }
  self.depth += 1
  self.register_count = self.register_count.max(dst + 1)
  match expr {
    Nil(line) => self.emit(LoadNil(dst), line)
    Boolean(value, line) => self.emit(LoadBool(dst, value), line)
    Number(value, line) => {
      self.emit(LoadNumber(dst, self.numbers.length()), line)
      self.numbers.push(value)
    }
    String(bytes, line) => self.emit(LoadString(dst, self.intern(bytes)), line)
    Var(Local(slot), line) => self.emit(Move(dst, slot), line)
    Var(Upvalue(slot), line) => self.emit(GetUpvalue(dst, slot), line)
    Var(Global(_, key), line) => {
      self.emit(LoadEnvironment(dst), line)
      self.emit(
        GetField(dst, self.intern(key)),
        line,
        left=self.name_index(Some(("upvalue", "_ENV"))),
      )
    }
    Paren(inner, _) => self.expr(inner, dst)
    Unary(op, inner, line) => {
      self.expr(inner, dst)
      let name = self.origin(inner)
      self.emit(Unary(op, dst), line, left=name, right=name)
    }
    Binary(op, lhs, rhs, line) if op is (And | Or) => {
      self.expr(lhs, dst)
      let skip = self.placeholder(line)
      self.expr(rhs, dst)
      let end = self.code.length()
      self.patch(
        skip,
        if op is And {
          JumpFalse(dst, end)
        } else {
          JumpTrue(dst, end)
        },
      )
    }
    Binary(op, lhs, rhs, line) => {
      self.expr(lhs, dst)
      self.expr(rhs, dst + 1)
      self.emit(
        Binary(op, dst, dst + 1),
        line,
        left=self.origin(lhs),
        right=self.origin(rhs),
      )
    }
    Index(object, String(key, _), line) => {
      self.expr(object, dst)
      self.emit(GetField(dst, self.intern(key)), line, left=self.origin(object))
    }
    Index(object, key, line) => {
      self.expr(object, dst)
      self.expr(key, dst + 1)
      self.emit(GetIndex(dst, dst + 1), line, left=self.origin(object))
    }
    Call(callee, args, line, name) => {
      self.expr(callee, dst)
      self.arguments(args, dst + 1)
      self.emit(
        Call(dst, args.length(), results),
        line,
        left=self.name_index(name),
      )
    }
    MethodCall(object, name, key, args, line) => {
      self.expr(object, dst + 1)
      self.emit(
        GetMethod(dst, self.intern(key)),
        line,
        left=self.origin(object),
      )
      self.arguments(args, dst + 2)
      self.emit(
        Call(dst, args.length() + 1, results),
        line,
        left=self.name_index(Some(("method", name))),
      )
    }
    Table(fields, line) => self.table(fields, dst, line)
    Function(_, _) => raise ClosureCreation
    Vararg(_) => raise VarargUse
  }
  self.depth -= 1
}

///|
fn Lowerer::arguments(
  self : Lowerer,
  args : Array[Expr],
  first : Int32,
) -> Unit raise LoweringError {
  for i, arg in args {
    if i + 1 == args.length() && expands(arg) {
      raise ExpandingArgument
    }
    self.expr(arg, first + i)
  }
}

///|
// Pure lists and named records have no pending-list/key overwrite conflicts.
fn Lowerer::table(
  self : Lowerer,
  fields : Array[TableField],
  dst : Int32,
  line : Int32,
) -> Unit raise LoweringError {
  let count = fields.length()
  let list = fields.get(0) is Some(ArrayField(_))
  self.emit(
    if list {
      NewTable(dst, count, 0)
    } else {
      NewTable(dst, 0, count)
    },
    line,
  )
  for i, field in fields {
    match field {
      ArrayField(value) if list => {
        if i + 1 == count && expands(value) {
          raise ExpandingList
        }
        self.expr(value, dst + 1)
        self.emit(SetList(dst, i + 1, dst + 1), expression_line(value))
      }
      NamedField(_, key, value) if !list => {
        self.expr(value, dst + 1)
        self.emit(
          SetField(dst, self.intern(key), dst + 1),
          expression_line(value),
        )
      }
      _ => raise ComplexTable
    }
  }
}
