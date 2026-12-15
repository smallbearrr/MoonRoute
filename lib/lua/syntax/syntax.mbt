// Ported from Lua 5.4.7 (MIT): lua/src/llex.c, lua/src/llex.h, lua/src/lparser.c, lua/src/lparser.h, lua/src/lobject.c, lua/src/lctype.c, lua/src/lctype.h, lua/doc/manual.html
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
pub suberror SyntaxError {
  SyntaxError(String)
}

///|
pub(all) enum Number {
  Int(Int64)
  Float(Double)
}

///|
pub(all) enum LocalAttribute {
  Ordinary
  Const
  Close
}

///|
pub(all) struct LocalInfo {
  name : String
  slot : Int32
  attribute : LocalAttribute
  mut captured : Bool
}

///|
pub(all) enum UpvalueSource {
  Environment
  LocalSlot(Int32)
  ParentUpvalue(Int32)
}

///|
pub(all) struct UpvalueInfo {
  name : String
  source : UpvalueSource
}

///|
pub(all) enum UnaryOp {
  Negate
  Not
  Length
  BitNot
}

///|
pub(all) enum BinaryOp {
  Add
  Subtract
  Multiply
  Divide
  FloorDivide
  Modulo
  Power
  Concat
  Equal
  NotEqual
  Less
  LessEqual
  Greater
  GreaterEqual
  And
  Or
  BitAnd
  BitOr
  BitXor
  ShiftLeft
  ShiftRight
}

///|
pub(all) enum VariableRef {
  Local(Int32)
  Upvalue(Int32)
  Global(String, Bytes)
}

///|
pub(all) enum Expr {
  Nil(Int32)
  Boolean(Bool, Int32)
  Number(Number, Int32)
  String(Bytes, Int32)
  Var(VariableRef, Int32)
  Vararg(Int32)
  Paren(Expr, Int32)
  Unary(UnaryOp, Expr, Int32)
  Binary(BinaryOp, Expr, Expr, Int32)
  Index(Expr, Expr, Int32)
  Call(Expr, Array[Expr], Int32, (String, String)?)
  MethodCall(Expr, String, Bytes, Array[Expr], Int32)
  Function(FuncProto, Int32)
  Table(Array[TableField], Int32)
}

///|
/// Resolve the source kind and name used by call frames and error messages.
pub fn Expr::variable_name(
  self : Expr,
  locals : Array[LocalInfo],
  upvalues : Array[UpvalueInfo],
) -> (String, String)? {
  match self {
    Var(Local(slot), _) => Some(("local", locals[slot].name))
    Var(Upvalue(slot), _) => Some(("upvalue", upvalues[slot].name))
    Var(Global(name, _), _) => Some(("global", name))
    Index(object, key, _) => {
      let is_environment = match object {
        Var(Local(slot), _) => locals[slot].name == "_ENV"
        Var(Upvalue(slot), _) => upvalues[slot].name == "_ENV"
        _ => false
      }
      let kind = if is_environment { "global" } else { "field" }
      let name = match key {
        Number(Int(index), _) if index >= 0L && index <= 255L => "integer index"
        String(bytes, _) => @utf8.decode_lossy(bytes)
        _ => "?"
      }
      Some((kind, name))
    }
    String(bytes, _) => Some(("constant", @utf8.decode_lossy(bytes)))
    Paren(expression, _) => expression.variable_name(locals, upvalues)
    _ => None
  }
}

///|
pub(all) enum TableField {
  ArrayField(Expr)
  NamedField(String, Bytes, Expr)
  KeyField(Expr, Expr, Int32)
}

///|
pub(all) enum Stmt {
  Empty(Int32)
  Assign(Array[Expr], Array[Expr], Int32)
  LocalDecl(Array[LocalInfo], Array[Expr], Int32)
  LocalFunction(Int32, String, FuncProto, Int32)
  CallStmt(Expr, Int32)
  If(Array[(Expr, Array[Stmt])], Array[Stmt], Int32)
  While(Expr, Array[Stmt], Int32, Int32)
  Repeat(Array[Stmt], Expr, Int32, Int32)
  NumericFor(Int32, String, Expr, Expr, Expr?, Array[Stmt], Int32, Int32)
  GenericFor(Array[(String, Int32)], Array[Expr], Array[Stmt], Int32, Int32)
  Do(Array[Stmt], Int32)
  Return(Array[Expr], Int32)
  Break(Int32, Int32)
  Goto(String, Int32, Int32, Array[Int32], Array[Int32], Int32)
  Label(String, Int32, Int32, Array[Int32], Array[Int32], Int32)
  FunctionStmt(Expr, FuncProto, Int32)
}

///|
pub(all) struct FuncProto {
  parameter_count : Int32
  is_vararg : Bool
  start_line : Int32
  end_line : Int32
  locals : Array[LocalInfo]
  upvalues : Array[UpvalueInfo]
  body : Array[Stmt]
}

///|
pub(all) struct Chunk {
  main : FuncProto
  chunkname : String
}

///|
pub fn chunk_display_name(chunkname : String) -> String {
  let encoded = @utf8.encode(chunkname)
  let mut length = 0
  while length < encoded.length() && encoded[length] != b'\x00' {
    length += 1
  }
  match encoded.get(0) {
    Some(b'=') => @utf8.decode_lossy(encoded[1:length.min(60)])
    Some(b'@') if length <= 60 => @utf8.decode_lossy(encoded[1:length])
    Some(b'@') => "..." + @utf8.decode_lossy(encoded[length - 56:length])
    _ => {
      let mut end = 0
      while end < length && end < 45 && encoded[end] != b'\n' {
        end += 1
      }
      let excerpt = @utf8.decode_lossy(encoded[:end])
      let dots = if end < length || end == 45 { "..." } else { "" }
      "[string \"\{excerpt}\{dots}\"]"
    }
  }
}

///|
pub fn parse(source : Bytes, chunkname : String) -> Chunk raise SyntaxError {
  parse_chunk(source, chunkname)
}

///|
pub fn parse_text(
  source : String,
  chunkname : String,
) -> Chunk raise SyntaxError {
  parse(@utf8.encode(source), chunkname)
}
