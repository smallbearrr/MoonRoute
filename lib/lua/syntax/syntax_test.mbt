// Ported from Lua 5.4.7 (MIT): lua/src/lparser.c, lua/src/lobject.c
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
fn expression_sexp(expression : @syntax.Expr) -> String {
  match expression {
    @syntax.Expr::Nil(_) => "nil"
    @syntax.Expr::Boolean(value, _) => if value { "true" } else { "false" }
    @syntax.Expr::Number(@syntax.Number::Int(value), _) => "(int \{value})"
    @syntax.Expr::Number(@syntax.Number::Float(value), _) => "(float \{value})"
    @syntax.Expr::String(bytes, _) =>
      "(string \"\{@utf8.decode_lossy(bytes[:])}\")"
    @syntax.Expr::Var(@syntax.VariableRef::Local(slot), _) => "(local \{slot})"
    @syntax.Expr::Var(@syntax.VariableRef::Upvalue(slot), _) =>
      "(upvalue \{slot})"
    @syntax.Expr::Var(@syntax.VariableRef::Global(name, _), _) =>
      "(global \"\{name}\")"
    @syntax.Expr::Vararg(_) => "..."
    @syntax.Expr::Paren(value, _) => "(paren \{expression_sexp(value)})"
    @syntax.Expr::Unary(op, value, _) =>
      "(\{unary_name(op)} \{expression_sexp(value)})"
    @syntax.Expr::Binary(op, left, right, _) =>
      "(\{binary_name(op)} \{expression_sexp(left)} \{expression_sexp(right)})"
    @syntax.Expr::Index(base, key, _) =>
      "(index \{expression_sexp(base)} \{expression_sexp(key)})"
    @syntax.Expr::Call(base, arguments, _, _) =>
      "(call \{expression_sexp(base)}\{expression_list_sexp(arguments)})"
    @syntax.Expr::MethodCall(base, name, _, arguments, _) =>
      "(method \{expression_sexp(base)} \"\{name}\"\{expression_list_sexp(arguments)})"
    @syntax.Expr::Function(_, _) => "(function)"
    @syntax.Expr::Table(fields, _) => {
      let mut result = "(table"
      for field in fields {
        let item = match field {
          @syntax.TableField::ArrayField(value) => expression_sexp(value)
          @syntax.TableField::NamedField(name, _, value) =>
            "(field \"\{name}\" \{expression_sexp(value)})"
          @syntax.TableField::KeyField(key, value, _) =>
            "(key \{expression_sexp(key)} \{expression_sexp(value)})"
        }
        result += " " + item
      }
      result + ")"
    }
  }
}

///|
fn expression_list_sexp(expressions : Array[@syntax.Expr]) -> String {
  let mut result = ""
  for expression in expressions {
    result += " " + expression_sexp(expression)
  }
  result
}

///|
fn unary_name(op : @syntax.UnaryOp) -> String {
  match op {
    @syntax.UnaryOp::Negate => "-"
    @syntax.UnaryOp::Not => "not"
    @syntax.UnaryOp::Length => "#"
    @syntax.UnaryOp::BitNot => "~"
  }
}

///|
fn binary_name(op : @syntax.BinaryOp) -> String {
  match op {
    @syntax.BinaryOp::Add => "+"
    @syntax.BinaryOp::Subtract => "-"
    @syntax.BinaryOp::Multiply => "*"
    @syntax.BinaryOp::Divide => "/"
    @syntax.BinaryOp::FloorDivide => "//"
    @syntax.BinaryOp::Modulo => "%"
    @syntax.BinaryOp::Power => "^"
    @syntax.BinaryOp::Concat => ".."
    @syntax.BinaryOp::Equal => "=="
    @syntax.BinaryOp::NotEqual => "~="
    @syntax.BinaryOp::Less => "<"
    @syntax.BinaryOp::LessEqual => "<="
    @syntax.BinaryOp::Greater => ">"
    @syntax.BinaryOp::GreaterEqual => ">="
    @syntax.BinaryOp::And => "and"
    @syntax.BinaryOp::Or => "or"
    @syntax.BinaryOp::BitAnd => "&"
    @syntax.BinaryOp::BitOr => "|"
    @syntax.BinaryOp::BitXor => "~"
    @syntax.BinaryOp::ShiftLeft => "<<"
    @syntax.BinaryOp::ShiftRight => ">>"
  }
}

