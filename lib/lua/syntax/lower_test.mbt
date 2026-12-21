// MoonRoute infrastructure, no OSRM source.

///|
fn lower_main(source : String) -> @syntax.CompiledFunction raise {
  @syntax.lower_function(@syntax.parse_text(source, "=test").main)
}

///|
fn profile_functions(path : String) -> Map[String, @syntax.FuncProto] raise {
  for (name, source, _, _) in syntax_corpus() {
    if name != path {
      continue
    }
    let main = @syntax.parse_text(source, name).main
    let functions : Map[String, @syntax.FuncProto] = Map([])
    for stmt in main.body {
      if stmt is FunctionStmt(target, proto, _) &&
        target.variable_name(main.locals, main.upvalues) is Some((_, key)) {
        functions[key] = proto
      }
    }
    return functions
  }
  fail("missing embedded profile")
}

///|
fn check_program(proto : @syntax.FuncProto) -> @syntax.CompiledFunction raise {
  let program = @syntax.lower_function(proto)
  let code = program.code
  assert_eq(program.local_count, proto.locals.length())
  assert_eq(program.parameter_count, proto.parameter_count)
  assert_true(program.register_count >= program.local_count)
  fn reg(index : Int32) -> Unit raise {
    assert_true(index >= 0 && index < program.register_count)
  }
  fn key(index : Int32) -> Unit raise {
    assert_true(index >= 0 && index < program.strings.length())
  }
  fn target(pc : Int32) -> Unit raise {
    assert_true(pc >= 0 && pc < code.length())
  }
  for instruction in code {
    assert_true(
      instruction.line >= proto.start_line && instruction.line <= proto.end_line,
    )
    for name in [instruction.left_name, instruction.right_name] {
      assert_true(name >= -1 && name < program.names.length())
    }
    match instruction.op {
      LoadNil(r) | LoadBool(r, _) | LoadEnvironment(r) | Unary(_, r) => reg(r)
      LoadNumber(r, i) => {
        reg(r)
        assert_true(i >= 0 && i < program.numbers.length())
      }
      LoadString(r, i) | GetField(r, i) => {
        reg(r)
        key(i)
      }
      Move(a, b) | GetIndex(a, b) | Binary(_, a, b) => {
        reg(a)
        reg(b)
      }
      GetUpvalue(r, i) | SetUpvalue(i, r) => {
        reg(r)
        assert_true(i >= 0 && i < proto.upvalues.length())
      }
      SetField(r, i, value) => {
        reg(r)
        key(i)
        reg(value)
      }
      SetIndex(r, k, value) => {
        reg(r)
        reg(k)
        reg(value)
      }
      NewTable(r, _, _) => reg(r)
      SetList(r, i, value) => {
        reg(r)
        assert_true(i > 0)
        reg(value)
      }
      GetMethod(r, i) => {
        reg(r)
        reg(r + 1)
        key(i)
      }
      Call(r, argc, results) => {
        reg(r)
        reg(r + argc)
        assert_true(argc >= 0 && results is (0 | 1))
      }
      Return(r, count) => {
        assert_true(count is (0 | 1))
        if count == 1 {
          reg(r)
        }
      }
      Jump(pc) => target(pc)
      JumpTrue(r, pc) | JumpFalse(r, pc) => {
        reg(r)
        target(pc)
      }
      ForPrepare(r, slot, pc) | ForNext(r, slot, pc) => {
        reg(r)
        reg(r + 2)
        assert_true(slot >= 0 && slot < program.local_count)
        target(pc)
      }
    }
  }
  program
}

///|
test "compile handler bodies from embedded profiles independently" {
  let handlers = profile_functions("profiles/lib/way_handlers.lua")
  for name in ["default_mode", "names", "roundabouts", "startpoint", "surface"] {
    let program = check_program(handlers[name])
    assert_eq(program.parameter_count, 4)
  }
  assert_true(rejected(handlers["run"]) is GenericLoop)
  assert_true(rejected(handlers["turn_lanes"]) is MultipleAssignment)
  let car = profile_functions("profiles/car.lua")
  let way = check_program(car["process_way"])
  assert_true(way.code[0].op is NewTable(_, 0, 3))
  assert_true(way.code.iter().any(i => i.op is Call(_, 6, 0)))
  assert_true(way.code.iter().any(i => i.op is SetList(_, 1, _)))
  assert_true(rejected(car["process_node"]) is ExpandingArgument)
  assert_true(rejected(car["process_turn"]) is GenericLoop)
}

