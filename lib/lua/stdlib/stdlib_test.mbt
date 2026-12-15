// Ported from Lua 5.4.7 (MIT): lua/src/lstrlib.c, lua/src/ltablib.c, lua/src/lmathlib.c, lua/src/loadlib.c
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
test "stdlib basic libraries" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  ignore(
    state.do_string(
      b"print(('abc'):sub(-2), ('abc'):upper(), math.floor(3.7), table.concat({1, 2.0, 3.5}, ','))",
      "=stdlib-basic",
    ),
  )
  assert_eq(@utf8.decode_lossy(state.take_stdout()), "bc\tABC\t3\t1,2.0,3.5\n")
}

///|
test "require loader data and cache" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  state.set_file_reader(fn(path) {
    if path == "./module.lua" {
      Some(b"counter = (counter or 0) + 1; return { value = counter }")
    } else {
      None
    }
  })
  let _ = state.do_string(
    b"local first, filename = require('module'); local second = require('module'); print(first.value, second.value, filename)",
    "=require-cache",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(@utf8.decode_lossy(state.take_stdout()), "1\t1\t./module.lua\n")
}

///|
test "string format integer conversions and flags" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"print(string.format('%-8d|%+d|% d|%05d|%x|%X|%o|%c|%5.2s|', 42, 42, 42, 42, 255, 255, 8, 65, 'abc')); print(string.format('%d', 3.0))",
    "=format-integers",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "42      |+42| 42|00042|ff|FF|10|A|   ab|\n3\n",
  )
}

///|
test "string find dispatches Lua patterns and plain search" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local a, b = string.find('item42end', '%d+'); local c, d = string.find('a.b', '.', 1, true); local e, f = string.find('abc', '', 9, true); print(a, b, c, d, e, f, string.find('abc', 'x', 1, true))",
    "=find-patterns",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "5\t6\t2\t2\tnil\tnil\tnil\n",
  )
}

///|
test "string pattern captures references balance and frontier" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local a, b = string.match('route42', '(%a+)(%d+)'); local c, d, e = string.find('abab', '(ab)%1'); local f = string.match('(a(b)c)', '%b()'); local g = string.match(' one', '%f[%a](%a+)'); print(a, b, c, d, e, f, g)",
    "=pattern-captures",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "route\t42\t1\t4\tab\t(a(b)c)\tone\n",
  )
}

///|
test "stdlib review edge cases" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"print(('aaa'):match('a?')); print(string.byte(string.format('%c', 255))); print(math.type(math.floor(math.maxinteger)), math.max(9223372036854775806, 9223372036854775807))",
    "=stdlib-review-edge-cases",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "a\n255\ninteger\t9223372036854775807\n",
  )
}

///|
test "gsub expands captures and validates replacement syntax" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local text, count = ('ab12 cd34'):gsub('(%a+)(%d+)', '%2:%1:%%:%0'); print(text, count)",
    "=gsub-captures",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "12:ab:%:ab12 34:cd:%:cd34\t2\n",
  )
}

///|
test "gsub empty matches preserve each source byte" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local text, count = ('abc'):gsub('', '-'); print(text, count)", "=gsub-empty",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(@utf8.decode_lossy(state.take_stdout()), "-a-b-c-\t4\n")
}

///|
test "pattern syntax errors match Lua messages" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"for _, pattern in ipairs({'%', '[', '%f', '%1', ')'}) do local ok, err = pcall(string.match, 'a', pattern); print(ok, err) end",
    "=pattern-errors",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "false\tmalformed pattern (ends with '%')\nfalse\tmalformed pattern (missing ']')\nfalse\tmissing '[' after '%f' in pattern\nfalse\tinvalid capture index %1\nfalse\tinvalid pattern capture\n",
  )
}

///|
test "pattern classes sets and minimal repetition" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"print(string.match('A7 ', '%u%d%s'), string.match('abc!', '[^%p]+'), string.match('aaaab', 'a-b'), string.match('abab', '(ab)%1'))",
    "=pattern-classes",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(@utf8.decode_lossy(state.take_stdout()), "A7 \tabc\taaaab\tab\n")
}

///|
test "gsub rejects truthy non-string callback results" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local ok, err = pcall(string.gsub, 'x', '.', function() return true end); print(ok, err)",
    "=gsub-invalid-value",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "false\tinvalid replacement value (a boolean)\n",
  )
}

///|
test "pattern recursion stops safely and linear patterns stay iterative" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"local ok, err = pcall(string.match, string.rep('a', 300000), string.rep('a?', 300000) .. 'b'); print(ok, err, #string.match(string.rep('x', 1200), string.rep('x', 1200)))",
    "=pattern-depth",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "false\tpattern too complex\t1200\n",
  )
}

///|
test "format hexadecimal floats and quoted literals" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"print(string.format('%a|%A|%a|%a|%a', 1.0, 0.5, 1/3, -0.0, 5e-324)); print(string.format('%q|%q|%q|%q', 'tab\\t9here\\0zero', 3, 3.0, -math.huge)); local ok, err = pcall(string.format, '%5q', 'x'); print(ok, err)",
    "=format-hex-and-q",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "0x1p+0|0X1P-1|0x1.5555555555555p-2|-0x0p+0|0x0.0000000000001p-1022\n\"tab\\0099here\\0zero\"|3|0x1.8p+1|-1e9999\nfalse\tspecifier '%q' cannot have modifiers\n",
  )
}

///|
test "format conversion table and malformed specifications" {
  let state = @vm.State::new()
  @stdlib.open_all(state)
  let _ = state.do_string(
    b"print(string.format('%d|%i|%u|%x|%X|%o|%.0d|%.4x', -42, -42, -1, -1, -1, 8, 0, 15)); print(string.format('%s|%.2s|%e|%E|%f|%g|%G', 'text', 'abc', 1.25, 1.25, 1.25, 1.25, 1.25)); print(string.format('%#.0a|%.1a|%010a|%+8.1f', 1.5, 1.5, 1.0, 2.25)); for _, format in ipairs({'%100d', '%.100s', '%#q', '%F', '%#d', '%+s', '%05s', '%#c'}) do local ok, err = pcall(string.format, format, 1); print(ok, err) end",
    "=format-table",
  ) catch {
    error => fail(error.message())
  }
  assert_eq(
    @utf8.decode_lossy(state.take_stdout()),
    "-42|-42|18446744073709551615|ffffffffffffffff|FFFFFFFFFFFFFFFF|10||000f\ntext|ab|1.250000e+00|1.250000E+00|1.250000|1.25|1.25\n0x2.p+0|0x1.8p+0|0x00001p+0|    +2.2\nfalse\tinvalid conversion specification: '%100d'\nfalse\tinvalid conversion specification: '%.100s'\nfalse\tspecifier '%q' cannot have modifiers\nfalse\tinvalid conversion '%F' to 'format'\nfalse\tinvalid conversion specification: '%#d'\nfalse\tinvalid conversion specification: '%+s'\nfalse\tinvalid conversion specification: '%05s'\nfalse\tinvalid conversion specification: '%#c'\n",
  )
}
