// Ported from Lua 5.4.7 (MIT): lua/src/lparser.c, lua/src/lparser.h, lua/doc/manual.html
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
priv struct JumpLabel {
  name : String
  id : Int32
  line : Int32
  scope : Array[Int32]
  path : Array[Int32]
}

///|
priv struct PendingGoto {
  name : String
  line : Int32
  id : Int32
  scope : Array[Int32]
  path : Array[Int32]
}

///|
priv struct Parser {
  stream : TokenStream
  mut depth : Int32
  start_line : Int32
  mut is_vararg : Bool
  display : String
  locals : Array[LocalInfo]
  mut visible_locals : Array[LocalInfo]
  parent : Parser?
  upvalues : Array[UpvalueInfo]
  upvalue_attributes : Array[LocalAttribute]
  mut uses_environment : Bool
  labels : Array[JumpLabel]
  pending : Array[PendingGoto]
  jump_targets : Map[Int32, Int32]
  mut next_label : Int32
  mut hidden_locals : Int32
  block_path : Array[Int32]
  mut block_id : Int32
  loop_targets : Array[Int32]
  mut last_token_line : Int32
}

///|
priv struct TokenStream {
  lexer : Lexer
  mut token : Token
  mut ahead : Token?
}

///|
fn Parser::current(self : Parser) -> Token {
  self.stream.token
}

///|
fn Parser::intern_string(self : Parser, value : Bytes) -> Bytes {
  self.stream.lexer.intern_string(value)
}

///|
fn Parser::lookahead(self : Parser) -> Token raise SyntaxError {
  match self.stream.ahead {
    Some(token) => token
    None => {
      let token = self.stream.lexer.next_token()
      self.stream.ahead = Some(token)
      token
    }
  }
}

///|
fn Parser::take(self : Parser) -> Token raise SyntaxError {
  let token = self.current()
  self.stream.token = self.lookahead()
  self.stream.ahead = None
  self.last_token_line = token.end_line
  token
}

///|
fn Parser::at(self : Parser, text : String) -> Bool {
  let token = self.current()
  token.value is Plain && token.kind != "name" && token.text == text
}

///|
fn Parser::accept(self : Parser, text : String) -> Bool raise SyntaxError {
  if self.at(text) {
    ignore(self.take())
    true
  } else {
    false
  }
}

///|
fn Parser::unexpected(self : Parser) -> SyntaxError {
  let token = self.current()
  syntax_error(
    self.display,
    token.end_line,
    "unexpected symbol near \{token_near(token)}",
  )
}

///|
fn Parser::expect_match(
  self : Parser,
  close : String,
  open : String,
  line : Int32,
) -> Unit raise SyntaxError {
  if !self.accept(close) {
    let token = self.current()
    let clause = if line == token.end_line {
      ""
    } else {
      " (to close '\{open}' at line \{line})"
    }
    raise syntax_error(
      self.display,
      token.end_line,
      "'\{close}' expected\{clause} near \{token_near(token)}",
    )
  }
}

///|
fn Parser::name(self : Parser) -> Token raise SyntaxError {
  let token = self.current()
  if token.kind != "name" {
    raise syntax_error(
      self.display,
      token.end_line,
      "<name> expected near \{token_near(token)}",
    )
  }
  self.take()
}

///|
fn Parser::expect(self : Parser, text : String) -> Unit raise SyntaxError {
  if !self.accept(text) {
    let token = self.current()
    raise syntax_error(
      self.display,
      token.end_line,
      "'\{text}' expected near \{token_near(token)}",
    )
  }
}

///|
fn Parser::find_local(self : Parser, name : String) -> Int32? {
  let mut index = self.visible_locals.length() - 1
  while index >= 0 {
    if self.visible_locals[index].name == name {
      return Some(self.visible_locals[index].slot)
    }
    index -= 1
  }
  None
}

///|
fn Parser::limit_error(
  self : Parser,
  what : String,
  limit : Int32,
) -> SyntaxError {
  let token = self.current()
  let context = if self.start_line == 0 {
    "main function"
  } else {
    "function at line \{self.start_line}"
  }
  syntax_error(
    self.display,
    token.end_line,
    "too many \{what} (limit is \{limit}) in \{context} near \{token_near(token)}",
  )
}

