// MoonRoute infrastructure, no OSRM source.

///|
// Replay just the method, comparisons and writes of the junction handler.
// Tokens stand for its two input objects, the method and its string result.
fn junction_trace(
  program : @syntax.CompiledFunction,
  junction : Bytes,
) -> Array[Bytes] raise {
  let trace = []
  let r = FixedArray::make(program.register_count, b"")
  r[1] = b"way"
  r[2] = b"result"
  let mut pc = 0
  for _ in 0..<program.code.length() {
    let instruction = program.code[pc]
    pc += 1
    match instruction.op {
      Move(dst, src) => r[dst] = r[src]
      GetMethod(base, key) => {
        assert_eq(r[base + 1], b"way")
        r[base] = program.strings[key]
        trace.push(r[base])
      }
      LoadString(dst, k) => r[dst] = program.strings[k]
      Call(base, 2, 1) => {
        assert_eq(r[base], b"get_value_by_key")
        assert_eq(r[base + 1], b"way")
        trace.push(r[base + 2])
        r[base] = junction
      }
      Binary(Equal, a, b) => r[a] = if r[a] == r[b] { b"yes" } else { b"no" }
      JumpFalse(a, target) => if r[a] == b"no" { pc = target }
      LoadBool(dst, true) => r[dst] = b"true"
      SetField(obj, k, value) => {
        assert_eq(r[obj], b"result")
        assert_eq(r[value], b"true")
        trace.push(program.strings[k])
      }
      Return(_, 0) => return trace
      _ => fail("unexpected junction operation")
    }
  }
  fail("junction handler did not finish")
}

///|
test "replay one compiled handler over different way tags" {
  let handlers = profile_functions("profiles/lib/way_handlers.lua")
  let program = check_program(handlers["roundabouts"])
  assert_eq(junction_trace(program, b"roundabout"), [
    b"get_value_by_key", b"junction", b"roundabout",
  ])
  assert_eq(junction_trace(program, b"circular"), [
    b"get_value_by_key", b"junction", b"circular",
  ])
  assert_eq(junction_trace(program, b"other"), [
    b"get_value_by_key", b"junction",
  ])
}

///|
// This fixture only uses nonnegative integers. Negative tokens mark the
// two falsy operands so that zero is still truthy and preserves its value.
fn replay_loop(program : @syntax.CompiledFunction) -> Int64 raise {
  let r = FixedArray::make(program.register_count, -2L)
  let mut pc = 0
  for _ in 0..<1000 {
    let op = program.code[pc].op
    pc += 1
    match op {
      LoadNumber(a, i) => {
        guard program.numbers[i] is Int(n) else { fail("expected integer") }
        r[a] = n
      }
      Move(a, b) => r[a] = r[b]
      LoadNil(a) => r[a] = -2L
      LoadBool(a, false) => r[a] = -1L
      Binary(Add, a, b) => r[a] += r[b]
      Binary(Less, a, b) => r[a] = if r[a] < r[b] { 1L } else { -1L }
      Binary(Equal, a, b) => r[a] = if r[a] == r[b] { 1L } else { -1L }
      Jump(target) => pc = target
      JumpFalse(a, target) => if r[a] < 0L { pc = target }
      JumpTrue(a, target) => if r[a] >= 0L { pc = target }
      ForPrepare(base, slot, exit) => {
        assert_eq(r[base + 2], 1L)
        if r[base] > r[base + 1] {
          pc = exit
        } else {
          r[base + 1] -= r[base]
          r[slot] = r[base]
        }
      }
      ForNext(base, slot, body) =>
        if r[base + 1] > 0L {
          r[base + 1] -= 1L
          r[base] += 1L
          r[slot] = r[base]
          pc = body
        }
      Return(a, 1) => return r[a]
      _ => fail("unexpected operation on the executed path")
    }
  }
  fail("loop did not finish")
}

///|
test "nested loop fixups preserve control registers and short-circuit values" {
  let source =
    #|local sum = 0
    #|local missing
    #|for i = 1, 5 do
    #|  local j = 0
    #|  while j < 3 do
    #|    j = j + 1
    #|    if j == 2 then break end
    #|    sum = sum + i
    #|  end
    #|  if i == 3 then break end
    #|end
    #|for k = 2, 1, 1 do error() end
    #|if sum == 6 then sum = sum + 1 else error() end
    #|repeat
    #|  sum = sum + 1
    #|until sum == 9
    #|if missing and error() then
    #|  return 90
    #|elseif false or sum == 9 then
    #|  return (0 or error()) + (sum and 17 or error())
    #|else
    #|  return 91
    #|end
  let program = check_program(@syntax.parse_text(source, "=loops").main)
  let code = program.code
  guard code[6].op is ForPrepare(5, 2, exit) else {
    fail("expected numeric loop")
  }
  assert_true(code[exit - 1].op is ForNext(5, 2, 7))
  assert_eq(program.register_count, 10)
  assert_eq(replay_loop(program), 17L)
  assert_eq(replay_loop(lower_main("return false and error()")), -1L)
  assert_eq(replay_loop(lower_main("return nil and error()")), -2L)
  assert_eq(replay_loop(lower_main("return 0 or error()")), 0L)
}
