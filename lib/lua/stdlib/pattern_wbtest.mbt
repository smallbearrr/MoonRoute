// Ported from Lua 5.4.7 (MIT): lua/src/lstrlib.c, lua/src/lctype.c

///|
test "pattern ASCII classes matrix" {
  let state = @vm.State::new()
  let classes : Array[String] = [
    "%a", "%c", "%d", "%g", "%l", "%p", "%s", "%u", "%w", "%x",
  ]
  let inputs : Array[String] = [
    "A", "m", "7", "!", " ", "\t", "_", "F", "z", "0",
  ]
  let expected : Array[String] = [
    "1100000110", "0000010000", "0010000001", "1111001111", "0100000010", "0001001000",
    "0000110000", "1000000100", "1110000111", "1010000101",
  ]
  for class_index in 0..<20 {
    let base = classes[class_index % 10]
    let pattern = if class_index < 10 { base } else { base.to_upper() }
    for sample_index in 0..<inputs.length() {
      let positive = expected[class_index % 10][sample_index] == '1'
      let wanted = if class_index < 10 { positive } else { !positive }
      let got = match
        pattern_search_full(
          state,
          @utf8.encode(inputs[sample_index]),
          @utf8.encode(pattern),
          0,
        ) {
        Some(_) => true
        None => false
      }
      assert_eq(
        got,
        wanted,
        msg="class=" + pattern + " byte=" + inputs[sample_index],
      )
    }
  }
}

///|
test "pattern byte and backtracking cases" {
  let state = @vm.State::new()
  let cases : Array[(String, String, String)] = [
    ("abc", "^a", "a"),
    ("abc", "c$", "c"),
    ("abc", ".", "a"),
    ("abc", "[a-c]", "a"),
    ("abc", "[^b]", "a"),
    ("abc", "[ac]", "a"),
    ("]x", "[]]", "]"),
    ("x]y", "[%]]", "]"),
    ("aaab", "a*b", "aaab"),
    ("aaab", "a+b", "aaab"),
    ("ab", "a?b", "ab"),
    ("aaab", "a-b", "aaab"),
    ("abc", "a.*c", "abc"),
    ("abc", "^abc$", "abc"),
    ("abc", "^bc", ""),
    ("abab", "(ab)%1", "abab"),
    ("abc", "(%a+)", "abc"),
    ("abc", "()%a+", "abc"),
    ("(a(b)c)", "%b()", "(a(b)c)"),
    ("word end", "%f[%a]word", "word"),
    ("abc", "%f[%z]", ""),
    ("a;b", "[^;]+", "a"),
    ("1.25", "%d+%.%d+", "1.25"),
    ("  x", "^%s*x", "  x"),
    ("xyz", "x-y", "xy"),
    ("xxz", "x-z", "xxz"),
    ("a!b", "%a%p%a", "a!b"),
    ("abc", "[^%d]+", "abc"),
    ("123abc", "%D+", "abc"),
    ("a\tb", "a%cb", "a\tb"),
  ]
  for (source, pattern, expected) in cases {
    let actual = match
      pattern_search_full(state, @utf8.encode(source), @utf8.encode(pattern), 0) {
      Some(hit) =>
        @utf8.decode_lossy(@utf8.encode(source)[hit.start:hit.end].to_owned())
      None => ""
    }
    assert_eq(actual, expected, msg=source + " / " + pattern)
  }
}