///|
fn Parser::check_local_limit(
  self : Parser,
  added : Int32,
) -> Unit raise SyntaxError {
  if self.visible_locals.length() + self.hidden_locals + added > 200 {
    raise self.limit_error("local variables", 200)
  }
}

///|
fn Parser::find_upvalue(
  self : Parser,
  name : String,
) -> Int32? raise SyntaxError {
  for index, upvalue in self.upvalues {
    if upvalue.name == name {
      return Some(index)
    }
  }
  let parent = match self.parent {
    Some(parent) => parent
    None => return None
  }
  let (source, attribute) = match parent.find_local(name) {
    Some(slot) => {
      let local_info = parent.locals[slot]
      local_info.captured = true
      (UpvalueSource::LocalSlot(slot), local_info.attribute)
    }
    None =>
      match parent.find_upvalue(name) {
        Some(index) =>
          (
            UpvalueSource::ParentUpvalue(index),
            parent.upvalue_attributes[index],
          )
        None => return None
      }
  }
  self.check_upvalue_limit()
  self.upvalues.push({ name, source, })
  self.upvalue_attributes.push(attribute)
  Some(self.upvalues.length() - 1)
}

///|
fn Parser::check_upvalue_limit(self : Parser) -> Unit raise SyntaxError {
  if self.upvalues.length() >= 255 {
    raise self.limit_error("upvalues", 255)
  }
}

///|
fn Parser::use_environment(self : Parser) -> Unit raise SyntaxError {
  if self.uses_environment {
    return
  }
  self.check_upvalue_limit()
  let source = match self.parent {
    Some(parent) => {
      parent.use_environment()
      match parent.find_upvalue("_ENV") {
        Some(index) => UpvalueSource::ParentUpvalue(index)
        None => UpvalueSource::Environment
      }
    }
    None => UpvalueSource::Environment
  }
  self.upvalues.push({ name: "_ENV", source, })
  self.upvalue_attributes.push(LocalAttribute::Ordinary)
  self.uses_environment = true
}

///|
fn Parser::expression(
  self : Parser,
  min_precedence : Int32,
  depth : Int32,
) -> Expr raise SyntaxError {
  self.enter_nesting()
  let first = self.current()
  let mut left = match first.value {
    Numeral(number) => {
      ignore(self.take())
      Expr::Number(number, first.line)
    }
    Quoted(bytes) => {
      ignore(self.take())
      Expr::String(bytes, first.line)
    }
    Plain =>
      match first.text {
        "nil" => {
          ignore(self.take())
          Expr::Nil(first.line)
        }
        "true" => {
          ignore(self.take())
          Expr::Boolean(true, first.line)
        }
        "false" => {
          ignore(self.take())
          Expr::Boolean(false, first.line)
        }
        "..." => {
          if !self.is_vararg {
            raise syntax_error(
              self.display,
              first.end_line,
              "cannot use '...' outside a vararg function near '...'",
            )
          }
          ignore(self.take())
          Expr::Vararg(first.line)
        }
        "not" | "#" | "-" | "~" => {
          ignore(self.take())
          let op = match first.text {
            "not" => UnaryOp::Not
            "#" => UnaryOp::Length
            "-" => UnaryOp::Negate
            _ => UnaryOp::BitNot
          }
          Expr::Unary(op, self.expression(11, depth + 1), first.line)
        }
        "function" => {
          ignore(self.take())
          Expr::Function(self.function_body(first.line, false), first.line)
        }
        "{" => {
          ignore(self.take())
          self.table(first.line, depth + 1)
        }
        _ => self.primary(depth + 1)
      }
  }
  while true {
    let operator = self.current()
    let (op, precedence, right_associative) = binary_operator(operator.text)
    if !(operator.value is Plain) || precedence < min_precedence {
      break
    }
    ignore(self.take())
    let next_precedence = if right_associative {
      precedence
    } else {
      precedence + 1
    }
    let right = self.expression(next_precedence, depth + 1)
    left = Expr::Binary(op, left, right, operator.line)
  }
  self.depth -= 1
  left
}

