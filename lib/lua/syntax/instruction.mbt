// MoonRoute infrastructure, no OSRM source.

///|
/// Register operands are zero based. An operation reads all its inputs before
/// writing its result. Field keys and string literals index the same byte pool.
/// All lookups, stores and operators use normal Lua semantics including
/// metamethods. No lookup result is cached across operations.
#valtype
pub(all) enum Operation {
  LoadNil(Int32)
  LoadBool(Int32, Bool)
  LoadNumber(Int32, Int32) // destination, number index
  LoadString(Int32, Int32) // destination, string index
  Move(Int32, Int32) // destination, source
  GetUpvalue(Int32, Int32) // destination, closure cell index
  SetUpvalue(Int32, Int32) // closure cell index, source
  LoadEnvironment(Int32) // snapshot the closure environment value
  Unary(UnaryOp, Int32) // replace operand in place
  Binary(BinaryOp, Int32, Int32) // replace left operand, never And/Or
  GetField(Int32, Int32) // replace object with object[string index]
  GetIndex(Int32, Int32) // replace object with object[key register]
  SetField(Int32, Int32, Int32) // object, string index, value
  SetIndex(Int32, Int32, Int32) // object, key register, value
  NewTable(Int32, Int32, Int32) // destination, list size, named size
  // Fill a fresh list in order. Its boundary is the last non-nil index so far.
  SetList(Int32, Int32, Int32) // fresh table, one-based list index, value
  // Resolve R[base+1]:method into R[base], preserving the receiver as arg 1.
  // Use method lookup semantics, including strings without a metatable.
  GetMethod(Int32, Int32) // base, string index
  // Function at base, then argc consecutive arguments (including receiver).
  // Discard all results for 0, or replace base with first result or nil for 1.
  Call(Int32, Int32, Int32) // base, argc, result count
  Return(Int32, Int32) // first register, count (0 ignores first register)
  Jump(Int32) // absolute pc
  JumpFalse(Int32, Int32) // test register, absolute pc, preserve operand
  JumpTrue(Int32, Int32)
  // The three private registers at base hold initial, limit and step. Prepare
  // performs Lua numeric-for conversion and zero-step checks, then branches
  // to exit if empty. Keep integer remaining-count bits or float limit in the
  // middle slot. Next advances that state and branches to body if in range.
  // Both publish the current value to the visible local on entering the body.
  ForPrepare(Int32, Int32, Int32) // base, local, exit pc
  ForNext(Int32, Int32, Int32) // base, local, body pc
}

///|
/// Set the frame line before dispatching a potentially failing operation.
/// Name indices are -1 when anonymous. For indexing, left names the receiver.
/// For calls it names the callee ("method" distinguishes colon calls).
/// For arithmetic and concatenation they identify the original operands.
#valtype
pub(all) struct Instruction {
  op : Operation
  line : Int32
  left_name : Int32
  right_name : Int32
}

///|
/// Execute from pc 0. Bind parameters in the first parameter_count slots,
/// padding with nil and ignoring extra arguments. Local slots keep their
/// parser indices. Scratch registers start at local_count. Upvalue operands
/// refer directly to the current closure's cells. Treat all arrays as read-only.
pub(all) struct CompiledFunction {
  parameter_count : Int32
  local_count : Int32
  register_count : Int32
  code : FixedArray[Instruction]
  numbers : Array[Number]
  strings : Array[Bytes]
  names : Array[(String, String)]
}

///|
/// A refusal applies to the whole prototype, before execution begins.
pub(all) suberror LoweringError {
  CapturedLocal(String)
  CloseLocal(String)
  ConstLocal(String)
  VarargUse
  MultipleAssignment
  MultipleReturn // includes a bare tail call, whose result count is open
  ExpandingArgument
  ExpandingList
  ComplexTable
  ClosureCreation
  GenericLoop
  LabelOrGoto
  ExcessiveNesting
  InvalidTarget
}