///|
test "basic local and return parsing" {
  let chunk = @syntax.parse_text("local x = 3; return x", "=case")
  assert_eq(chunk.main.locals.length(), 1)
  assert_eq(chunk.main.body.length(), 3)
  match chunk.main.body[2] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::Var(@syntax.VariableRef::Local(0), _) => ()
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "expression precedence and associativity" {
  let chunk = @syntax.parse_text(
    "return 2 ^ 3 ^ 2, -x ^ 2, a .. b .. c, not a == b", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) => {
      match values[0] {
        @syntax.Expr::Binary(
          @syntax.BinaryOp::Power,
          _,
          @syntax.Expr::Binary(@syntax.BinaryOp::Power, _, _, _),
          _,
        ) => ()
        _ => panic()
      }
      assert_eq(expression_sexp(values[0]), "(^ (int 2) (^ (int 3) (int 2)))")
      match values[1] {
        @syntax.Expr::Unary(
          @syntax.UnaryOp::Negate,
          @syntax.Expr::Binary(@syntax.BinaryOp::Power, _, _, _),
          _,
        ) => ()
        _ => panic()
      }
      match values[2] {
        @syntax.Expr::Binary(
          @syntax.BinaryOp::Concat,
          _,
          @syntax.Expr::Binary(@syntax.BinaryOp::Concat, _, _, _),
          _,
        ) => ()
        _ => panic()
      }
      match values[3] {
        @syntax.Expr::Binary(
          @syntax.BinaryOp::Equal,
          @syntax.Expr::Unary(@syntax.UnaryOp::Not, _, _),
          _,
          _,
        ) => ()
        _ => panic()
      }
      assert_eq(
        expression_sexp(values[3]),
        "(== (not (index (upvalue 0) (string \"a\"))) (index (upvalue 0) (string \"b\")))",
      )
    }
    _ => panic()
  }
}

///|
test "AST keeps parentheses and multi-target assignment shape" {
  let call_chunk = @syntax.parse_text("return (f())", "=case")
  match call_chunk.main.body[0] {
    @syntax.Stmt::Return(
      [@syntax.Expr::Paren(@syntax.Expr::Call(_, _, _, _), _)],
      _,
    ) => ()
    _ => panic()
  }
  let assignment_chunk = @syntax.parse_text("a,b = f()", "=case")
  match assignment_chunk.main.body[0] {
    @syntax.Stmt::Assign(targets, values, _) => {
      assert_eq(targets.length(), 2)
      assert_eq(values.length(), 1)
      match targets[0] {
        @syntax.Expr::Index(
          @syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _),
          @syntax.Expr::String(key, _),
          _,
        ) => assert_eq(@utf8.decode(key), "a")
        _ => panic()
      }
      match targets[1] {
        @syntax.Expr::Index(
          @syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _),
          @syntax.Expr::String(key, _),
          _,
        ) => assert_eq(@utf8.decode(key), "b")
        _ => panic()
      }
      match values[0] {
        @syntax.Expr::Call(_, _, _, _) => ()
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "AST keeps logical and shift arithmetic precedence" {
  let chunk = @syntax.parse_text("return a or b and c, 1 + 2 * 3 << 1", "=case")
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) => {
      assert_eq(
        expression_sexp(values[0]),
        "(or (index (upvalue 0) (string \"a\")) (and (index (upvalue 0) (string \"b\")) (index (upvalue 0) (string \"c\"))))",
      )
      assert_eq(
        expression_sexp(values[1]),
        "(<< (+ (int 1) (* (int 2) (int 3))) (int 1))",
      )
    }
    _ => panic()
  }
}

///|
test "decimal number parsing" {
  match @syntax.parse_number(@utf8.encode("9223372036854775807")) {
    Some(@syntax.Number::Int(9223372036854775807L)) => ()
    _ => panic()
  }
  match @syntax.parse_number(@utf8.encode("2.5")) {
    Some(@syntax.Number::Float(value)) => assert_eq(value, 2.5)
    _ => panic()
  }
  match @syntax.parse_number(@utf8.encode("1e")) {
    None => ()
    Some(_) => panic()
  }
  match @syntax.parse_number(@utf8.encode(" 12 ")) {
    Some(@syntax.Number::Int(12L)) => ()
    _ => panic()
  }
  match @syntax.parse_number(@utf8.encode("0xffffffffffffffff")) {
    Some(@syntax.Number::Int(-1L)) => ()
    _ => panic()
  }
  match @syntax.parse_number(@utf8.encode("0xA.8p0")) {
    Some(@syntax.Number::Float(value)) => assert_eq(value, 10.5)
    _ => panic()
  }
}