///|
fn Parser::resolve_name(
  self : Parser,
  name : String,
  line : Int32,
) -> Expr raise SyntaxError {
  if name == "_ENV" {
    match self.find_local(name) {
      Some(slot) => return Expr::Var(VariableRef::Local(slot), line)
      None =>
        match self.find_upvalue(name) {
          Some(index) => return Expr::Var(VariableRef::Upvalue(index), line)
          None => {
            self.use_environment()
            return Expr::Var(VariableRef::Upvalue(0), line)
          }
        }
    }
  }
  match self.find_local(name) {
    Some(slot) => Expr::Var(VariableRef::Local(slot), line)
    None =>
      match self.find_upvalue(name) {
        Some(index) => Expr::Var(VariableRef::Upvalue(index), line)
        None => {
          let local_env = self.find_local("_ENV")
          match local_env {
            Some(slot) =>
              Expr::Index(
                Expr::Var(VariableRef::Local(slot), line),
                Expr::String(self.intern_string(@utf8.encode(name)), line),
                line,
              )
            None => {
              let upvalue_env = self.find_upvalue("_ENV")
              match upvalue_env {
                Some(index) =>
                  Expr::Index(
                    Expr::Var(VariableRef::Upvalue(index), line),
                    Expr::String(self.intern_string(@utf8.encode(name)), line),
                    line,
                  )
                None => {
                  self.use_environment()
                  Expr::Var(
                    VariableRef::Global(
                      name,
                      self.intern_string(@utf8.encode(name)),
                    ),
                    line,
                  )
                }
              }
            }
          }
        }
      }
  }
}

///|
fn Parser::enter_nesting(self : Parser) -> Unit raise SyntaxError {
  if self.depth >= 190 {
    raise syntax_error(
      self.display,
      self.current().end_line,
      "syntax nesting too deep",
    )
  }
  self.depth += 1
}

///|
fn Parser::primary(self : Parser, depth : Int32) -> Expr raise SyntaxError {
  let token = self.current()
  let base = if self.accept("(") {
    let value = self.expression(0, depth + 1)
    self.expect_match(")", "(", token.line)
    Expr::Paren(value, token.line)
  } else if token.kind == "name" {
    ignore(self.take())
    self.resolve_name(token.text, token.line)
  } else {
    raise self.unexpected()
  }
  self.suffix(base, depth)
}

///|
fn Parser::arguments(
  self : Parser,
  depth : Int32,
) -> Array[Expr] raise SyntaxError {
  let token = self.current()
  if self.accept("(") {
    let arguments : Array[Expr] = []
    if !self.at(")") {
      arguments.push(self.expression(0, depth + 1))
      while self.accept(",") {
        arguments.push(self.expression(0, depth + 1))
      }
    }
    self.expect_match(")", "(", token.line)
    arguments
  } else if self.accept("{") {
    [self.table(token.line, depth + 1)]
  } else if token.value is Quoted(bytes) {
    ignore(self.take())
    [Expr::String(bytes, token.line)]
  } else {
    raise syntax_error(
      self.display,
      token.end_line,
      "function arguments expected near \{token_near(token)}",
    )
  }
}

///|
fn Parser::suffix(
  self : Parser,
  base : Expr,
  depth : Int32,
) -> Expr raise SyntaxError {
  let mut value = base
  let primary_line = expression_line(base)
  while true {
    let token = self.current()
    if self.accept(".") {
      let key = self.name()
      value = Expr::Index(
        value,
        Expr::String(self.intern_string(@utf8.encode(key.text)), token.line),
        token.line,
      )
    } else if self.accept("[") {
      let key = self.expression(0, depth + 1)
      self.expect("]")
      value = Expr::Index(value, key, token.line)
    } else if self.accept(":") {
      let name = self.name()
      value = Expr::MethodCall(
        value,
        name.text,
        self.intern_string(@utf8.encode(name.text)),
        self.arguments(depth),
        primary_line,
      )
    } else if self.at("(") || self.at("{") || token.value is Quoted(_) {
      value = Expr::Call(
        value,
        self.arguments(depth),
        primary_line,
        value.variable_name(self.locals, self.upvalues),
      )
    } else {
      break
    }
  }
  value
}

///|
fn expression_line(expression : Expr) -> Int32 {
  match expression {
    Expr::Nil(line)
    | Expr::Boolean(_, line)
    | Expr::Number(_, line)
    | Expr::String(_, line)
    | Expr::Var(_, line)
    | Expr::Vararg(line)
    | Expr::Paren(_, line)
    | Expr::Unary(_, _, line)
    | Expr::Binary(_, _, _, line)
    | Expr::Index(_, _, line)
    | Expr::Call(_, _, line, _)
    | Expr::MethodCall(_, _, _, _, line)
    | Expr::Function(_, line)
    | Expr::Table(_, line) => line
  }
}