///|
test "capture address, resolve method, evaluate arguments, then store" {
  let source =
    #|local bias = 3
    #|local function update(way, out, key, normalize)
    #|  out[key()] =
    #|    way:get("speed", normalize(bias), 1.5)
    #|  bias = bias + out.speed
    #|  return bias
    #|end
  let main = @syntax.parse_text(source, "=update").main
  guard main.body[1] is LocalFunction(_, _, child, _) else { fail("child") }
  let program = check_program(child)
  assert_eq(program.parameter_count, 4)
  assert_eq(program.local_count, 4)
  assert_eq(program.register_count, 11)
  assert_eq(program.strings, [b"get", b"speed"])
  assert_eq(program.numbers.length(), 1)
  assert_true(program.numbers[0] is Float(1.5))
  let code = program.code
  assert_true(code[0].op is Move(4, 1))
  assert_true(code[1].op is Move(5, 2))
  assert_true(code[2].op is Call(5, 0, 1))
  assert_true(code[3].op is Move(7, 0))
  assert_true(code[4].op is GetMethod(6, 0))
  assert_true(code[5].op is LoadString(8, 1))
  assert_true(code[6].op is Move(9, 3))
  assert_true(code[7].op is GetUpvalue(10, 0))
  assert_true(code[8].op is Call(9, 1, 1))
  assert_true(code[9].op is LoadNumber(10, 0))
  assert_true(code[10].op is Call(6, 4, 1))
  assert_true(code[11].op is SetIndex(4, 5, 6))
  assert_true(code[12].op is GetUpvalue(4, 0))
  assert_true(code[13].op is Move(5, 1))
  assert_true(code[14].op is GetField(5, 1))
  assert_true(code[15].op is Binary(Add, 4, 5))
  assert_true(code[16].op is SetUpvalue(0, 4))
  assert_true(code[17].op is GetUpvalue(4, 0))
  assert_true(code[18].op is Return(4, 1))
  assert_eq(code[10].line, 4)
  assert_eq(code[11].line, 3)
  assert_eq(code[15].line, 5)
  assert_eq(program.names[code[4].left_name], ("local", "way"))
  assert_eq(program.names[code[8].left_name], ("local", "normalize"))
  assert_eq(program.names[code[10].left_name], ("method", "get"))
  assert_eq(program.names[code[11].left_name], ("local", "out"))
  assert_eq(program.names[code[15].left_name], ("upvalue", "bias"))
  assert_eq(program.names[code[15].right_name], ("field", "speed"))
}

///|
test "global receiver and adjusted call result metadata" {
  let program = lower_main("x = f()\ng(x)\nreturn (h())")
  let code = program.code
  assert_true(code[0].op is GetUpvalue(0, 0))
  assert_true(code[1].op is GetUpvalue(1, 0))
  assert_true(code[2].op is GetField(1, _))
  assert_eq(program.names[code[2].left_name], ("upvalue", "_ENV"))
  assert_true(code[3].op is Call(1, 0, 1))
  assert_eq(program.names[code[3].left_name], ("global", "f"))
  assert_true(code[4].op is SetField(0, _, 1))
  assert_true(code[9].op is Call(0, 1, 0))
  assert_true(code[12].op is Call(0, 0, 1))
  assert_true(code[13].op is Return(0, 1))
  assert_eq(program.register_count, 2)
}

///|
test "name and line attribution survives short circuits and parentheses" {
  let source =
    #|local t = nil
    #|local x = (t[1]) or
    #|  (t.key and "ok")
    #|return #x +
    #|  t[k]
  let program = check_program(@syntax.parse_text(source, "=names").main)
  let code = program.code
  assert_true(code[4].op is GetIndex(2, 3))
  assert_true(code[5].op is JumpTrue(2, 10))
  assert_true(code[8].op is JumpFalse(2, 10))
  assert_eq(code[5].line, 2)
  assert_eq(code[8].line, 3)
  assert_eq(program.names[code[4].left_name], ("local", "t"))
  assert_true(code[12].op is Unary(Length, 2))
  assert_eq(program.names[code[12].left_name], ("local", "x"))
  assert_true(code[17].op is Binary(Add, 2, 3))
  assert_eq(code[17].line, 4)
  assert_eq(code[17].left_name, -1)
  assert_eq(program.names[code[17].right_name], ("field", "?"))
}

///|
fn refusal(source : String) -> @syntax.LoweringError raise {
  rejected(@syntax.parse_text(source, "=refusal").main)
}

///|
fn rejected(proto : @syntax.FuncProto) -> @syntax.LoweringError raise {
  try @syntax.lower_function(proto) catch {
    reason => reason
  } noraise {
    _ => fail("expected whole-function refusal")
  }
}

///|
test "reject open results, closure lifetimes and nonlocal control before execution" {
  assert_true(refusal("log(); return f()") is MultipleReturn)
  assert_true(refusal("return obj:f()") is MultipleReturn)
  assert_true(refusal("return 1, 2") is MultipleReturn)
  assert_true(refusal("f(1, g())") is ExpandingArgument)
  assert_true(refusal("return {1, g()}") is ExpandingList)
  assert_true(refusal("local a, b = f()") is MultipleAssignment)
  assert_true(refusal("x, y = y, x") is MultipleAssignment)
  assert_true(refusal("return ...") is VarargUse)
  assert_true(refusal("local x <close> = f()") is CloseLocal("x"))
  assert_true(refusal("local x <const> = 1; return x") is ConstLocal("x"))
  let const_proto = @syntax.parse_text(
      "local x <const> = 1; return x", "=const",
    ).main
  guard const_proto.locals[0].attribute is Const else { fail("const local") }
  assert_true(rejected(const_proto) is ConstLocal("x"))
  assert_true(
    refusal("local x; return function() return x end") is CapturedLocal("x"),
  )
  assert_true(refusal("local function f() end") is ClosureCreation)
  assert_true(refusal("goto skip; ::skip::") is LabelOrGoto)
  assert_true(refusal("for k in iter do end") is GenericLoop)
  assert_true(refusal("return {a=1, 2}") is ComplexTable)
  assert_true(refusal("return { [k]=v }") is ComplexTable)
  let chain = StringBuilder()
  chain.write_string("return obj")
  for _ in 0..<300 {
    chain.write_string(".key")
  }
  assert_true(refusal(chain.to_string()) is ExcessiveNesting)
}