///|
test "chunk display names" {
  assert_eq(@syntax.chunk_display_name("=case"), "case")
  assert_eq(@syntax.chunk_display_name("@some/file.lua"), "some/file.lua")
  assert_eq(@syntax.chunk_display_name("line1\nline2"), "[string \"line1...\"]")
  assert_eq(
    @syntax.chunk_display_name(
      "a very long chunk name that goes on and on and on forever",
    ),
    "[string \"a very long chunk name that goes on and on an...\"]",
  )
  let mut source_name = ""
  let mut file_name = "@"
  for _ in 0..<100 {
    source_name += "x"
    file_name += "x"
  }
  let mut short_source_prefix = ""
  for _ in 0..<45 {
    short_source_prefix += "x"
  }
  let mut short_file_suffix = ""
  for _ in 0..<56 {
    short_file_suffix += "x"
  }
  assert_eq(
    @syntax.chunk_display_name(source_name),
    "[string \"" + short_source_prefix + "...\"]",
  )
  assert_eq(@syntax.chunk_display_name(file_name), "..." + short_file_suffix)
}

///|
test "chunk display names follow byte truncation rules" {
  assert_eq(@syntax.chunk_display_name("@"), "")
  assert_eq(@syntax.chunk_display_name("=name"), "name")
  assert_eq(@syntax.chunk_display_name("a\rb"), "[string \"a\rb\"]")
  assert_eq(@syntax.chunk_display_name("line1\nline2"), "[string \"line1...\"]")
  assert_eq(@syntax.chunk_display_name("a\nb"), "[string \"a...\"]")
  let mut file = "@"
  let mut literal = ""
  for _ in 0..<100 {
    file += "x"
    literal += "x"
  }
  let mut suffix = ""
  let mut prefix = ""
  for _ in 0..<56 {
    suffix += "x"
  }
  for _ in 0..<45 {
    prefix += "x"
  }
  assert_eq(@syntax.chunk_display_name(file), "..." + suffix)
  assert_eq(
    @syntax.chunk_display_name(literal),
    "[string \"" + prefix + "...\"]",
  )
}

///|
test "blocks and loop forms" {
  let chunk = @syntax.parse_text(
    "local outer = 1\ndo local inner = outer end\nwhile outer do break end\nfor i = 1, 3 do local copy = i end\nfor k, v in pairs(t) do print(k, v) end\nrepeat local again = outer until again",
    "=case",
  )
  assert_eq(chunk.main.locals.length(), 7)
  match chunk.main.body[3] {
    @syntax.Stmt::NumericFor(slot, "i", _, _, _, _, _, _) => assert_eq(slot, 2)
    _ => panic()
  }
  match chunk.main.body[4] {
    @syntax.Stmt::GenericFor(names, _, _, _, _) => {
      assert_eq(names.length(), 2)
      assert_eq(names[0].1, 4)
      assert_eq(names[1].1, 5)
    }
    _ => panic()
  }
  match chunk.main.body[5] {
    @syntax.Stmt::Repeat(
      body,
      @syntax.Expr::Var(@syntax.VariableRef::Local(6), _),
      _,
      _,
    ) => assert_eq(body.length(), 1)
    _ => panic()
  }
}