///|
fn Parser::table(
  self : Parser,
  line : Int32,
  depth : Int32,
) -> Expr raise SyntaxError {
  let fields : Array[TableField] = []
  while !self.at("}") {
    if self.accept("[") {
      let key = self.expression(0, depth + 1)
      self.expect("]")
      self.expect("=")
      let value = self.expression(0, depth + 1)
      fields.push(TableField::KeyField(key, value, self.last_token_line))
    } else if self.current().kind == "name" &&
      self.lookahead() is { kind: "symbol", text: "=", .. } {
      let name = self.take()
      self.expect("=")
      fields.push(
        TableField::NamedField(
          name.text,
          self.intern_string(@utf8.encode(name.text)),
          self.expression(0, depth + 1),
        ),
      )
    } else {
      fields.push(TableField::ArrayField(self.expression(0, depth + 1)))
    }
    if !self.accept(",") && !self.accept(";") {
      break
    }
  }
  self.expect_match("}", "{", line)
  Expr::Table(fields, line)
}

///|
fn Parser::statement(self : Parser) -> Stmt raise SyntaxError {
  self.enter_nesting()
  let first = self.current()
  let statement = if self.accept(";") {
    Stmt::Empty(first.line)
  } else if self.accept("return") {
    let values : Array[Expr] = []
    if !self.block_follow(true) && !self.at(";") {
      values.push(self.expression(0, 0))
      while self.accept(",") {
        values.push(self.expression(0, 0))
      }
    }
    ignore(self.accept(";"))
    Stmt::Return(values, first.line)
  } else if self.accept("function") {
    let name = self.name()
    let mut target = self.resolve_name(name.text, name.line)
    while self.at(".") {
      let dot = self.take()
      let field = self.name()
      target = Expr::Index(
        target,
        Expr::String(self.intern_string(@utf8.encode(field.text)), field.line),
        dot.line,
      )
    }
    let has_self = if self.at(":") {
      let colon = self.take()
      let method_name = self.name()
      target = Expr::Index(
        target,
        Expr::String(
          self.intern_string(@utf8.encode(method_name.text)),
          method_name.line,
        ),
        colon.line,
      )
      true
    } else {
      false
    }
    let proto = self.function_body(first.line, has_self)
    self.check_assignable(target)
    Stmt::FunctionStmt(target, proto, first.line)
  } else if self.accept("local") {
    if self.accept("function") {
      let name = self.name()
      let local_info = LocalInfo::{
        name: name.text,
        slot: self.locals.length(),
        attribute: LocalAttribute::Ordinary,
        captured: false,
      }
      self.check_local_limit(1)
      self.locals.push(local_info)
      self.visible_locals.push(local_info)
      let proto = self.function_body(self.current().line, false)
      Stmt::LocalFunction(local_info.slot, name.text, proto, first.line)
    } else {
      let names : Array[LocalInfo] = []
      let values : Array[Expr] = []
      let mut has_close = false
      while true {
        let name = self.name()
        self.check_local_limit(names.length() + 1)
        let attribute = self.local_attribute()
        if attribute is LocalAttribute::Close {
          if has_close {
            raise syntax_error(
              self.display,
              self.current().end_line,
              "multiple to-be-closed variables in local list",
            )
          }
          has_close = true
        }
        names.push({
          name: name.text,
          slot: self.locals.length() + names.length(),
          attribute,
          captured: false,
        })
        if !self.accept(",") {
          break
        }
      }
      if self.accept("=") {
        values.push(self.expression(0, 0))
        while self.accept(",") {
          values.push(self.expression(0, 0))
        }
      }
      for local_info in names {
        self.locals.push(local_info)
        self.visible_locals.push(local_info)
      }
      Stmt::LocalDecl(names, values, first.line)
    }
  } else if self.accept("do") {
    let visible_count = self.visible_locals.length()
    let body = self.block()
    self.expect_match("end", "do", first.line)
    self.visible_locals = self.visible_locals[:visible_count].to_owned()
    Stmt::Do(body, first.line)
  } else if self.accept("if") {
    let branches : Array[(Expr, Array[Stmt])] = []
    let condition = self.expression(0, 0)
    self.expect("then")
    let visible_count = self.visible_locals.length()
    branches.push((condition, self.block()))
    self.visible_locals = self.visible_locals[:visible_count].to_owned()
    while self.accept("elseif") {
      let next_condition = self.expression(0, 0)
      self.expect("then")
      let branch_visible_count = self.visible_locals.length()
      branches.push((next_condition, self.block()))
      self.visible_locals = self.visible_locals[:branch_visible_count].to_owned()
    }
    let else_body : Array[Stmt] = []
    if self.accept("else") {
      let else_visible_count = self.visible_locals.length()
      let statements = self.block()
      for statement in statements {
        else_body.push(statement)
      }
      self.visible_locals = self.visible_locals[:else_visible_count].to_owned()
    }
    self.expect_match("end", "if", first.line)
    Stmt::If(branches, else_body, first.line)
  } else if self.accept("while") {
    let condition = self.expression(0, 0)
    self.expect("do")
    let target = self.next_label
    self.next_label += 1
    self.loop_targets.push(target)
    let visible_count = self.visible_locals.length()
    let body = self.block()
    ignore(self.loop_targets.pop())
    self.visible_locals = self.visible_locals[:visible_count].to_owned()
    self.expect_match("end", "while", first.line)
    Stmt::While(condition, body, first.line, target)
  } else if self.accept("repeat") {
    let target = self.next_label
    self.next_label += 1
    self.loop_targets.push(target)
    let visible_count = self.visible_locals.length()
    let body = self.block()
    self.expect_match("until", "repeat", first.line)
    let condition = self.expression(0, 0)
    ignore(self.loop_targets.pop())
    self.visible_locals = self.visible_locals[:visible_count].to_owned()
    Stmt::Repeat(body, condition, first.line, target)
  } else if self.accept("for") {
    let first_name = self.name()
    if self.at("=") {
      self.check_local_limit(4)
      ignore(self.take())
      let start = self.expression(0, 0)
      self.expect(",")
      let limit = self.expression(0, 0)
      let step = if self.accept(",") {
        Some(self.expression(0, 0))
      } else {
        None
      }
      self.expect("do")
      let visible_count = self.visible_locals.length()
      let slot = self.locals.length()
      let loop_local = LocalInfo::{
        name: first_name.text,
        slot,
        attribute: LocalAttribute::Ordinary,
        captured: false,
      }
      self.hidden_locals += 3
      self.locals.push(loop_local)
      self.visible_locals.push(loop_local)
      let target = self.next_label
      self.next_label += 1
      self.loop_targets.push(target)
      let body = self.block()
      ignore(self.loop_targets.pop())
      self.visible_locals = self.visible_locals[:visible_count].to_owned()
      self.hidden_locals -= 3
      self.expect_match("end", "for", first.line)
      Stmt::NumericFor(
        slot,
        first_name.text,
        start,
        limit,
        step,
        body,
        first.line,
        target,
      )
    } else {
      if !self.at(",") && !self.at("in") {
        let token = self.current()
        raise syntax_error(
          self.display,
          token.end_line,
          "'=' or 'in' expected near \{token_near(token)}",
        )
      }
      let names : Array[(String, Int32)] = []
      let loop_locals : Array[LocalInfo] = []
      let mut current_name = first_name
      while true {
        self.check_local_limit(names.length() + 5)
        let slot = self.locals.length() + names.length()
        let loop_local = LocalInfo::{
          name: current_name.text,
          slot,
          attribute: LocalAttribute::Ordinary,
          captured: false,
        }
        names.push((current_name.text, slot))
        loop_locals.push(loop_local)
        if !self.accept(",") {
          break
        }
        current_name = self.name()
      }
      self.expect("in")
      let iterators : Array[Expr] = [self.expression(0, 0)]
      while self.accept(",") {
        iterators.push(self.expression(0, 0))
      }
      self.expect("do")
      let visible_count = self.visible_locals.length()
      self.hidden_locals += 4
      for loop_local in loop_locals {
        self.locals.push(loop_local)
        self.visible_locals.push(loop_local)
      }
      let target = self.next_label
      self.next_label += 1
      self.loop_targets.push(target)
      let body = self.block()
      ignore(self.loop_targets.pop())
      self.visible_locals = self.visible_locals[:visible_count].to_owned()
      self.hidden_locals -= 4
      self.expect_match("end", "for", first.line)
      Stmt::GenericFor(names, iterators, body, first.line, target)
    }
  } else if self.accept("break") {
    let target = match self.loop_targets.last() {
      Some(target) => target
      None => {
        self.pending.push({
          name: "break",
          line: first.line,
          id: -1,
          scope: [],
          path: [],
        })
        -1
      }
    }
    Stmt::Break(first.line, target)
  } else if self.accept("goto") {
    let target = self.name()
    let id = self.next_label
    self.next_label += 1
    let scope = visible_slots(self.visible_locals)
    match self.visible_label(target.text) {
      Some(label) => self.jump_targets[id] = label.id
      None =>
        self.pending.push({
          name: target.text,
          line: target.line,
          id,
          scope,
          path: self.block_path.copy(),
        })
    }
    Stmt::Goto(target.text, first.line, -1, scope, self.block_path.copy(), id)
  } else if self.accept("::") {
    let label = self.name()
    self.expect("::")
    let id = self.next_label
    self.next_label += 1
    Stmt::Label(
      label.text,
      first.line,
      id,
      visible_slots(self.visible_locals),
      self.block_path.copy(),
      id,
    )
  } else {
    let targets : Array[Expr] = [self.primary(0)]
    if self.at("=") || self.at(",") {
      self.check_assignable(targets[0])
      let mut has_assignment = self.take().text == "="
      while !has_assignment {
        targets.push(self.primary(0))
        self.check_assignable(targets[targets.length() - 1])
        if self.accept("=") {
          has_assignment = true
        } else if !self.accept(",") {
          raise syntax_error(
            self.display,
            self.current().end_line,
            "'=' expected near \{token_near(self.current())}",
          )
        }
      }
      let values : Array[Expr] = [self.expression(0, 0)]
      while self.accept(",") {
        values.push(self.expression(0, 0))
      }
      Stmt::Assign(targets, values, first.line)
    } else {
      match targets[0] {
        Expr::Call(_, _, _, _) | Expr::MethodCall(_, _, _, _, _) =>
          Stmt::CallStmt(targets[0], first.line)
        _ =>
          raise syntax_error(
            self.display,
            self.current().end_line,
            "syntax error near \{token_near(self.current())}",
          )
      }
    }
  }
  self.depth -= 1
  statement
}

