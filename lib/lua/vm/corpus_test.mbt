// MoonRoute infrastructure, no OSRM source.

///|
fn corpus_bytes(text : String, hex_encoded : Bool) -> Bytes {
  if !hex_encoded {
    return @utf8.encode(text)
  }
  let bytes = []
  let mut high = -1
  for character in text {
    if character == '\n' {
      continue
    }
    let code = character.to_int()
    let digit = if code < 97 { code - 48 } else { code - 87 }
    if high < 0 {
      high = digit
    } else {
      bytes.push((high * 16 + digit).to_byte())
      high = -1
    }
  }
  Bytes::from_array(bytes)
}

///|
test "Lua corpus matches reference output and errors byte for byte" {
  let failures : Array[String] = []
  for
    (name, chunk, source, source_hex, stdout, stdout_hex, error) in vm_corpus() {
    let state = @vm.State::new()
    let actual_error = try {
      ignore(state.do_string(corpus_bytes(source, source_hex), chunk))
      None
    } catch {
      @vm.LuaError(value, _) => Some(value.as_bytes().unwrap_or(b"") + b"\n")
    }
    let expected_error = error.map(text => @utf8.encode(text))
    if actual_error != expected_error {
      let actual = actual_error.map(bytes => @utf8.decode_lossy(bytes))
      failures.push("\{name}: unexpected error \{actual.unwrap_or("<none>")}")
    }
    let actual_stdout = state.take_stdout()
    if actual_stdout != corpus_bytes(stdout, stdout_hex) {
      failures.push("\{name}: stdout differs")
    }
  }
  assert_eq(failures, [])
}