///|
test "break refers to its nearest loop exit target" {
  let chunk = @syntax.parse_text(
    "while true do while true do break end break end", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::While(_, outer_body, _, outer_target) =>
      match outer_body[0] {
        @syntax.Stmt::While(_, inner_body, _, inner_target) => {
          match inner_body[0] {
            @syntax.Stmt::Break(_, target) => assert_eq(target, inner_target)
            _ => panic()
          }
          match outer_body[1] {
            @syntax.Stmt::Break(_, target) => assert_eq(target, outer_target)
            _ => panic()
          }
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "local function captures an outer local" {
  let chunk = @syntax.parse_text(
    "local value = 1\nlocal function read() return value end", "=case",
  )
  assert_true(chunk.main.locals[0].captured)
  match chunk.main.body[1] {
    @syntax.Stmt::LocalFunction(_, "read", proto, _) => {
      assert_eq(proto.parameter_count, 0)
      assert_eq(proto.upvalues.length(), 1)
      match proto.upvalues[0].source {
        @syntax.UpvalueSource::LocalSlot(0) => ()
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "three nested functions preserve an upvalue chain" {
  let chunk = @syntax.parse_text(
    "local value = 1\nlocal function outer()\n  local function middle()\n    return function() return value end\n  end\n  return middle\nend",
    "=case",
  )
  assert_true(chunk.main.locals[0].captured)
  match chunk.main.body[1] {
    @syntax.Stmt::LocalFunction(_, "outer", outer, _) => {
      assert_eq(outer.upvalues.length(), 1)
      match outer.body[0] {
        @syntax.Stmt::LocalFunction(_, "middle", middle, _) => {
          assert_eq(middle.upvalues.length(), 1)
          match middle.upvalues[0].source {
            @syntax.UpvalueSource::ParentUpvalue(0) => ()
            _ => panic()
          }
          match middle.body[0] {
            @syntax.Stmt::Return(values, _) =>
              match values[0] {
                @syntax.Expr::Function(inner, _) => {
                  assert_eq(inner.upvalues.length(), 1)
                  match inner.upvalues[0].source {
                    @syntax.UpvalueSource::ParentUpvalue(0) => ()
                    _ => panic()
                  }
                }
                _ => panic()
              }
            _ => panic()
          }
        }
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "shadowed locals resolve the initializer outside and capture only the inner slot" {
  let chunk = @syntax.parse_text(
    "local x = 1\ndo local x = x\nlocal function f() return x end end", "=case",
  )
  assert_false(chunk.main.locals[0].captured)
  match chunk.main.body[1] {
    @syntax.Stmt::Do(body, _) => {
      assert_eq(body.length(), 2)
      match body[0] {
        @syntax.Stmt::LocalDecl(
          names,
          [@syntax.Expr::Var(@syntax.VariableRef::Local(0), _)],
          _,
        ) => {
          assert_eq(names[0].slot, 1)
          assert_true(chunk.main.locals[1].captured)
        }
        _ => panic()
      }
      match body[1] {
        @syntax.Stmt::LocalFunction(_, function_name, proto, _) => {
          assert_eq(function_name, "f")
          assert_eq(proto.upvalues.length(), 1)
          match proto.upvalues[0].source {
            @syntax.UpvalueSource::LocalSlot(1) => ()
            _ => panic()
          }
        }
        _ => panic()
      }
    }
    _ => panic()
  }
  assert_false(chunk.main.locals[0].captured)
}

///|
test "method definitions add self parameter" {
  let chunk = @syntax.parse_text(
    "function a.b:run(x) return self.run, x end", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::FunctionStmt(_, proto, _) => {
      assert_eq(proto.parameter_count, 2)
      assert_eq(proto.locals[0].name, "self")
      assert_eq(proto.locals[1].name, "x")
    }
    _ => panic()
  }
}

///|
test "suffix call forms and method calls" {
  let chunk = @syntax.parse_text(
    "return require 'module', Set { 'item' }, object:run(1)", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) => {
      match values[0] {
        @syntax.Expr::Call(_, _, _, _) => ()
        _ => panic()
      }
      match values[1] {
        @syntax.Expr::Call(_, _, _, _) => ()
        _ => panic()
      }
      match values[2] {
        @syntax.Expr::MethodCall(_, "run", _, _, _) => ()
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "long strings and comments" {
  let chunk = @syntax.parse_text(
    "--[==[ ignored\ntext ]==]\nreturn [=[line\ntext]=]", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::String(bytes, _) =>
          assert_eq(@utf8.decode(bytes), "line\ntext")
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "local environment resolves globals through indexing" {
  let chunk = @syntax.parse_text("local _ENV = env\nreturn setting", "=case")
  match chunk.main.body[1] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::Index(
          @syntax.Expr::Var(@syntax.VariableRef::Local(0), _),
          @syntax.Expr::String(_, _),
          _,
        ) => ()
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "default environment is an explicit chunk upvalue" {
  let chunk = @syntax.parse_text("return _ENV", "=case")
  assert_eq(chunk.main.upvalues.length(), 1)
  assert_eq(chunk.main.upvalues[0].name, "_ENV")
  assert_true(
    chunk.main.upvalues[0].source is @syntax.UpvalueSource::Environment,
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(
      [@syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _)],
      _,
    ) => ()
    _ => panic()
  }
}

///|
test "default environment upvalue is relayed to nested functions" {
  let chunk = @syntax.parse_text("return function() return _ENV end", "=case")
  match chunk.main.body[0] {
    @syntax.Stmt::Return([@syntax.Expr::Function(proto, _)], _) => {
      assert_eq(proto.upvalues.length(), 1)
      assert_eq(proto.upvalues[0].name, "_ENV")
      assert_true(
        proto.upvalues[0].source is @syntax.UpvalueSource::ParentUpvalue(0),
      )
      match proto.body[0] {
        @syntax.Stmt::Return(
          [@syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _)],
          _,
        ) => ()
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "table fields retain their source form" {
  let chunk = @syntax.parse_text("return { 1, name = 2, [key] = 3 }", "=case")
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::Table(fields, _) => {
          match fields[0] {
            @syntax.TableField::ArrayField(_) => ()
            _ => panic()
          }
          match fields[1] {
            @syntax.TableField::NamedField("name", _, _) => ()
            _ => panic()
          }
          match fields[2] {
            @syntax.TableField::KeyField(_, _, _) => ()
            _ => panic()
          }
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "computed table fields retain the write line after long string newline" {
  let first = @syntax.parse_text("return { [nil] = [[x]]\n\n}", "=case")
  let second = @syntax.parse_text("return { [nil] = [[\nx]]\n}", "=case")
  match (first.main.body[0], second.main.body[0]) {
    (
      @syntax.Stmt::Return([@syntax.Expr::Table(first_fields, _)], _),
      @syntax.Stmt::Return([@syntax.Expr::Table(second_fields, _)], _),
    ) =>
      match (first_fields[0], second_fields[0]) {
        (
          @syntax.TableField::KeyField(_, _, first_write_line),
          @syntax.TableField::KeyField(_, _, second_write_line),
        ) => {
          assert_eq(first_write_line, 1)
          assert_eq(second_write_line, 2)
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "concat token after integer" {
  let chunk = @syntax.parse_text("return 1 .. 2", "=case")
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::Binary(@syntax.BinaryOp::Concat, _, _, _) => ()
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "local attributes are stored" {
  let chunk = @syntax.parse_text(
    "local fixed <const> = 1\nlocal resource <close> = make()", "=case",
  )
  assert_true(chunk.main.locals[0].attribute is @syntax.LocalAttribute::Const)
  assert_true(chunk.main.locals[1].attribute is @syntax.LocalAttribute::Close)
}

///|
test "goto resolves forward and backward labels" {
  let chunk = @syntax.parse_text(
    "goto later\n::again::\ngoto again\n::later::", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Goto("later", _, target, _, _, _) => assert_eq(target, 3)
    _ => panic()
  }
  match chunk.main.body[2] {
    @syntax.Stmt::Goto("again", _, target, _, _, _) => assert_eq(target, 1)
    _ => panic()
  }
}

///|
test "loop body trailing continue label resolves its goto target" {
  let chunk = @syntax.parse_text(
    "for i=1,3 do goto continue local x=i ::continue:: end", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::NumericFor(_, _, _, _, _, body, _, _) =>
      match (body[0], body[2]) {
        (
          @syntax.Stmt::Goto("continue", _, goto_target, _, _, _),
          @syntax.Stmt::Label("continue", _, label_target, _, _, label_id),
        ) => {
          assert_eq(goto_target, label_id)
          assert_eq(label_target, label_id)
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "goto cannot enter the scope of a local" {
  let message = try {
    ignore(
      @syntax.parse_text(
        "do local x goto l1; local y ::l1:: print(y) end", "=input",
      ),
    )
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(
    message, "input:1: <goto l1> at line 1 jumps into the scope of local 'y'",
  )
}

///|
test "nested gotos see outer labels and not labels in a child block" {
  ignore(@syntax.parse_text("do goto finish end ::finish::", "=case"))
  let message = try {
    ignore(@syntax.parse_text("do ::inner:: end goto inner", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:1: no visible label 'inner' for <goto> at line 1")
}

///|
test "three level upvalues point to the immediate parent closure" {
  let chunk = @syntax.parse_text(
    "local value=1\nlocal function a() local function b() return function() return value end end end",
    "=case",
  )
  match chunk.main.body[1] {
    @syntax.Stmt::LocalFunction(_, "a", a, _) => {
      assert_true(chunk.main.locals[0].captured)
      match a.body[0] {
        @syntax.Stmt::LocalFunction(_, "b", b, _) => {
          match b.upvalues[0].source {
            @syntax.UpvalueSource::ParentUpvalue(0) => ()
            _ => panic()
          }
          match b.body[0] {
            @syntax.Stmt::Return(values, _) =>
              match values[0] {
                @syntax.Expr::Function(inner, _) =>
                  match inner.upvalues[0].source {
                    @syntax.UpvalueSource::ParentUpvalue(0) => ()
                    _ => panic()
                  }
                _ => panic()
              }
            _ => panic()
          }
        }
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "function expression initializer does not bind its local recursively" {
  let chunk = @syntax.parse_text(
    "local f = function() return f end\nlocal function g() return g end", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::LocalDecl(_, [@syntax.Expr::Function(proto, _)], _) => {
      assert_eq(proto.upvalues.length(), 1)
      match proto.body[0] {
        @syntax.Stmt::Return(
          [
            @syntax.Expr::Index(
              @syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _),
              @syntax.Expr::String(name, _),
              _,
            ),
          ],
          _,
        ) => assert_eq(@utf8.decode(name), "f")
        _ => panic()
      }
    }
    _ => panic()
  }
  match chunk.main.body[1] {
    @syntax.Stmt::LocalFunction(_, "g", proto, _) => {
      assert_eq(proto.upvalues.length(), 1)
      match proto.body[0] {
        @syntax.Stmt::Return(
          [@syntax.Expr::Var(@syntax.VariableRef::Upvalue(0), _)],
          _,
        ) => ()
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "loop variables are marked captured by closures" {
  let chunk = @syntax.parse_text(
    "for i=1,3 do local function value() return i end end", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::NumericFor(slot, _, _, _, _, body, _, _) => {
      assert_true(chunk.main.locals[slot].captured)
      match body[0] {
        @syntax.Stmt::LocalFunction(_, _, proto, _) => {
          assert_eq(proto.upvalues.length(), 1)
          match proto.upvalues[0].source {
            @syntax.UpvalueSource::LocalSlot(0) => ()
            _ => panic()
          }
        }
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "source bytes allow arbitrary bytes in quoted strings" {
  let source = Bytes::from_array([
    b'r',
    b'e',
    b't',
    b'u',
    b'r',
    b'n',
    b' ',
    b'\'',
    (255).to_byte(),
    b'\'',
  ])
  let chunk = @syntax.parse(source, "=case")
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::String(bytes, _) => {
          assert_eq(bytes.length(), 1)
          assert_eq(bytes[0], (255).to_byte())
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "compile time loop and goto checks" {
  let break_message = try {
    ignore(@syntax.parse_text("break", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(break_message, "input:1: break outside loop at line 1")
  let goto_message = try {
    ignore(@syntax.parse_text("goto missing", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(
    goto_message, "input:1: no visible label 'missing' for <goto> at line 1",
  )
}

///|
test "string escapes produce byte sequences" {
  let chunk = @syntax.parse_text(
    "return 'A\\x42\\065\\n\\u{1f600}', '😀'", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::String(bytes, _) => {
          assert_eq(bytes[0], b'A')
          assert_eq(bytes[1], b'B')
          assert_eq(bytes[2], b'A')
          assert_eq(bytes[3], b'\n')
          assert_eq(@utf8.decode(bytes[4:]), "😀")
          match values[1] {
            @syntax.Expr::String(emoji, _) =>
              assert_eq(@utf8.decode(emoji), "😀")
            _ => panic()
          }
        }
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "invalid string escape reports syntax error" {
  let message = try {
    ignore(@syntax.parse_text("return '\\q'", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:1: invalid escape sequence near ''\\q'")
}

///|
test "escape errors keep the source excerpt" {
  let decimal = try {
    ignore(@syntax.parse_text("x = '\\300'", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(decimal, "input:1: decimal escape too large near ''\\300''")
  let hexadecimal = try {
    ignore(@syntax.parse_text("x = '\\xZZ'", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(hexadecimal, "input:1: hexadecimal digit expected near ''\\xZ'")
  let unicode = try {
    ignore(@syntax.parse_text("x = '\\u{110000000}'", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(unicode, "input:1: UTF-8 value too large near ''\\u{110000000'")
}

///|
test "const reassignment is rejected" {
  let message = try {
    ignore(@syntax.parse_text("local fixed <const> = 1\nfixed = 2", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:2: attempt to assign to const variable 'fixed'")
}

///|
test "active local variable limit" {
  let mut source = ""
  for _ in 0..<201 {
    source += "local value = 1\n"
  }
  let message = try {
    ignore(@syntax.parse_text(source, "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_true(message.contains("too many local variables"))
}

///|
test "long comment updates following source line" {
  let message = try {
    ignore(@syntax.parse_text("--[[ first\nsecond ]]\ngoto absent", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:3: no visible label 'absent' for <goto> at line 3")
}

///|
test "unexpected token errors use chunk and line prefixes" {
  let equals = try {
    ignore(@syntax.parse_text("x = = 1", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(equals, "input:1: unexpected symbol near '='")
  let eof = try {
    ignore(@syntax.parse_text("x = 1 + ", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(eof, "input:1: unexpected symbol near <eof>")
  let comma = try {
    ignore(@syntax.parse_text("for i = 1 do end", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(comma, "input:1: ',' expected near 'do'")
}

///|
test "reference syntax errors for unfinished blocks and literals" {
  let cases = [
    ("return return", "input:1: unexpected symbol near 'return'"),
    ("x = 'abc", "input:1: unfinished string near <eof>"),
    ("x = \"abc\ndef\"", "input:1: unfinished string near '\"abc'"),
    ("for i=1 do end", "input:1: ',' expected near 'do'"),
    (
      "function f()\n if x then\nend", "input:3: 'end' expected (to close 'function' at line 1) near <eof>",
    ),
    (
      "x = [[abc", "input:1: unfinished long string (starting at line 1) near <eof>",
    ),
    (
      "--[[ unfinished", "input:1: unfinished long comment (starting at line 1) near <eof>",
    ),
    ("a.b:c = 1", "input:1: function arguments expected near '='"),
  ]
  for (source, expected) in cases {
    let message = try {
      ignore(@syntax.parse_text(source, "=input"))
      ""
    } catch {
      @syntax.SyntaxError(message) => message
    }
    assert_eq(message, expected)
  }
}

///|
test "expected token diagnostics use the current token line" {
  let cases = [
    ("if x do end", "input:1: 'then' expected near 'do'"),
    ("local = 1", "input:1: <name> expected near '='"),
    ("return {1", "input:1: '}' expected near <eof>"),
    (
      "return f(\n 1", "input:2: ')' expected (to close '(' at line 1) near <eof>",
    ),
    ("return a[\n 1", "input:2: ']' expected near <eof>"),
    ("return { name =\n }", "input:2: unexpected symbol near '}'"),
    ("return 1 +\n 2 *\n", "input:3: unexpected symbol near <eof>"),
  ]
  for (source, expected) in cases {
    let message = try {
      ignore(@syntax.parse_text(source, "=input"))
      ""
    } catch {
      @syntax.SyntaxError(message) => message
    }
    assert_eq(message, expected)
  }
}

///|
test "non ASCII source bytes are rejected without decoding the chunk" {
  let prefix = @utf8.encode("return ")
  let source_bytes : Array[Byte] = []
  for byte in prefix {
    source_bytes.push(byte)
  }
  source_bytes.push((255).to_byte())
  let source = Bytes::from_array(source_bytes)
  let message = try {
    ignore(@syntax.parse(source, "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:1: unexpected symbol near '<\\255>'")
}

///|
test "deep expression nesting reports a syntax error instead of overflowing" {
  let source = "return " + "(".repeat(100000) + "1" + ")".repeat(100000)
  let message = try {
    ignore(@syntax.parse_text(source, "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_true(message.contains("syntax nesting too deep"))
}

///|
test "repeated labels in a function are rejected" {
  let message = try {
    ignore(@syntax.parse_text("::again:: ::again::", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_eq(message, "input:1: label 'again' already defined on line 1")
}

///|
test "multiline call nodes keep primary expression line" {
  let chunk = @syntax.parse_text(
    "local fn = function() end\nreturn fn\n  (1)", "=case",
  )
  match chunk.main.body[1] {
    @syntax.Stmt::Return(values, _) =>
      match values[0] {
        @syntax.Expr::Call(_, _, 2, _) => ()
        _ => panic()
      }
    _ => panic()
  }
}

///|
test "multiline binary and table nodes retain their source lines" {
  let chunk = @syntax.parse_text(
    "return 1\n + 2, {\n name = build(\n  3) }", "=case",
  )
  match chunk.main.body[0] {
    @syntax.Stmt::Return(values, _) => {
      match values[0] {
        @syntax.Expr::Binary(@syntax.BinaryOp::Add, _, _, 2) => ()
        _ => panic()
      }
      match values[1] {
        @syntax.Expr::Table(fields, 2) =>
          match fields[0] {
            @syntax.TableField::NamedField(
              "name",
              _,
              @syntax.Expr::Call(_, _, 3, _),
            ) => ()
            _ => panic()
          }
        _ => panic()
      }
    }
    _ => panic()
  }
}

///|
test "number parser accepts a byte-level syntax table" {
  let valid = [
    "0", "00", "1", "+1", "-1", " 12 ", "\t12\r\n", "9223372036854775807", "9223372036854775808",
    "-9223372036854775808", "-9223372036854775809", "0xffffffffffffffff", "0x7fffffffffffffff",
    "0x8000000000000000", "0x123456789abcdef0123456789abcdef0", "0XFF", ".5", "5.",
    "1.0", "1e0", "1e2", "1E-2", "1.25e+2", "1e308", "1e309", "1e-324", "1e-325",
    "0.0", "00.5", "0x.1", "0xA.8p0", "0x1.8p3", "0x1p0", "0x1p-1", "0x8", "0x.8",
    "0x.8p1", "0x1.", "0x1p1024", "0x1p-1075", "0x100000000000008p0", "0x100000000000018p0",
    "0x00000000000000000000000000000001", "0x0000000000000000000000000000001p-4",
    "92233720368547758070", "18446744073709551615", "-0", "+0.0", "0e9999", "1e+0002",
    "0x1.00000000000008p0", "1.7976931348623157e308", "5e-324", "2.2250738585072014e-308",
    "999999999999999999999999999999999999999999999999999999999999e-60", "0x1fffffffffffffp971",
    "0x1fffffffffffffp-1023", "0x.0001p4", "0x10.01p-2", "0xABCDEFabcdefp12",
  ]
  for text in valid {
    match @syntax.parse_number(@utf8.encode(text)) {
      Some(_) => ()
      None => fail("number rejected: \{text}")
    }
  }
  let invalid = [
    "", " ", "+", "-", "0x", "0X", "0x.p2", "0xg", "0x1p", "0x1p+", "0x1p-", "0x1.2.3p0",
    "1e", "1e+", "1e-", "1 2", "inf", "-inf", "nan", "NaN", "infinity", "12tail",
    "1_0", "--1", "++1", ".", "e1", "0x1g", "0x1p1tail",
  ]
  for text in invalid {
    assert_true(@syntax.parse_number(@utf8.encode(text)) is None)
  }
}

///|
test "hexadecimal floats preserve rounding and exponent boundaries" {
  let cases = [
    ("0x1.8p3", 12.0),
    ("0xA.8p0", 10.5),
    ("0x.8", 0.5),
    ("0x.8p1", 1.0),
    ("0x1p-1", 0.5),
    ("0x1.00000000000008p0", 1.0),
    ("0x1.00000000000018p0", 1.0000000000000004),
    ("0x1p-1075", 0.0),
  ]
  for (text, expected) in cases {
    match @syntax.parse_number(@utf8.encode(text)) {
      Some(@syntax.Number::Float(value)) => assert_eq(value, expected)
      _ => fail("hex float rejected: \\{text}")
    }
  }
  match @syntax.parse_number(@utf8.encode("0x1p1024")) {
    Some(@syntax.Number::Float(value)) => assert_eq(value, @double.infinity)
    _ => panic()
  }
}

///|
test "escaped line break and z whitespace update line tracking" {
  let escaped = try {
    ignore(@syntax.parse_text("return 'a\\\nb'\ngoto missing", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_true(escaped.has_prefix("input:3:"))
  let whitespace = try {
    ignore(@syntax.parse_text("return 'a\\z \n  b'\ngoto missing", "=input"))
    ""
  } catch {
    @syntax.SyntaxError(message) => message
  }
  assert_true(whitespace.has_prefix("input:3:"))
}