///|
fn Parser::check_assignable(
  self : Parser,
  target : Expr,
) -> Unit raise SyntaxError {
  let token = self.current()
  let (name, attribute) = match target {
    Expr::Var(VariableRef::Local(slot), _) => {
      let info = self.locals[slot]
      (info.name, info.attribute)
    }
    Expr::Var(VariableRef::Upvalue(index), _) =>
      (self.upvalues[index].name, self.upvalue_attributes[index])
    Expr::Var(VariableRef::Global(_, _), _) | Expr::Index(_, _, _) => return
    _ =>
      raise syntax_error(
        self.display,
        token.end_line,
        "syntax error near \{token_near(token)}",
      )
  }
  if !(attribute is LocalAttribute::Ordinary) {
    raise syntax_error(
      self.display,
      token.end_line,
      "attempt to assign to const variable '\{name}'",
    )
  }
}

///|
fn Parser::local_attribute(self : Parser) -> LocalAttribute raise SyntaxError {
  if self.accept("<") {
    let attribute = self.name()
    self.expect(">")
    match attribute.text {
      "const" => LocalAttribute::Const
      "close" => LocalAttribute::Close
      _ =>
        raise syntax_error(
          self.display,
          self.current().end_line,
          "unknown attribute '\{attribute.text}'",
        )
    }
  } else {
    LocalAttribute::Ordinary
  }
}

///|
fn Parser::function_body(
  self : Parser,
  start_line : Int32,
  implicit_self : Bool,
) -> FuncProto raise SyntaxError {
  let child = new_parser(self.stream, self.display, start_line, Some(self))
  child.depth = self.depth
  child.expect("(")
  if implicit_self {
    child.add_parameter("self")
  }
  if !child.at(")") {
    while true {
      if child.accept("...") {
        child.is_vararg = true
        break
      }
      let token = child.current()
      if token.kind != "name" {
        raise syntax_error(
          self.display,
          token.end_line,
          "<name> or '...' expected near \{token_near(token)}",
        )
      }
      child.add_parameter(child.take().text)
      if !child.accept(",") {
        break
      }
    }
  }
  child.expect(")")
  let count = child.locals.length()
  let body = child.block()
  let end_token = child.current()
  child.expect_match("end", "function", start_line)
  child.finish_jumps(body)
  {
    parameter_count: count,
    is_vararg: child.is_vararg,
    start_line,
    end_line: end_token.line,
    locals: child.locals,
    upvalues: child.upvalues,
    body,
  }
}

///|
fn Parser::add_parameter(
  self : Parser,
  name : String,
) -> Unit raise SyntaxError {
  self.check_local_limit(1)
  let local_info = LocalInfo::{
    name,
    slot: self.locals.length(),
    attribute: LocalAttribute::Ordinary,
    captured: false,
  }
  self.locals.push(local_info)
  self.visible_locals.push(local_info)
}

///|
fn Parser::block_follow(self : Parser, with_until : Bool) -> Bool {
  self.at("else") ||
  self.at("elseif") ||
  self.at("end") ||
  self.at("<eof>") ||
  (with_until && self.at("until"))
}

///|
fn Parser::block(self : Parser) -> Array[Stmt] raise SyntaxError {
  let baseline = visible_slots(self.visible_locals)
  self.block_path.push(self.block_id)
  self.block_id += 1
  let body : Array[Stmt] = []
  while !self.block_follow(true) {
    let statement = self.statement()
    let start = body.length()
    body.push(statement)
    match statement {
      Stmt::Return(_, _) => break
      Stmt::Label(_, _, _, _, _, _) => {
        while self.at("::") || self.at(";") {
          body.push(self.statement())
        }
        for index = body.length() - 1; index >= start; index = index - 1 {
          if body[index] is Stmt::Label(name, line, target, scope, path, id) {
            let scope = if self.block_follow(false) { baseline } else { scope }
            self.add_label({ name, id, line, scope, path, })
            body[index] = Stmt::Label(name, line, target, scope, path, id)
          }
        }
      }
      _ => ()
    }
  }
  ignore(self.block_path.pop())
  body
}

///|
fn binary_operator(text : String) -> (BinaryOp, Int32, Bool) {
  match text {
    "or" => (BinaryOp::Or, 1, false)
    "and" => (BinaryOp::And, 2, false)
    "<" => (BinaryOp::Less, 3, false)
    ">" => (BinaryOp::Greater, 3, false)
    "<=" => (BinaryOp::LessEqual, 3, false)
    ">=" => (BinaryOp::GreaterEqual, 3, false)
    "~=" => (BinaryOp::NotEqual, 3, false)
    "==" => (BinaryOp::Equal, 3, false)
    "|" => (BinaryOp::BitOr, 4, false)
    "~" => (BinaryOp::BitXor, 5, false)
    "&" => (BinaryOp::BitAnd, 6, false)
    "<<" => (BinaryOp::ShiftLeft, 7, false)
    ">>" => (BinaryOp::ShiftRight, 7, false)
    ".." => (BinaryOp::Concat, 8, true)
    "+" => (BinaryOp::Add, 9, false)
    "-" => (BinaryOp::Subtract, 9, false)
    "*" => (BinaryOp::Multiply, 10, false)
    "/" => (BinaryOp::Divide, 10, false)
    "//" => (BinaryOp::FloorDivide, 10, false)
    "%" => (BinaryOp::Modulo, 10, false)
    "^" => (BinaryOp::Power, 12, true)
    _ => (BinaryOp::Add, -1, false)
  }
}

///|
fn parse_chunk(source : Bytes, chunkname : String) -> Chunk raise SyntaxError {
  let display = chunk_display_name(chunkname)
  let lexer = Lexer::{ source, display, strings: {}, index: 0, line: 1, }
  if lexer.peek() == 35 {
    lexer.skip_line()
  }
  let stream = TokenStream::{ lexer, token: lexer.next_token(), ahead: None, }
  let parser = new_parser(stream, display, 0, None)
  parser.use_environment()
  parser.is_vararg = true
  let body = parser.block()
  if !parser.at("<eof>") {
    let token = parser.current()
    raise syntax_error(
      display,
      token.end_line,
      "<eof> expected near \{token_near(token)}",
    )
  }
  parser.finish_jumps(body)
  let main = {
    parameter_count: 0,
    is_vararg: true,
    start_line: 1,
    end_line: parser.current().line,
    locals: parser.locals,
    upvalues: parser.upvalues,
    body,
  }
  Chunk::{ main, chunkname, }
}

///|
fn new_parser(
  stream : TokenStream,
  display : String,
  start_line : Int32,
  parent : Parser?,
) -> Parser {
  {
    stream,
    display,
    start_line,
    parent,
    depth: 0,
    is_vararg: false,
    locals: [],
    visible_locals: [],
    upvalues: [],
    upvalue_attributes: [],
    uses_environment: false,
    labels: [],
    pending: [],
    jump_targets: {},
    next_label: 0,
    hidden_locals: 0,
    block_path: [],
    block_id: 0,
    loop_targets: [],
    last_token_line: 1,
  }
}

///|
fn Parser::visible_label(self : Parser, name : String) -> JumpLabel? {
  for label in self.labels {
    if label.name == name && is_path_prefix(label.path, self.block_path) {
      return Some(label)
    }
  }
  None
}

///|
fn Parser::add_label(
  self : Parser,
  label : JumpLabel,
) -> Unit raise SyntaxError {
  let diagnostic_line = self.current().end_line
  if self.visible_label(label.name) is Some(previous) {
    raise syntax_error(
      self.display,
      diagnostic_line,
      "label '\{label.name}' already defined on line \{previous.line}",
    )
  }
  self.labels.push(label)
  for jump in self.pending {
    if jump.name == label.name &&
      is_path_prefix(label.path, jump.path) &&
      self.jump_targets.get(jump.id) is None {
      for slot in label.scope {
        if !contains_slot(jump.scope, slot) {
          let name = self.locals[slot].name
          raise syntax_error(
            self.display,
            diagnostic_line,
            "<goto \{jump.name}> at line \{jump.line} jumps into the scope of local '\{name}'",
          )
        }
      }
      self.jump_targets[jump.id] = label.id
    }
  }
}

///|
fn Parser::finish_jumps(
  self : Parser,
  body : Array[Stmt],
) -> Unit raise SyntaxError {
  for jump in self.pending {
    if self.jump_targets.get(jump.id) is None {
      let description = if jump.id < 0 {
        "break outside loop at line \{jump.line}"
      } else {
        "no visible label '\{jump.name}' for <goto> at line \{jump.line}"
      }
      raise syntax_error(self.display, self.current().end_line, description)
    }
  }
  self.apply_jump_targets(body)
}

///|
fn Parser::apply_jump_targets(self : Parser, body : Array[Stmt]) -> Unit {
  for index, statement in body {
    match statement {
      Stmt::Goto(name, line, _, scope, path, id) =>
        body[index] = Stmt::Goto(
          name,
          line,
          self.jump_targets[id],
          scope,
          path,
          id,
        )
      Stmt::Do(inner, _)
      | Stmt::While(_, inner, _, _)
      | Stmt::Repeat(inner, _, _, _) => self.apply_jump_targets(inner)
      Stmt::If(branches, other, _) => {
        for (_, inner) in branches {
          self.apply_jump_targets(inner)
        }
        self.apply_jump_targets(other)
      }
      Stmt::NumericFor(_, _, _, _, _, inner, _, _)
      | Stmt::GenericFor(_, _, inner, _, _) => self.apply_jump_targets(inner)
      _ => ()
    }
  }
}

///|
fn visible_slots(locals : Array[LocalInfo]) -> Array[Int32] {
  let slots : Array[Int32] = []
  for info in locals {
    slots.push(info.slot)
  }
  slots
}

///|
fn contains_slot(slots : Array[Int32], target : Int32) -> Bool {
  for slot in slots {
    if slot == target {
      return true
    }
  }
  false
}

///|
fn is_path_prefix(prefix : Array[Int32], path : Array[Int32]) -> Bool {
  if prefix.length() > path.length() {
    return false
  }
  for index in 0..<prefix.length() {
    if prefix[index] != path[index] {
      return false
    }
  }
  true
}
